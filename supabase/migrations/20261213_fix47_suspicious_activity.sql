-- ============================================================
-- YKS ARENA fix47 — Şüpheli Aktivite (coin hilesi / istismar tespiti)
-- Yeni tahmin tablosu yoktur.
-- * admin_suspicious_activity(): staff-only, coin_transactions + profiles +
--   chat_violations üzerinden şüphe puanlaması yapar:
--     - 24 saatte aşırı kazanç (eşik app_config 'security_thresholds')
--     - 1 saatte patlama (burst) kazanç / çok sayıda işlem
--     - bakiye zinciri uyumsuzluğu: son balance_after != profiles.coins
--       (doğrudan veritabanı UPDATE hilesini yakalar)
--     - negatif bakiye sonrası kaydı
--     - incidents: 24s'de çok ihlal
--     - admin dışı kaynaksız pozitif hareket (actor null + kind 'adjust')
--   İncelendi işaretleme: admin_audit_log action='suspicious_reviewed'
--   (yeni tablo yok, kayıt silinmez). İncelemeden sonra yeni hareket
--   olursa kullanıcı yeniden listelenir.
-- * admin_mark_suspicious_reviewed(uuid,text): staff-only.
-- ============================================================

create or replace function public.admin_suspicious_activity()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  thr jsonb := coalesce((select value_json from public.app_config where key='security_thresholds'),
                         '{"earn_24h":500,"earn_1h":200,"tx_1h":30,"viol_24h":3}'::jsonb);
  v_earn24 bigint := coalesce((thr->>'earn_24h')::bigint, 500);
  v_earn1h bigint := coalesce((thr->>'earn_1h')::bigint, 200);
  v_tx1h   bigint := coalesce((thr->>'tx_1h')::bigint, 30);
  v_viol   bigint := coalesce((thr->>'viol_24h')::bigint, 3);
  out_users jsonb;
  out_count int;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;

  with per_user as (
    select t.user_id,
      coalesce(sum(t.amount) filter (where t.amount > 0 and t.created_at >= now() - interval '24 hours'),0) as earn24,
      coalesce(sum(t.amount) filter (where t.amount > 0 and t.created_at >= now() - interval '1 hour'),0) as earn1h,
      count(*) filter (where t.created_at >= now() - interval '1 hour') as tx1h,
      count(*) filter (where t.created_at >= now() - interval '24 hours') as tx24,
      max(t.created_at) as last_tx_at,
      max(t.balance_after) filter (where t.created_at = (select max(t2.created_at) from public.coin_transactions t2 where t2.user_id = t.user_id)) as last_balance_after,
      bool_or(t.balance_after < 0) as neg_balance,
      bool_or(t.amount > 0 and t.actor_id is null and t.kind in ('adjust','admin_adjust','coin_adjust','manual')) as sourceless_gain
    from public.coin_transactions t
    where t.created_at >= now() - interval '24 hours'
    group by t.user_id
  ),
  viols as (
    select user_id, count(*) as n from public.chat_violations
    where created_at >= now() - interval '24 hours' and retracted_at is null
    group by user_id
  ),
  reviewed as (
    select target_id as user_id, max(created_at) as reviewed_at
    from public.admin_audit_log
    where action = 'suspicious_reviewed' and target_id is not null
    group by target_id
  ),
  scored as (
    select p.id, p.username, p.display_name, p.coins, p.avatar_url,
      pu.earn24, pu.earn1h, pu.tx1h, pu.tx24, pu.last_tx_at,
      pu.last_balance_after, pu.neg_balance, pu.sourceless_gain,
      coalesce(v.n,0) as viol24,
      r.reviewed_at,
      (pu.last_balance_after is not null and pu.last_balance_after <> p.coins
        and pu.last_tx_at >= now() - interval '7 days') as mismatch,
      array_remove(array[
        case when pu.earn24 >= v_earn24 then '24 saatte aşırı kazanç ('||pu.earn24||' coin)' end,
        case when pu.earn1h >= v_earn1h then '1 saatte patlama kazanç ('||pu.earn1h||' coin)' end,
        case when pu.tx1h >= v_tx1h then '1 saatte çok işlem ('||pu.tx1h||')' end,
        case when coalesce(v.n,0) >= v_viol then '24 saatte çok ihlal ('||coalesce(v.n,0)||')' end,
        case when pu.last_balance_after is not null and pu.last_balance_after <> p.coins
               and pu.last_tx_at >= now() - interval '7 days'
             then 'BAKİYE UYUMSUZLUĞU: kayıt bakiyesi '||pu.last_balance_after||' ≠ güncel '||p.coins end,
        case when pu.neg_balance then 'Negatif bakiye kaydı görüldü' end,
        case when pu.sourceless_gain then 'Kaynaksız pozitif coin hareketi' end
      ], null) as flags,
      ( (case when pu.earn24 >= v_earn24 then 30 else 0 end)
      + (case when pu.earn1h >= v_earn1h then 25 else 0 end)
      + (case when pu.tx1h >= v_tx1h then 15 else 0 end)
      + (case when pu.last_balance_after is not null and pu.last_balance_after <> p.coins
              and pu.last_tx_at >= now() - interval '7 days' then 60 else 0 end)
      + (case when pu.neg_balance then 50 else 0 end)
      + (case when pu.sourceless_gain then 40 else 0 end)
      + least(coalesce(v.n,0)::int * 5, 30) ) as score
    from public.profiles p
    join per_user pu on pu.user_id = p.id
    left join viols v on v.user_id = p.id
    left join reviewed r on r.user_id = p.id
    where pu.earn24 > 0 or pu.tx24 > 0
  )
  select coalesce(jsonb_agg(row_to_json(s.*) order by s.score desc), '[]'::jsonb)
    into out_users
  from (
    select id as user_id, username, display_name, avatar_url, coins as balance,
           earn24, earn1h, tx1h, tx24, viol24, score, flags,
           last_tx_at, reviewed_at,
           (reviewed_at is not null and (last_tx_at is null or last_tx_at <= reviewed_at)) as is_reviewed
    from scored
    where score >= 30
      and not (reviewed_at is not null and (last_tx_at is null or last_tx_at <= reviewed_at))
  ) s;

  out_count := coalesce(jsonb_array_length(out_users), 0);
  return jsonb_build_object(
    'generated_at', now(),
    'count', out_count,
    'critical', coalesce((select count(*) from jsonb_to_recordset(out_users) as x(user_id uuid, score int) where score >= 80),0),
    'thresholds', jsonb_build_object('earn_24h', v_earn24, 'earn_1h', v_earn1h, 'tx_1h', v_tx1h, 'viol_24h', v_viol),
    'users', out_users
  );
end $$;
grant execute on function public.admin_suspicious_activity() to authenticated;

create or replace function public.admin_mark_suspicious_reviewed(p_user uuid, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;
  if p_user is null then raise exception 'invalid_user'; end if;
  perform public.audit_log('suspicious_reviewed', p_user, left(coalesce(p_note,'Temiz olarak isaretlendi'), 300));
  return jsonb_build_object('ok', true);
end $$;
grant execute on function public.admin_mark_suspicious_reviewed(uuid,text) to authenticated;

insert into public.app_config(key, value_json) values
  ('security_thresholds','{"earn_24h":500,"earn_1h":200,"tx_1h":30,"viol_24h":3}'::jsonb)
on conflict(key) do nothing;
