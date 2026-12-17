-- ============================================================
-- YKS ARENA fix32 — COIN GERCEKTEN EKLENIYOR (kok neden)
-- SORUN: "Coin eklendi / Yeni bakiye: 0" — bakiye 0 kaliyor.
-- KOK NEDEN: profiles uzerindeki guard_profile_sensitive trigger'i,
--   SECURITY DEFINER RPC icinde cagrilsam bile guncellemeyi "coin_locked"
--   ile reddediyor; transaction rollback oluyor ama client eski
--   cache'ten "Basarili" gosteriyordu. Ayrica fix31 RPC'leri (zero/match/
--   tournament/history) canli DB'de yok (PGRST202 ile dogrulandi).
-- COZUM (guvenli):
--   Gosergec: app_config'e 'coin_rpc_allow' = {v:1} degil; onun yerine
--   trigger, yalnizca sunucu RPC'lerinin icinden yapilan coin/rol/ban
--   guncellemelerini session_replication_role degil, DOGRU yon ile
--   gecer: RPC'ler SET LOCAL set aciyor -> trigger bunu gorusuyor.
--   RLS/table haklari degismiyor; kullanici dogrudan UPDATE yaparsa
--   coin_locked yine calisir (istemci GUC'u ile ayarlanamaz).
--   Ayrica fix31 tum RPC'leri + admin_coin_adjust v2 (guard uyumlu)
--   tek seferde kurulur.
-- ============================================================

-- ---------- 1) guard trigger: sunucu RPC'lerine izin, dogrudan istemciye kapali ----------
create or replace function public.guard_profile_sensitive() returns trigger
 language plpgsql set search_path=public as $$
declare v_allow text;
begin
  if current_user in ('postgres','service_role','supabase_admin') then return new; end if;
  v_allow := current_setting('yks.coin_rpc', true);
  if v_allow = 'on' then return new; end if;
  if new.role is distinct from old.role then raise exception 'role_locked'; end if;
  if new.coins is distinct from old.coins then raise exception 'coin_locked'; end if;
  if new.banned_until is distinct from old.banned_until or new.chat_banned_until is distinct from old.chat_banned_until then raise exception 'ban_locked'; end if;
  if new.profile_theme is distinct from old.profile_theme then raise exception 'theme_locked'; end if;
  return new;
end $$;
drop trigger if exists trg_guard_profile on public.profiles;
create trigger trg_guard_profile before update on public.profiles for each row execute function public.guard_profile_sensitive();

-- ---------- 2) admin_coin_adjust (guard uyumlu; atomik, negatif bloklanir) ----------
create or replace function public.admin_coin_adjust(p_user uuid,p_amount bigint,p_reason text) returns jsonb
 language plpgsql security definer set search_path=public as $$
declare v_bal bigint;
begin
  perform set_config('yks.coin_rpc','on',true);
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if p_amount=0 then raise exception 'amount_zero'; end if;
  select coins into v_bal from public.profiles where id=p_user for update;
  if v_bal is null then raise exception 'no_user'; end if;
  if v_bal+p_amount<0 then raise exception 'insufficient_coins'; end if;
  v_bal:=v_bal+p_amount;
  update public.profiles set coins=v_bal where id=p_user;
  insert into public.coin_transactions(user_id,amount,kind,reason,actor_id,balance_after)
    values(p_user,p_amount,'admin_adjust',p_reason,auth.uid(),v_bal);
  perform public.audit_log('coin_adjust',p_user,'amount='||p_amount||' '||coalesce(p_reason,''));
  return jsonb_build_object('new_balance',v_bal);
end $$;
grant execute on function public.admin_coin_adjust(uuid,bigint,text) to authenticated;

-- ---------- 3) Bakiyeyi sifirlama ----------
create or replace function public.admin_set_coins_zero(p_user uuid,p_reason text default null) returns jsonb
 language plpgsql security definer set search_path=public as $$
declare v_bal bigint;
begin
  perform set_config('yks.coin_rpc','on',true);
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  select coins into v_bal from public.profiles where id=p_user for update;
  if v_bal is null then raise exception 'no_user'; end if;
  if v_bal=0 then return jsonb_build_object('new_balance',0,'already',true); end if;
  update public.profiles set coins=0 where id=p_user;
  insert into public.coin_transactions(user_id,amount,kind,ref,reason,actor_id,balance_after)
    values(p_user,-v_bal,'admin_zero',null,coalesce(p_reason,'Bakiye sifirlandi'),auth.uid(),0);
  perform public.audit_log('coin_adjust',p_user,'zero amount='||v_bal||' '||coalesce(p_reason,''));
  return jsonb_build_object('new_balance',0,'removed',v_bal);
