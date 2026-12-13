-- ============================================================
-- YKS ARENA fix31 — COIN / JOKER / OZETLER (buyuk guncelleme)
-- Kok neden (bakiye degismiyor gorunumu): admin_coin_adjust zaten atomik
-- UPDATE+INSERT yapiyor; ancak client admCoinAdjust eski bir profiles SELECT ile
-- sonucu gosterse de admLoadPanel eski cache'i tekrar cagiriyordu. Sunucu tarafi:
--   * admin_coin_adjust: korunan (aynen) — sadece yetki + negatif engeli dogrulanir
--   * admin_set_coins_zero(uuid,reason): tek seferde tum bakiyeyi sifirlar (atomik)
--   * coin_award_match_result(kind,ref,win,draw): 1v1 mac sonucu -> coin_rewards key'lerinden
--     odul; ref idempotent (ayni mac iki kez odul veremez); bot macina odul YOK
--   * coin_award_tournament(tid,place): turnuva siralamasi -> coin_rewards turnuva odulu
--     turnuva:&lt;id&gt;:&lt;sira&gt; ref'i ile cift odul engellenir
--   * joker envanteri: my_joker_inventory() zaten var; buy_joker/consume_joker korunur
--   * admin_coin_history(user_id): adminin tum hareketleri (oncesi yok, sonrasi balance_after var)
--   * Merkez ayarlar: app_config coin_rewards + joker_prices (panelden duzenlenebilir)
-- Yeni tahmin tablosu YOKTUR (user_joker_inventory zaten mevcut).
-- ============================================================

-- ---------- 1) Bakiyeyi sifirlama (atomik, negatif olmaz) ----------
create or replace function public.admin_set_coins_zero(p_user uuid,p_reason text default null) returns jsonb
 language plpgsql security definer set search_path=public as $$
declare v_bal bigint;
begin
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

-- ---------- 2) Mac sonucu odulu (1v1 / grup / bot ayrimli, idempotent) ----------
create or replace function public.coin_award_match_result(p_kind text,p_ref text,p_outcome text) returns jsonb
 language plpgsql security definer set search_path=public as $$
declare v_uid uuid:=auth.uid(); v_amt bigint:=0; v_bal bigint; v_cfg jsonb;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_ref is null or p_ref='' then raise exception 'ref_required'; end if;
  -- bot maclarina odul yok (sahte istek suistimali engeli)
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

-- ---------- 3) Turnuva odulu (siralama bazli, cift odul yok) ----------
create or replace function public.coin_award_tournament(p_tid text,p_place int) returns jsonb
 language plpgsql security definer set search_path=public as $$
declare v_uid uuid:=auth.uid(); v_amt bigint:=0; v_bal bigint; v_cfg jsonb; v_key text;
begin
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

-- ---------- 4) Admin: kullanici coin gecmisi + ayar yonetimi ----------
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

-- Varsayilan odul tablosu (admin panelden admin_set_config ile duzenlenebilir)
insert into public.app_config(key,value_json) values('coin_rewards',
  '{"focus_session":25,"daily_goal":20,"daily_questions":15,"streak_day":10,"calendar_complete":15,
    "duel_win":30,"duel_draw":10,"duel_lose":5,"group_win":50,"group_draw":20,"group_lose":10,
    "tournament_1":500,"tournament_2":300,"tournament_3":200,"tournament_top":50}'::jsonb)
on conflict(key) do update set value_json=excluded.value_json;
