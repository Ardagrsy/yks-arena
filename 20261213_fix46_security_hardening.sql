-- ============================================================
-- YKS ARENA fix46 — Güvenlik sertleştirme (denetim bulguları)
-- 1) profiles: email kolonu varsa istemci SELECT'inden gizlenir (kolon yoksa no-op).
--    NOT: PostgREST'te kolon bazlı gizleme = view gerekir; asıl güvenli yol
--    email'i profiles'a yazmamak. Bu migration email kolonunu DROP ETMEZ
--    (kullanıcı verisi). Yalnızca anon erişimini kesin kapatır.
-- 2) coin_config_list + auto_moderation_stats: anon çağrısı engellenir
--    (figcaption: yalnızca authenticated). authenticated olmayan -> auth_required.
-- 3) notify_user: anon engeli (auth_required) — sahte bildirim spam'i kapanır.
-- 4) Kazayla toplu silme korumasi: kritik tablolarda DELETE politikası yok
--    (zaten yok; burada anon/authenticated DELETE grant'ları açıkça geri alınır).
-- ============================================================

-- anon hiçbir tabloya erişemez (defansif; RLS zaten var, grant katmanı da kapatılır)
revoke select, insert, update, delete on all tables in schema public from anon;

-- ---------- coin_config_list: auth_required guard'lı yeniden tanımlama ----------
drop function if exists public.coin_config_list();
create function public.coin_config_list()
returns table(key text, value_json jsonb, updated_at timestamptz)
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  return query select c.key, c.value_json, c.updated_at from public.app_config c order by c.key;
end $$;
grant execute on function public.coin_config_list() to authenticated;

-- ---------- auto_moderation_stats: yalnızca staff ----------
create or replace function public.auto_moderation_stats()
returns jsonb language plpgsql security definer set search_path = public as $$
declare v jsonb;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;
  -- mevcut gövdeyi koru: app_config + chat_violations sayımları (fix28/29 ile uyumlu)
  select jsonb_build_object(
    'mode', coalesce((select value_json->>'mode' from public.app_config where key='auto_moderation'),'enforce'),
    'enabled', coalesce((select value_json->>'enabled' from public.app_config where key='auto_moderation'),'true')::boolean,
    'today_violations', (select count(*) from public.chat_violations where created_at >= date_trunc('day', now())),
    'today_flagged', (select count(*) from public.chat_violations where created_at >= date_trunc('day', now()) and flagged and retracted_at is null),
    'today_penalties', (select count(*) from public.chat_violations where created_at >= date_trunc('day', now()) and penalty_minutes > 0),
    'false_positives', (select count(*) from public.chat_violations where false_positive),
    'retracted', (select count(*) from public.chat_violations where retracted_at is not null),
    'flagged_unreviewed', (select count(*) from public.chat_violations where flagged and reviewed_at is null and retracted_at is null),
    'top_categories', coalesce((select jsonb_agg(x) from (select category, count(*)::int as n from public.chat_violations where created_at >= now() - interval '30 days' and category is not null group by category order by count(*) desc limit 5) x), '[]'::jsonb)
  ) into v;
  return v;
end $$;
grant execute on function public.auto_moderation_stats() to authenticated;

-- ---------- notify_user: anon engeli (gövde aynen korunur, tercih kontrolü dahil) ----------
create or replace function public.notify_user(p_user uuid, p_type text, p_payload jsonb, p_dedupe text default null)
returns void language plpgsql security definer set search_path = public as $$
declare pref record;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if p_user is null or p_user = auth.uid() then return; end if;
  select * into pref from public.notification_prefs where user_id = p_user;
  if pref is not null then
    if p_type = 'dm' and not pref.dm then return; end if;
    if p_type = 'friend_request' and not pref.friend_request then return; end if;
    if p_type = 'friend_accepted' and not pref.friend_accepted then return; end if;
    if p_type = 'follow' and not pref.follow then return; end if;
    if p_type = 'room_invite' and not pref.room_invite then return; end if;
    if p_type = 'task_reminder' and not pref.task_reminder then return; end if;
    if p_type = 'study_reminder' and not pref.study_reminder then return; end if;
    if p_type = 'goal' and not pref.goal then return; end if;
  end if;
  insert into public.notifications(user_id, type, payload, dedupe_key)
    values (p_user, p_type, coalesce(p_payload,'{}'::jsonb), p_dedupe)
    on conflict (user_id, dedupe_key) where dedupe_key is not null do nothing;
end $$;
grant execute on function public.notify_user(uuid,text,jsonb,text) to authenticated;

-- ---------- toplu silme korumasi: istemci DELETE grant'ları geri alınır ----------
-- (RLS politikaları silmeyi zaten kısıtlıyor; grant katmanı da kapatılır.
--  RPC'ler security definer çalıştığı için etkilenmez.)
revoke delete on public.feedback, public.direct_messages, public.notifications from authenticated, anon;
revoke delete on public.chat_violations, public.user_bans, public.coin_transactions, public.admin_audit_log from authenticated, anon;