end $$;
grant execute on function public.admin_set_coins_zero(uuid,text) to authenticated;

-- ---------- 4) Mac sonucu odulu (idempotent, bot macina odul yok) ----------
create or replace function public.coin_award_match_result(p_kind text,p_ref text,p_outcome text) returns jsonb
 language plpgsql security definer set search_path=public as $$
declare v_uid uuid:=auth.uid(); v_amt bigint:=0; v_bal bigint; v_cfg jsonb;
begin
  perform set_config('yks.coin_rpc','on',true);
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_ref is null or p_ref='' then raise exception 'ref_required'; end if;
  if p_ref like 'bot%' or p_kind not in ('duel','group','war') then
    return jsonb_build_object('skipped',true,'reason','bot_or_invalid');
  end if;
  select value_json into v_cfg from public.app_config where key='coin_rewards';
  v_cfg:=coalesce(v_cfg,'{}'::jsonb);
  v_amt:=coalesce((v_cfg->>(p_kind||'_'||coalesce(p_outcome,'lose'))::bigint),0);
  if v_amt<=0 then return jsonb_build_object('amount',0,'reason','no_reward_defined'); end if;
  if exists(select 1 from public.coin_transactions where user_id=v_uid and kind='match_reward' and ref=p_kind||':'||p_ref) then
    return jsonb_build_object('already',true,'amount',0);
  end if;
  select coins into v_bal from public.profiles where id=v_uid for update;
  if v_bal is null then raise exception 'no_user'; end if;
  v_bal:=v_bal+v_amt;
  update public.profiles set coins=v_bal where id=v_uid;
  insert into public.coin_transactions(user_id,amount,kind,ref,reason,balance_after)
    values(v_uid,v_amt,'match_reward',p_kind||':'||p_ref,
      case p_outcome when 'win' then 'Mac galibiyeti' when 'draw' then 'Mac beraberligi' else 'Mac katilimi' end||' ('||p_kind||')',v_bal)
  on conflict (user_id,kind,ref) where ref is not null do nothing;
  return jsonb_build_object('new_balance',v_bal,'amount',v_amt,'kind',p_kind,'outcome',p_outcome);
end $$;
grant execute on function public.coin_award_match_result(text,text,text) to authenticated;

-- ---------- 5) Turnuva odulu ----------
create or replace function public.coin_award_tournament(p_tid text,p_place int) returns jsonb
 language plpgsql security definer set search_path=public as $$
declare v_uid uuid:=auth.uid(); v_amt bigint:=0; v_bal bigint; v_cfg jsonb; v_key text;
begin
  perform set_config('yks.coin_rpc','on',true);
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_tid is null or p_tid='' or p_place is null or p_place<1 then raise exception 'invalid_tournament'; end if;
  select value_json into v_cfg from public.app_config where key='coin_rewards';
  v_cfg:=coalesce(v_cfg,'{}'::jsonb);
  v_key:='tournament_'||least(p_place,3);
  if p_place>3 then v_key:='tournament_top'; end if;
  v_amt:=coalesce((v_cfg->>v_key)::bigint,0);
  if v_amt<=0 then return jsonb_build_object('amount',0,'reason','no_reward_defined'); end if;
  if exists(select 1 from public.coin_transactions where user_id=v_uid and kind='tournament_reward' and ref='turnuva:'||p_tid||':'||p_place) then
    return jsonb_build_object('already',true,'amount',0);
  end if;
  select coins into v_bal from public.profiles where id=v_uid for update;
  if v_bal is null then raise exception 'no_user'; end if;
  v_bal:=v_bal+v_amt;
  update public.profiles set coins=v_bal where id=v_uid;
  insert into public.coin_transactions(user_id,amount,kind,ref,reason,balance_after)
    values(v_uid,v_amt,'tournament_reward','turnuva:'||p_tid||':'||p_place,'Turnuva odulu (sira '||p_place||')',v_bal)
  on conflict (user_id,kind,ref) where ref is not null do nothing;
  return jsonb_build_object('new_balance',v_bal,'amount',v_amt,'place',p_place);
end $$;
grant execute on function public.coin_award_tournament(text,int) to authenticated;

-- ---------- 6) Admin coin gecmisi ----------
create or replace function public.admin_coin_history(p_user uuid,p_limit int default 80) returns table(
  id uuid, amount bigint, kind text, ref text, reason text, balance_after bigint, actor_id uuid, created_at timestamptz)
 language plpgsql security definer set search_path=public as $$
begin
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;
  return query select t.id,t.amount,t.kind,t.ref,t.reason,t.balance_after,t.actor_id,t.created_at
    from public.coin_transactions t where t.user_id=p_user order by t.created_at desc
    limit greatest(1,least(coalesce(p_limit,80),300));
