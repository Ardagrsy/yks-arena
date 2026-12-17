-- ============================================================
-- OKUMA PARÇASI (OTOMATİK ÜRETİLDİ) — ÇALIŞTIRILMAZ
-- Kaynak: supabase/migrations/20261216_store_v4_stage2.sql
-- Bu parça tek başına çalıştırılmaz; tam dosya tek transaction'da çalıştırılır.
-- ============================================================

-- ============================================================
-- 4) ADMIN SATIN ALMA ARAMA / YÖNETİM
-- ============================================================
-- store_purchases canlı yapısı (2026-12-17 doğrulandı):
--   id, user_id, item_id, payment_method (NOT NULL: coin/google_play/apple_iap),
--   status (NOT NULL, default yok: pending/completed/cancelled/failed/refunded),
--   coin_paid bigint NOT NULL DEFAULT 0, try_paid numeric NOT NULL DEFAULT 0,
--   expected_sku, intent_snapshot, receipt_hash, receipt_payload,
--   idempotency_key, verified_at, created_at timestamptz NOT NULL DEFAULT now().
-- Taslak yalnızca EKSİK yönetim kolonlarını ekler; mevcut kolonlara/verilere
-- dokunmaz. status varsayılanı EKLENMEZ (canlıda default yoktur).
alter table public.store_purchases add column if not exists cancelled_at timestamptz;
alter table public.store_purchases add column if not exists cancelled_by uuid;
alter table public.store_purchases add column if not exists cancel_reason text;
alter table public.store_purchases add column if not exists refunded_at timestamptz;
alter table public.store_purchases add column if not exists refund_amount bigint;
-- Canlıda created_at zaten var (NOT NULL DEFAULT now()); aşağıdaki satır no-op'tur.
alter table public.store_purchases add column if not exists created_at timestamptz not null default now();
create index if not exists store_purchases_created_idx on public.store_purchases(created_at desc);

-- status CHECK'i yalnız bilinen kısıt adıyla yenilenir; canlı değerlerin
-- tamamı (pending, completed, cancelled, failed, refunded) korunur.
alter table public.store_purchases drop constraint if exists store_purchases_status_check;
alter table public.store_purchases
  add constraint store_purchases_status_check
  check (status is null or status in ('completed','pending','created','cancelled','canceled','refunded','failed'));

drop function if exists public.admin_store_search_purchases(text, text, int, int);
create function public.admin_store_search_purchases(
  p_query text default null,
  p_status text default null,
  p_limit int default 25,
  p_offset int default 0
)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_q text := lower(trim(coalesce(p_query,'')));
  v_st text := lower(trim(coalesce(p_status,'')));
  v_lim int := least(greatest(coalesce(p_limit, 25), 1), 100);
  v_off int := greatest(coalesce(p_offset, 0), 0);
  v_out jsonb;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;

  with base as (
    select sp.id, sp.user_id, sp.item_id, sp.created_at,
           sp.payment_method, sp.status, sp.coin_paid, sp.try_paid,
           sp.idempotency_key, sp.expected_sku, sp.receipt_hash,
           sp.refund_amount, sp.cancel_reason, sp.cancelled_at, sp.refunded_at,
           p.username, p.display_name, si.name as item_name_cur
    from public.store_purchases sp
    left join public.profiles p on p.id = sp.user_id
    left join public.store_items si on si.id = sp.item_id
  ),
  filt as (
    select b.* from base b
    where (
      v_q = ''
      or lower(coalesce(b.username,'')) like '%' || v_q || '%'
      or lower(coalesce(b.display_name,'')) like '%' || v_q || '%'
      or lower(coalesce(b.item_name_cur,'')) like '%' || v_q || '%'
      or lower(coalesce(b.status,'completed')) like '%' || v_q || '%'
      or lower(coalesce(b.payment_method,'')) like '%' || v_q || '%'
      or lower(coalesce(b.idempotency_key,'')) like '%' || v_q || '%'
      or lower(coalesce(b.expected_sku,'')) like '%' || v_q || '%'
      or lower(coalesce(b.receipt_hash,'')) like '%' || v_q || '%'
      or b.id::text like '%' || v_q || '%'
      or b.user_id::text = v_q
    )
    and (v_st = '' or lower(coalesce(b.status,'completed')) = v_st)
  )
  select jsonb_build_object(
    'ok', true,
    'total', (select count(*) from filt),
    'limit', v_lim,
    'offset', v_off,
    'rows', coalesce((
      select jsonb_agg(q.x order by q.ts desc nulls last)
      from (
        select jsonb_build_object(
          'id', f.id,
          'user_id', f.user_id,
          'username', f.username,
          'display_name', f.display_name,
          'item_id', f.item_id,
          'item_name', coalesce(f.item_name_cur, 'Urun'),
          'payment_method', f.payment_method,
          'coin_paid', f.coin_paid,
          'try_paid', f.try_paid,
          'status', coalesce(f.status, 'completed'),
          'idempotency_key', f.idempotency_key,
          'expected_sku', f.expected_sku,
          'receipt_hash', f.receipt_hash,
          'refund_amount', f.refund_amount,
          'cancel_reason', f.cancel_reason,
          'cancelled_at', f.cancelled_at,
          'refunded_at', f.refunded_at,
          'created_at', f.created_at
        ) as x,
        f.created_at as ts
        from filt f
        order by f.created_at desc nulls last
        limit v_lim offset v_off
      ) q
    ), '[]'::jsonb)
  ) into v_out;
  return v_out;
end $$;
revoke all on function public.admin_store_search_purchases(text, text, int, int) from public, anon;
grant execute on function public.admin_store_search_purchases(text, text, int, int) to authenticated;


