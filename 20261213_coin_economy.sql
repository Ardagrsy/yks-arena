-- YKS ARENA 6.0: Coin ekonomisi — sunucu taraflı kazanma/harcama + geçmiş
-- Veri silmez. Mevcut coin_transactions, profiles.coins, guard trigger korunur.
-- guard_profile_sensitive trigger'ı coins kolonunu JS'e kapattığı için
-- kullanıcı kendi bakiyesini değiştiremez; tüm hareketler bu RPC'lerle olur.

-- ===== 1) Aktivite coin kazanma (idempotent, görev başına bir kez) =====
create or replace function public.coin_award_activity(p_kind text, p_ref text, p_reason text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_amt bigint; v_bal bigint; v_already boolean := false;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_kind not in ('focus_session','daily_goal','daily_questions','streak_day','calendar_complete') then raise exception 'invalid_kind'; end if;
  if p_ref is null or p_ref = '' then raise exception 'ref_required'; end if;
  -- Tutarlar app_config'ten, yoksa varsayılanlar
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

-- ===== 2) Coin geçmişi (kendi geçmişin, kazanılan/harcanan ayrı) =====
create or replace function public.my_coin_history(p_limit int default 50)
returns table(id uuid, amount bigint, kind text, ref text, reason text, balance_after bigint, created_at timestamptz)
language sql security definer set search_path = public as $$
  select id, amount, kind, ref, reason, balance_after, created_at
  from public.coin_transactions where user_id = auth.uid()
  order by created_at desc limit greatest(1, least(coalesce(p_limit,50), 200)) $$;
grant execute on function public.my_coin_history(int) to authenticated;

-- ===== 3) Varsayılan ödül yapılandırması (admin panelden değiştirilebilir) =====
insert into public.app_config(key,value_json) values('coin_rewards',
  '{"focus_session":25,"daily_goal":20,"daily_questions":15,"streak_day":10,"calendar_complete":15}'::jsonb)
on conflict(key) do nothing;