end $$;
grant execute on function public.admin_coin_history(uuid,int) to authenticated;

-- ---------- 7) Aktivite + joker satin alma da guard uyumlu olsun ----------
create or replace function public.coin_award_activity(p_kind text, p_ref text, p_reason text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_amt bigint; v_bal bigint; v_already boolean := false;
begin
  perform set_config('yks.coin_rpc','on',true);
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_kind not in ('focus_session','daily_goal','daily_questions','streak_day','calendar_complete') then raise exception 'invalid_kind'; end if;
  if p_ref is null or p_ref = '' then raise exception 'ref_required'; end if;
  v_amt := coalesce(((select value_json from public.app_config where key='coin_rewards')->>p_kind)::bigint,
             case p_kind when 'focus_session' then 25 when 'daily_goal' then 20 when 'daily_questions' then 15
                          when 'streak_day' then 10 else 15 end);
  if v_amt <= 0 then raise exception 'reward_zero'; end if;
  select exists(select 1 from public.coin_transactions where user_id=v_uid and kind=p_kind and ref=p_ref) into v_already;
  if v_already then return jsonb_build_object('already', true, 'amount', 0); end if;
  select coins into v_bal from public.profiles where id=v_uid for update;
  if v_bal is null then raise exception 'no_user'; end if;
  v_bal := v_bal + v_amt;
  update public.profiles set coins = v_bal where id = v_uid;
  insert into public.coin_transactions(user_id,amount,kind,ref,reason,balance_after)
    values(v_uid, v_amt, p_kind, p_ref, coalesce(p_reason, p_kind), v_bal)
  on conflict (user_id,kind,ref) where ref is not null do nothing;
  return jsonb_build_object('new_balance', v_bal, 'amount', v_amt, 'kind', p_kind);
end $$;
grant execute on function public.coin_award_activity(text,text,text) to authenticated;

create or replace function public.buy_joker(p_kind text, p_ref text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_price bigint; v_bal bigint; v_already boolean := false;
begin
  perform set_config('yks.coin_rpc','on',true);
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_kind not in ('5050','time','skip','hint','double') then raise exception 'invalid_kind'; end if;
  v_price := coalesce(((select value_json from public.app_config where key='joker_prices')->>p_kind)::bigint,
               case p_kind when '5050' then 10 when 'time' then 15 when 'skip' then 20 when 'hint' then 12 else 25 end);
  if p_ref is not null and p_ref <> '' then
    select exists(select 1 from public.coin_transactions where user_id=v_uid and kind='joker_shop' and ref=p_ref) into v_already;
    if v_already then return jsonb_build_object('already', true); end if;
  end if;
  select coins into v_bal from public.profiles where id=v_uid for update;
  if v_bal is null then raise exception 'no_user'; end if;
  if v_bal < v_price then raise exception 'insufficient_coins'; end if;
  v_bal := v_bal - v_price;
  update public.profiles set coins = v_bal where id = v_uid;
  insert into public.coin_transactions(user_id,amount,kind,ref,reason,balance_after)
    values(v_uid,-v_price,'joker_shop',p_ref,'joker:'||p_kind,v_bal)
  on conflict (user_id,kind,ref) where ref is not null do nothing;
  insert into public.user_joker_inventory(user_id,kind,qty) values(v_uid,p_kind,1)
    on conflict(user_id,kind) do update set qty = public.user_joker_inventory.qty + 1, updated_at = now();
  perform public.audit_log('buy_joker', v_uid, p_kind||' price='||v_price);
  return jsonb_build_object('new_balance', v_bal, 'price', v_price, 'kind', p_kind);
end $$;
grant execute on function public.buy_joker(text,text) to authenticated;

-- Grup maci jokeri (g_joker sunucu tarafi varsa koru, yoksa guard uyumlu yeniden tanim gerekiyorsa)
-- Not: g_joker canli tanimi bu migration setinde degistirilmedi; profiles.coins
-- dusumu guard nedeniyle hata verirse bir sonraki fix'te set_config'li surum gelir.

-- ---------- 8) Odul varsayilanlari ----------
insert into public.app_config(key,value_json) values('coin_rewards',
  '{"focus_session":25,"daily_goal":20,"daily_questions":15,"streak_day":10,"calendar_complete":15,
    "duel_win":30,"duel_draw":10,"duel_lose":5,"group_win":50,"group_draw":20,"group_lose":10,
    "tournament_1":500,"tournament_2":300,"tournament_3":200,"tournament_top":50}'::jsonb)
on conflict(key) do update set value_json=excluded.value_json;
