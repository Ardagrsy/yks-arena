-- ============================================================
-- YKS ARENA — Premium Mağaza, Envanter, Kozmetik Profil & Admin Fiyat Yönetimi
-- Geriye uyumlu, tamamen idempotent (tekrar çalıştırılabilir).
-- Mevcut verileri, coin bakiyelerini, jokerleri ve görevleri KORUR.
-- Gerçek parayla coin paketi satışı YOKTUR; yalnızca kozmetik ürünlerdir.
-- ============================================================

-- ---------- 1) profiles.equipped_cosmetics + Hassas Kolon Koruması ----------
alter table public.profiles
  add column if not exists equipped_cosmetics jsonb not null default '{}'::jsonb;

do $$
begin
  alter table public.profiles alter column equipped_cosmetics set default '{}'::jsonb;
  if exists (select 1 from public.profiles where equipped_cosmetics is null) then
    perform set_config('yks.cosmetic_rpc', 'on', true);
    update public.profiles set equipped_cosmetics = '{}'::jsonb where equipped_cosmetics is null;
    perform set_config('yks.cosmetic_rpc', 'off', true);
  end if;
  alter table public.profiles alter column equipped_cosmetics set not null;
end $$;

create or replace function public.guard_profile_sensitive()
returns trigger language plpgsql set search_path = public as $$
declare
  v_allow text;
  v_cosmetic_allow text;
  v_is_client_role boolean;
begin
  -- Doğrudan istemci rolleri (authenticated/anon) veya SECURITY INVOKER oturumları
  -- yks.coin_rpc / yks.cosmetic_rpc ayarlarını taklit ederek korumayı ASLA aşamaz.
  v_is_client_role := current_user in ('anon', 'authenticated');

  if not v_is_client_role then
    if current_user in ('postgres','service_role','supabase_admin') then return new; end if;
    v_allow := current_setting('yks.coin_rpc', true);
    if v_allow = 'on' then return new; end if;
  end if;

  if new.role is distinct from old.role then raise exception 'role_locked'; end if;
  if new.coins is distinct from old.coins then raise exception 'coin_locked'; end if;
  if new.banned_until is distinct from old.banned_until
     or new.chat_banned_until is distinct from old.chat_banned_until then
    raise exception 'ban_locked';
  end if;
  if new.profile_theme is distinct from old.profile_theme then raise exception 'theme_locked'; end if;

  v_cosmetic_allow := case when not v_is_client_role
    then current_setting('yks.cosmetic_rpc', true)
    else null
  end;
  if v_cosmetic_allow is distinct from 'on'
     and new.equipped_cosmetics is distinct from old.equipped_cosmetics then
    raise exception 'cosmetic_locked';
  end if;
  return new;
end $$;

drop trigger if exists trg_guard_profile on public.profiles;
create trigger trg_guard_profile
  before update on public.profiles
  for each row execute function public.guard_profile_sensitive();
alter table public.profiles enable trigger trg_guard_profile;

-- ---------- 2) Mağaza Ürünleri Tablosu ----------
create table if not exists public.store_items (
  id uuid primary key default gen_random_uuid(),
  slug text unique,
  name text not null check (char_length(trim(name)) between 2 and 80),
  description text not null default '',
  category text not null check (category in ('frame','theme','badge','name_effect','anim_effect','collectible')),
  rarity text not null check (rarity in ('normal','rare','epic','legendary')),
  image_url text,
  visual_key text not null default 'default',
  preview_config jsonb not null default '{}'::jsonb,
  coin_enabled boolean not null default true,
  coin_price bigint not null default 0 check (coin_price >= 0),
  iap_enabled boolean not null default false,
  price_try numeric(10,2) not null default 0 check (price_try >= 0),
  iap_product_id_android text,
  iap_product_id_ios text,
  is_active boolean not null default true,
  is_featured boolean not null default false,
  archived boolean not null default false,
  purchase_count bigint not null default 0 check (purchase_count >= 0),
  sort_order int not null default 100,
  created_by uuid references public.profiles(id) on delete set null,
  updated_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.store_items
  add column if not exists slug text,
  add column if not exists name text,
  add column if not exists description text not null default '',
  add column if not exists category text,
  add column if not exists rarity text,
  add column if not exists image_url text,
  add column if not exists visual_key text not null default 'default',
  add column if not exists preview_config jsonb not null default '{}'::jsonb,
  add column if not exists coin_enabled boolean not null default true,
  add column if not exists coin_price bigint not null default 0,
  add column if not exists iap_enabled boolean not null default false,
  add column if not exists price_try numeric(10,2) not null default 0,
  add column if not exists iap_product_id_android text,
  add column if not exists iap_product_id_ios text,
  add column if not exists is_active boolean not null default true,
  add column if not exists is_featured boolean not null default false,
  add column if not exists archived boolean not null default false,
  add column if not exists purchase_count bigint not null default 0,
  add column if not exists sort_order int not null default 100,
  add column if not exists created_by uuid references public.profiles(id) on delete set null,
  add column if not exists updated_by uuid references public.profiles(id) on delete set null,
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists updated_at timestamptz not null default now();

do $$
begin
  alter table public.store_items alter column description set default '';
  alter table public.store_items alter column visual_key set default 'default';
  alter table public.store_items alter column preview_config set default '{}'::jsonb;
  alter table public.store_items alter column coin_enabled set default true;
  alter table public.store_items alter column coin_price set default 0;
  alter table public.store_items alter column iap_enabled set default false;
  alter table public.store_items alter column price_try set default 0;
  alter table public.store_items alter column is_active set default true;
  alter table public.store_items alter column is_featured set default false;
  alter table public.store_items alter column archived set default false;
  alter table public.store_items alter column purchase_count set default 0;
  alter table public.store_items alter column sort_order set default 100;

  if not exists (select 1 from pg_constraint where conrelid = 'public.store_items'::regclass and contype = 'c' and pg_get_constraintdef(oid) ilike '%char_length%name%') then
    if exists (select 1 from public.store_items where name is null or char_length(trim(name)) not between 2 and 80) then
      raise exception 'existing_store_items_invalid_name';
    end if;
    alter table public.store_items add constraint store_items_name_check check (char_length(trim(name)) between 2 and 80);
  end if;

  if not exists (select 1 from pg_constraint where conrelid = 'public.store_items'::regclass and contype = 'c' and pg_get_constraintdef(oid) ilike '%category%') then
    if exists (select 1 from public.store_items where category is null or category not in ('frame','theme','badge','name_effect','anim_effect','collectible')) then
      raise exception 'existing_store_items_invalid_category';
    end if;
    alter table public.store_items add constraint store_items_category_check check (category in ('frame','theme','badge','name_effect','anim_effect','collectible'));
  end if;

  if not exists (select 1 from pg_constraint where conrelid = 'public.store_items'::regclass and contype = 'c' and pg_get_constraintdef(oid) ilike '%rarity%') then
    if exists (select 1 from public.store_items where rarity is null or rarity not in ('normal','rare','epic','legendary')) then
      raise exception 'existing_store_items_invalid_rarity';
    end if;
    alter table public.store_items add constraint store_items_rarity_check check (rarity in ('normal','rare','epic','legendary'));
  end if;

  if not exists (select 1 from pg_constraint where conrelid = 'public.store_items'::regclass and contype = 'c' and pg_get_constraintdef(oid) ilike '%coin_price%') then
    if exists (select 1 from public.store_items where coin_price is null or coin_price < 0) then
      raise exception 'existing_store_items_invalid_coin_price';
    end if;
    alter table public.store_items add constraint store_items_coin_price_check check (coin_price >= 0);
  end if;

  if not exists (select 1 from pg_constraint where conrelid = 'public.store_items'::regclass and contype = 'c' and pg_get_constraintdef(oid) ilike '%price_try%') then
    if exists (select 1 from public.store_items where price_try is null or price_try < 0) then
      raise exception 'existing_store_items_invalid_price_try';
    end if;
    alter table public.store_items add constraint store_items_price_try_check check (price_try >= 0);
  end if;

  if not exists (select 1 from pg_constraint where conrelid = 'public.store_items'::regclass and contype = 'c' and pg_get_constraintdef(oid) ilike '%purchase_count%') then
    if exists (select 1 from public.store_items where purchase_count is null or purchase_count < 0) then
      raise exception 'existing_store_items_invalid_purchase_count';
    end if;
    alter table public.store_items add constraint store_items_purchase_count_check check (purchase_count >= 0);
  end if;

  if not exists (
    select 1 from pg_constraint c join pg_attribute a on a.attrelid = c.conrelid and a.attnum = any(c.conkey)
    where c.conrelid = 'public.store_items'::regclass and c.contype = 'f' and a.attname = 'created_by'
  ) then
    if exists (select 1 from public.store_items s where s.created_by is not null and not exists (select 1 from public.profiles p where p.id = s.created_by)) then
      raise exception 'existing_store_items_orphan_created_by';
    end if;
    alter table public.store_items add constraint store_items_created_by_fkey foreign key (created_by) references public.profiles(id) on delete set null;
  end if;

  if not exists (
    select 1 from pg_constraint c join pg_attribute a on a.attrelid = c.conrelid and a.attnum = any(c.conkey)
    where c.conrelid = 'public.store_items'::regclass and c.contype = 'f' and a.attname = 'updated_by'
  ) then
    if exists (select 1 from public.store_items s where s.updated_by is not null and not exists (select 1 from public.profiles p where p.id = s.updated_by)) then
      raise exception 'existing_store_items_orphan_updated_by';
    end if;
    alter table public.store_items add constraint store_items_updated_by_fkey foreign key (updated_by) references public.profiles(id) on delete set null;
  end if;

  if not exists (
    select 1 from pg_index i
    join pg_class c on c.oid = i.indrelid
    join pg_namespace n on n.oid = c.relnamespace
    join pg_attribute a on a.attrelid = c.oid and a.attnum = any(i.indkey)
    where n.nspname = 'public' and c.relname = 'store_items'
      and i.indisunique and i.indnatts = 1 and a.attname = 'slug'
  ) then
    if exists (select 1 from public.store_items where slug is not null group by slug having count(*) > 1) then
      raise exception 'duplicate_store_items_slug_found';
    end if;
    create unique index idx_store_items_slug_unique on public.store_items(slug);
  end if;
end $$;

create index if not exists idx_store_items_active_sort
  on public.store_items(is_active, archived, sort_order, created_at desc);

alter table public.store_items enable row level security;
drop policy if exists store_items_read on public.store_items;
create policy store_items_read on public.store_items
  for select to authenticated
  using ((is_active = true and archived = false) or public.is_staff_auth());

revoke all on public.store_items from public, anon;
revoke insert, update, delete on public.store_items from authenticated;
grant select on public.store_items to authenticated;
grant select, insert, update, delete on public.store_items to service_role;

-- ---------- 3) Kullanıcı Envanteri ----------
create table if not exists public.user_inventory (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  item_id uuid not null references public.store_items(id) on delete restrict,
  source text not null check (source in ('coin','iap_android','iap_ios','admin_grant')),
  purchase_id uuid,
  item_snapshot jsonb not null default '{}'::jsonb,
  acquired_at timestamptz not null default now(),
  unique(user_id, item_id)
);

alter table public.user_inventory
  add column if not exists user_id uuid references public.profiles(id) on delete cascade,
  add column if not exists item_id uuid references public.store_items(id) on delete restrict,
  add column if not exists source text,
  add column if not exists purchase_id uuid,
  add column if not exists item_snapshot jsonb not null default '{}'::jsonb,
  add column if not exists acquired_at timestamptz not null default now();

do $$
begin
  alter table public.user_inventory alter column item_snapshot set default '{}'::jsonb;
  alter table public.user_inventory alter column acquired_at set default now();

  if not exists (select 1 from pg_constraint where conrelid = 'public.user_inventory'::regclass and contype = 'c' and pg_get_constraintdef(oid) ilike '%source%') then
    if exists (select 1 from public.user_inventory where source is null or source not in ('coin','iap_android','iap_ios','admin_grant')) then
      raise exception 'existing_user_inventory_invalid_source';
    end if;
    alter table public.user_inventory add constraint user_inventory_source_check check (source in ('coin','iap_android','iap_ios','admin_grant'));
  end if;

  if not exists (
    select 1 from pg_constraint c join pg_attribute a on a.attrelid = c.conrelid and a.attnum = any(c.conkey)
    where c.conrelid = 'public.user_inventory'::regclass and c.contype = 'f' and a.attname = 'user_id'
  ) then
    if exists (select 1 from public.user_inventory ui where ui.user_id is null or not exists (select 1 from public.profiles p where p.id = ui.user_id)) then
      raise exception 'existing_user_inventory_orphan_user';
    end if;
    alter table public.user_inventory add constraint user_inventory_user_id_fkey foreign key (user_id) references public.profiles(id) on delete cascade;
  end if;

  if not exists (
    select 1 from pg_constraint c join pg_attribute a on a.attrelid = c.conrelid and a.attnum = any(c.conkey)
    where c.conrelid = 'public.user_inventory'::regclass and c.contype = 'f' and a.attname = 'item_id'
  ) then
    if exists (select 1 from public.user_inventory ui where ui.item_id is null or not exists (select 1 from public.store_items s where s.id = ui.item_id)) then
      raise exception 'existing_user_inventory_orphan_item';
    end if;
    alter table public.user_inventory add constraint user_inventory_item_id_fkey foreign key (item_id) references public.store_items(id) on delete restrict;
  end if;

  if not exists (
    select 1 from pg_index i
    join pg_class c on c.oid = i.indrelid
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relname = 'user_inventory'
      and i.indisunique and i.indnatts = 2
      and exists (select 1 from pg_attribute a where a.attrelid = c.oid and a.attnum = any(i.indkey) and a.attname = 'user_id')
      and exists (select 1 from pg_attribute a where a.attrelid = c.oid and a.attnum = any(i.indkey) and a.attname = 'item_id')
  ) then
    if exists (select 1 from public.user_inventory group by user_id, item_id having count(*) > 1) then
      raise exception 'duplicate_user_inventory_rows_found';
    end if;
    create unique index idx_user_inventory_user_item on public.user_inventory(user_id, item_id);
  end if;
end $$;

create index if not exists idx_user_inventory_user
  on public.user_inventory(user_id, acquired_at desc);

alter table public.user_inventory enable row level security;
drop policy if exists user_inventory_own_read on public.user_inventory;
create policy user_inventory_own_read on public.user_inventory
  for select to authenticated
  using (user_id = auth.uid() or public.is_staff_auth());

revoke all on public.user_inventory from public, anon;
revoke insert, update, delete on public.user_inventory from authenticated;
grant select on public.user_inventory to authenticated;
grant select, insert, update, delete on public.user_inventory to service_role;

-- ---------- 4) Satın Alma & Makbuz Kayıtları ----------
create table if not exists public.store_purchases (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  item_id uuid not null references public.store_items(id) on delete restrict,
  payment_method text not null check (payment_method in ('coin','google_play','apple_iap')),
  status text not null check (status in ('pending','completed','cancelled','failed','refunded')),
  coin_paid bigint not null default 0 check (coin_paid >= 0),
  try_paid numeric(10,2) not null default 0 check (try_paid >= 0),
  expected_sku text,
  intent_snapshot jsonb,
  platform_tx_id text,
  receipt_hash text,
  receipt_payload jsonb,
  idempotency_key text,
  verified_at timestamptz,
  created_at timestamptz not null default now()
);

alter table public.store_purchases
  add column if not exists user_id uuid references public.profiles(id) on delete cascade,
  add column if not exists item_id uuid references public.store_items(id) on delete restrict,
  add column if not exists payment_method text,
  add column if not exists status text,
  add column if not exists coin_paid bigint not null default 0,
  add column if not exists try_paid numeric(10,2) not null default 0,
  add column if not exists expected_sku text,
  add column if not exists intent_snapshot jsonb,
  add column if not exists platform_tx_id text,
  add column if not exists receipt_hash text,
  add column if not exists receipt_payload jsonb,
  add column if not exists idempotency_key text,
  add column if not exists verified_at timestamptz,
  add column if not exists created_at timestamptz not null default now();

do $$
begin
  alter table public.store_purchases alter column coin_paid set default 0;
  alter table public.store_purchases alter column try_paid set default 0;
  alter table public.store_purchases alter column created_at set default now();

  if not exists (select 1 from pg_constraint where conrelid = 'public.store_purchases'::regclass and contype = 'c' and pg_get_constraintdef(oid) ilike '%payment_method%') then
    if exists (select 1 from public.store_purchases where payment_method is null or payment_method not in ('coin','google_play','apple_iap')) then
      raise exception 'existing_store_purchases_invalid_payment_method';
    end if;
    alter table public.store_purchases add constraint store_purchases_payment_method_check check (payment_method in ('coin','google_play','apple_iap'));
  end if;

  if not exists (select 1 from pg_constraint where conrelid = 'public.store_purchases'::regclass and contype = 'c' and pg_get_constraintdef(oid) ilike '%status%') then
    if exists (select 1 from public.store_purchases where status is null or status not in ('pending','completed','cancelled','failed','refunded')) then
      raise exception 'existing_store_purchases_invalid_status';
    end if;
    alter table public.store_purchases add constraint store_purchases_status_check check (status in ('pending','completed','cancelled','failed','refunded'));
  end if;

  if not exists (select 1 from pg_constraint where conrelid = 'public.store_purchases'::regclass and contype = 'c' and pg_get_constraintdef(oid) ilike '%coin_paid%') then
    if exists (select 1 from public.store_purchases where coin_paid is null or coin_paid < 0) then
      raise exception 'existing_store_purchases_invalid_coin_paid';
    end if;
    alter table public.store_purchases add constraint store_purchases_coin_paid_check check (coin_paid >= 0);
  end if;

  if not exists (select 1 from pg_constraint where conrelid = 'public.store_purchases'::regclass and contype = 'c' and pg_get_constraintdef(oid) ilike '%try_paid%') then
    if exists (select 1 from public.store_purchases where try_paid is null or try_paid < 0) then
      raise exception 'existing_store_purchases_invalid_try_paid';
    end if;
    alter table public.store_purchases add constraint store_purchases_try_paid_check check (try_paid >= 0);
  end if;

  if not exists (
    select 1 from pg_constraint c join pg_attribute a on a.attrelid = c.conrelid and a.attnum = any(c.conkey)
    where c.conrelid = 'public.store_purchases'::regclass and c.contype = 'f' and a.attname = 'user_id'
  ) then
    if exists (select 1 from public.store_purchases sp where sp.user_id is null or not exists (select 1 from public.profiles p where p.id = sp.user_id)) then
      raise exception 'existing_store_purchases_orphan_user';
    end if;
    alter table public.store_purchases add constraint store_purchases_user_id_fkey foreign key (user_id) references public.profiles(id) on delete cascade;
  end if;

  if not exists (
    select 1 from pg_constraint c join pg_attribute a on a.attrelid = c.conrelid and a.attnum = any(c.conkey)
    where c.conrelid = 'public.store_purchases'::regclass and c.contype = 'f' and a.attname = 'item_id'
  ) then
    if exists (select 1 from public.store_purchases sp where sp.item_id is null or not exists (select 1 from public.store_items s where s.id = sp.item_id)) then
      raise exception 'existing_store_purchases_orphan_item';
    end if;
    alter table public.store_purchases add constraint store_purchases_item_id_fkey foreign key (item_id) references public.store_items(id) on delete restrict;
  end if;

  if not exists (
    select 1 from pg_constraint c join pg_attribute a on a.attrelid = c.conrelid and a.attnum = any(c.conkey)
    where c.conrelid = 'public.user_inventory'::regclass and c.contype = 'f' and a.attname = 'purchase_id'
  ) then
    if exists (select 1 from public.user_inventory ui where ui.purchase_id is not null and not exists (select 1 from public.store_purchases sp where sp.id = ui.purchase_id)) then
      raise exception 'existing_user_inventory_orphan_purchase';
    end if;
    alter table public.user_inventory add constraint user_inventory_purchase_id_fkey foreign key (purchase_id) references public.store_purchases(id) on delete set null;
  end if;

  if to_regclass('public.idx_store_purchases_platform_tx') is null then
    if exists (select 1 from public.store_purchases where platform_tx_id is not null group by payment_method, platform_tx_id having count(*) > 1) then
      raise exception 'duplicate_store_purchases_platform_tx';
    end if;
    create unique index idx_store_purchases_platform_tx
      on public.store_purchases(payment_method, platform_tx_id)
      where platform_tx_id is not null;
  end if;

  if to_regclass('public.idx_store_purchases_receipt_hash') is null then
    if exists (select 1 from public.store_purchases where receipt_hash is not null and status = 'completed' group by receipt_hash having count(*) > 1) then
      raise exception 'duplicate_store_purchases_receipt_hash';
    end if;
    create unique index idx_store_purchases_receipt_hash
      on public.store_purchases(receipt_hash)
      where receipt_hash is not null and status = 'completed';
  end if;

  if to_regclass('public.idx_store_purchases_idem') is null then
    if exists (select 1 from public.store_purchases where idempotency_key is not null group by user_id, idempotency_key having count(*) > 1) then
      raise exception 'duplicate_store_purchases_idempotency_key';
    end if;
    create unique index idx_store_purchases_idem
      on public.store_purchases(user_id, idempotency_key)
      where idempotency_key is not null;
  end if;
end $$;

create index if not exists idx_store_purchases_user
  on public.store_purchases(user_id, created_at desc);

alter table public.store_purchases enable row level security;
drop policy if exists store_purchases_own_read on public.store_purchases;
create policy store_purchases_own_read on public.store_purchases
  for select to authenticated
  using (user_id = auth.uid() or public.is_staff_auth());

-- Ham makbuz (receipt_payload), token (platform_tx_id), hash (receipt_hash) ve idempotency_key
-- alanları normal authenticated kullanıcılara KAPALIDIR; yalnızca güvenli özet kolonları okunabilir.
-- Edge Function (service_role) tüm kolonlara tam erişimini korur.
revoke all on public.store_purchases from public, anon, authenticated;
grant select (
  id,
  user_id,
  item_id,
  payment_method,
  status,
  coin_paid,
  try_paid,
  verified_at,
  created_at
) on public.store_purchases to authenticated;
grant select, insert, update, delete on public.store_purchases to service_role;

-- ---------- 5) Fiyat Değişikliği Denetim Geçmişi ----------
create table if not exists public.store_price_history (
  id uuid primary key default gen_random_uuid(),
  item_id uuid not null references public.store_items(id) on delete cascade,
  actor_id uuid references public.profiles(id) on delete set null,
  old_coin_enabled boolean,
  new_coin_enabled boolean,
  old_coin_price bigint,
  new_coin_price bigint,
  old_iap_enabled boolean,
  new_iap_enabled boolean,
  old_price_try numeric(10,2),
  new_price_try numeric(10,2),
  reason text,
  created_at timestamptz not null default now()
);

alter table public.store_price_history
  add column if not exists item_id uuid references public.store_items(id) on delete cascade,
  add column if not exists actor_id uuid references public.profiles(id) on delete set null,
  add column if not exists old_coin_enabled boolean,
  add column if not exists new_coin_enabled boolean,
  add column if not exists old_coin_price bigint,
  add column if not exists new_coin_price bigint,
  add column if not exists old_iap_enabled boolean,
  add column if not exists new_iap_enabled boolean,
  add column if not exists old_price_try numeric(10,2),
  add column if not exists new_price_try numeric(10,2),
  add column if not exists reason text,
  add column if not exists created_at timestamptz not null default now();

do $$
begin
  if not exists (
    select 1 from pg_constraint c join pg_attribute a on a.attrelid = c.conrelid and a.attnum = any(c.conkey)
    where c.conrelid = 'public.store_price_history'::regclass and c.contype = 'f' and a.attname = 'item_id'
  ) then
    if exists (select 1 from public.store_price_history h where h.item_id is null or not exists (select 1 from public.store_items s where s.id = h.item_id)) then
      raise exception 'existing_store_price_history_orphan_item';
    end if;
    alter table public.store_price_history add constraint store_price_history_item_id_fkey foreign key (item_id) references public.store_items(id) on delete cascade;
  end if;

  if not exists (
    select 1 from pg_constraint c join pg_attribute a on a.attrelid = c.conrelid and a.attnum = any(c.conkey)
    where c.conrelid = 'public.store_price_history'::regclass and c.contype = 'f' and a.attname = 'actor_id'
  ) then
    if exists (select 1 from public.store_price_history h where h.actor_id is not null and not exists (select 1 from public.profiles p where p.id = h.actor_id)) then
      raise exception 'existing_store_price_history_orphan_actor';
    end if;
    alter table public.store_price_history add constraint store_price_history_actor_id_fkey foreign key (actor_id) references public.profiles(id) on delete set null;
  end if;
end $$;

create index if not exists idx_store_price_history_item
  on public.store_price_history(item_id, created_at desc);

alter table public.store_price_history enable row level security;
drop policy if exists store_price_history_staff_read on public.store_price_history;
create policy store_price_history_staff_read on public.store_price_history
  for select to authenticated
  using (public.is_staff_auth());

revoke all on public.store_price_history from public, anon;
revoke insert, update, delete on public.store_price_history from authenticated;
grant select on public.store_price_history to authenticated;
grant select, insert, update, delete on public.store_price_history to service_role;

-- ---------- 6) Storage Bucket (Ürün Görselleri için — Hatalar Sessizce Yutulmaz) ----------
do $$
begin
  if to_regclass('storage.buckets') is null or to_regclass('storage.objects') is null then
    raise exception 'storage_schema_missing';
  end if;

  insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values (
    'store-assets',
    'store-assets',
    true,
    5242880,
    array['image/png','image/jpeg','image/webp','image/gif']
  )
  on conflict (id) do update set
    public = true,
    file_size_limit = 5242880,
    allowed_mime_types = array['image/png','image/jpeg','image/webp','image/gif'];

  execute 'drop policy if exists store_assets_public_read on storage.objects';
  execute 'create policy store_assets_public_read on storage.objects for select to authenticated, anon using (bucket_id = ''store-assets'')';

  execute 'drop policy if exists store_assets_admin_write on storage.objects';
  execute 'drop policy if exists store_assets_admin_insert on storage.objects';
  execute 'drop policy if exists store_assets_admin_update on storage.objects';
  execute 'drop policy if exists store_assets_admin_delete on storage.objects';

  execute 'create policy store_assets_admin_insert on storage.objects for insert to authenticated with check (bucket_id = ''store-assets'' and public.is_admin_auth() and name like ''items/%'' and lower(name) ~ ''\.(png|jpe?g|webp|gif)$'')';
  execute 'create policy store_assets_admin_update on storage.objects for update to authenticated using (bucket_id = ''store-assets'' and public.is_admin_auth()) with check (bucket_id = ''store-assets'' and public.is_admin_auth() and name like ''items/%'' and lower(name) ~ ''\.(png|jpe?g|webp|gif)$'')';
  execute 'create policy store_assets_admin_delete on storage.objects for delete to authenticated using (bucket_id = ''store-assets'' and public.is_admin_auth())';
end $$;

-- ---------- 7) Mağaza Katalog & Envanter Okuma RPC'leri ----------
create or replace function public.store_catalog_list(p_include_inactive boolean default false)
returns table (
  id uuid,
  slug text,
  name text,
  description text,
  category text,
  rarity text,
  image_url text,
  visual_key text,
  preview_config jsonb,
  coin_enabled boolean,
  coin_price bigint,
  iap_enabled boolean,
  price_try numeric,
  iap_product_id_android text,
  iap_product_id_ios text,
  is_active boolean,
  is_featured boolean,
  purchase_count bigint,
  sort_order int,
  owned boolean,
  acquired_at timestamptz,
  created_at timestamptz
)
language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_inc boolean;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  v_inc := coalesce(p_include_inactive, false) and public.is_staff_auth();
  return query
    select
      s.id, s.slug, s.name, s.description, s.category, s.rarity,
      s.image_url, s.visual_key, s.preview_config,
      s.coin_enabled, s.coin_price,
      case when v_inc then s.iap_enabled
        else (
          s.iap_enabled
          and (
            nullif(trim(coalesce(s.iap_product_id_android, '')), '') is not null
            or nullif(trim(coalesce(s.iap_product_id_ios, '')), '') is not null
          )
        )
      end as iap_enabled,
      s.price_try,
      s.iap_product_id_android, s.iap_product_id_ios,
      s.is_active, s.is_featured, s.purchase_count, s.sort_order,
      (ui.id is not null) as owned,
      ui.acquired_at,
      s.created_at
    from public.store_items s
    left join public.user_inventory ui
      on ui.item_id = s.id and ui.user_id = v_uid
    where s.archived = false
      and (v_inc or s.is_active = true)
    order by s.is_featured desc, s.sort_order asc, s.created_at desc;
end $$;
revoke execute on function public.store_catalog_list(boolean) from public, anon;
grant execute on function public.store_catalog_list(boolean) to authenticated;

create or replace function public.store_my_inventory()
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_eq jsonb; v_items jsonb;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  select coalesce(equipped_cosmetics, '{}'::jsonb) into v_eq
    from public.profiles where id = v_uid;
  select coalesce(jsonb_agg(row_to_json(t) order by t.acquired_at desc), '[]'::jsonb) into v_items
    from (
      select
        ui.id as inventory_id,
        ui.item_id,
        ui.source,
        ui.acquired_at,
        coalesce(s.name, ui.item_snapshot->>'name', 'Kozmetik Ürün') as name,
        coalesce(s.description, ui.item_snapshot->>'description', '') as description,
        coalesce(s.category, ui.item_snapshot->>'category', 'collectible') as category,
        coalesce(s.rarity, ui.item_snapshot->>'rarity', 'normal') as rarity,
        coalesce(s.image_url, ui.item_snapshot->>'image_url') as image_url,
        coalesce(s.visual_key, ui.item_snapshot->>'visual_key', 'default') as visual_key,
        coalesce(s.preview_config, ui.item_snapshot->'preview_config', '{}'::jsonb) as preview_config,
        coalesce(ui.item_snapshot, '{}'::jsonb) as item_snapshot
      from public.user_inventory ui
      left join public.store_items s on s.id = ui.item_id
      where ui.user_id = v_uid
    ) t;
  return jsonb_build_object('equipped', coalesce(v_eq, '{}'::jsonb), 'items', v_items);
end $$;
revoke execute on function public.store_my_inventory() from public, anon;
grant execute on function public.store_my_inventory() to authenticated;

create or replace function public.store_my_purchases()
returns table (
  id uuid,
  item_id uuid,
  item_name text,
  category text,
  rarity text,
  payment_method text,
  status text,
  coin_paid bigint,
  try_paid numeric,
  verified_at timestamptz,
  created_at timestamptz
)
language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  return query
    select
      p.id,
      p.item_id,
      coalesce(s.name, ui.item_snapshot->>'name', p.intent_snapshot->>'name', 'Kozmetik Ürün') as item_name,
      coalesce(s.category, ui.item_snapshot->>'category', p.intent_snapshot->>'category', 'collectible') as category,
      coalesce(s.rarity, ui.item_snapshot->>'rarity', p.intent_snapshot->>'rarity', 'normal') as rarity,
      p.payment_method,
      p.status,
      p.coin_paid,
      p.try_paid,
      p.verified_at,
      p.created_at
    from public.store_purchases p
    left join public.store_items s on s.id = p.item_id
    left join public.user_inventory ui on ui.purchase_id = p.id and ui.user_id = v_uid
    where p.user_id = v_uid
    order by p.created_at desc
    limit 100;
end $$;
revoke execute on function public.store_my_purchases() from public, anon;
grant execute on function public.store_my_purchases() to authenticated;

-- ---------- 8) Coin ile Atomik Satın Alma (Çift harcama & tekrar alım engelli) ----------
create or replace function public.store_buy_with_coin(p_item_id uuid, p_ref text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_item public.store_items%rowtype;
  v_bal bigint;
  v_pid uuid;
  v_ref text;
  v_snap jsonb;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_item_id is null then raise exception 'invalid_item'; end if;

  -- Kullanıcı satırını önce kilitle (eşzamanlı çift harcamayı ve kilit sırası çakışmasını önler)
  select coins into v_bal from public.profiles where id = v_uid for update;
  if v_bal is null then raise exception 'no_user'; end if;

  select * into v_item from public.store_items where id = p_item_id for update;
  if not found or v_item.archived or not v_item.is_active then
    raise exception 'item_unavailable';
  end if;
  if not v_item.coin_enabled or v_item.coin_price <= 0 then
    raise exception 'coin_purchase_disabled';
  end if;

  v_ref := nullif(trim(coalesce(p_ref, '')), '');
  if v_ref is not null then
    if exists (
      select 1 from public.store_purchases
      where user_id = v_uid and idempotency_key = v_ref and item_id = p_item_id and status = 'completed'
    ) then
      return jsonb_build_object('ok', true, 'already', true, 'new_balance', v_bal, 'item_id', p_item_id);
    end if;
    if exists (
      select 1 from public.store_purchases where user_id = v_uid and idempotency_key = v_ref
    ) or exists (
      select 1 from public.coin_transactions where user_id = v_uid and kind = 'store_purchase' and ref = v_ref
    ) then
      raise exception 'duplicate_purchase_ref';
    end if;
  end if;

  -- Aynı ürünün tekrar satın alınmasını engelle
  if exists (select 1 from public.user_inventory where user_id = v_uid and item_id = p_item_id) then
    raise exception 'already_owned';
  end if;

  if v_bal < v_item.coin_price then raise exception 'insufficient_coins'; end if;

  v_bal := v_bal - v_item.coin_price;
  perform set_config('yks.coin_rpc', 'on', true);
  update public.profiles set coins = v_bal where id = v_uid;
  perform set_config('yks.coin_rpc', 'off', true);
  if (select coins from public.profiles where id = v_uid) is distinct from v_bal then
    raise exception 'coin_write_failed';
  end if;

  insert into public.store_purchases(
    user_id, item_id, payment_method, status, coin_paid, idempotency_key, verified_at
  ) values (
    v_uid, p_item_id, 'coin', 'completed', v_item.coin_price, v_ref, now()
  ) returning id into v_pid;

  insert into public.coin_transactions(
    user_id, amount, kind, ref, reason, actor_id, balance_after
  ) values (
    v_uid, -v_item.coin_price, 'store_purchase',
    coalesce(v_ref, 'store:' || p_item_id::text || ':' || v_pid::text),
    'Mağaza: ' || v_item.name,
    v_uid, v_bal
  );

  v_snap := jsonb_build_object(
    'name', v_item.name,
    'description', v_item.description,
    'category', v_item.category,
    'rarity', v_item.rarity,
    'image_url', v_item.image_url,
    'visual_key', v_item.visual_key,
    'preview_config', v_item.preview_config,
    'coin_paid', v_item.coin_price
  );

  insert into public.user_inventory(user_id, item_id, source, purchase_id, item_snapshot)
  values (v_uid, p_item_id, 'coin', v_pid, v_snap);

  update public.store_items
    set purchase_count = purchase_count + 1, updated_at = now()
    where id = p_item_id;

  return jsonb_build_object(
    'ok', true,
    'new_balance', v_bal,
    'price_paid', v_item.coin_price,
    'item_id', p_item_id,
    'category', v_item.category,
    'purchase_id', v_pid
  );
end $$;
revoke execute on function public.store_buy_with_coin(uuid, text) from public, anon;
grant execute on function public.store_buy_with_coin(uuid, text) to authenticated;

-- ---------- 9) Kozmetik Takma / Çıkarma (Sahiplik doğrulamalı) ----------
create or replace function public.store_equip_item(p_item_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_inv public.user_inventory%rowtype;
  v_item public.store_items%rowtype;
  v_cat text;
  v_payload jsonb;
  v_eq jsonb;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_item_id is null then raise exception 'invalid_item'; end if;
  select * into v_inv from public.user_inventory where user_id = v_uid and item_id = p_item_id;
  if not found then raise exception 'not_owned'; end if;

  select * into v_item from public.store_items where id = p_item_id;
  v_cat := coalesce(v_item.category, v_inv.item_snapshot->>'category', 'collectible');

  v_payload := jsonb_build_object(
    'item_id', p_item_id,
    'name', coalesce(v_item.name, v_inv.item_snapshot->>'name'),
    'category', v_cat,
    'rarity', coalesce(v_item.rarity, v_inv.item_snapshot->>'rarity', 'normal'),
    'visual_key', coalesce(v_item.visual_key, v_inv.item_snapshot->>'visual_key', 'default'),
    'image_url', coalesce(v_item.image_url, v_inv.item_snapshot->>'image_url'),
    'preview_config', coalesce(v_item.preview_config, v_inv.item_snapshot->'preview_config', '{}'::jsonb)
  );

  select coalesce(equipped_cosmetics, '{}'::jsonb) into v_eq
    from public.profiles where id = v_uid for update;
  if not found then raise exception 'no_user'; end if;
  v_eq := coalesce(v_eq, '{}'::jsonb) || jsonb_build_object(v_cat, v_payload);

  perform set_config('yks.cosmetic_rpc', 'on', true);
  update public.profiles set equipped_cosmetics = v_eq where id = v_uid;
  perform set_config('yks.cosmetic_rpc', 'off', true);
  return v_eq;
end $$;
revoke execute on function public.store_equip_item(uuid) from public, anon;
grant execute on function public.store_equip_item(uuid) to authenticated;

create or replace function public.store_unequip_slot(p_slot text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_eq jsonb;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_slot is null or p_slot not in ('frame','theme','badge','name_effect','anim_effect','collectible') then
    raise exception 'invalid_slot';
  end if;
  select coalesce(equipped_cosmetics, '{}'::jsonb) into v_eq
    from public.profiles where id = v_uid for update;
  if not found then raise exception 'no_user'; end if;
  v_eq := coalesce(v_eq, '{}'::jsonb) - p_slot;
  perform set_config('yks.cosmetic_rpc', 'on', true);
  update public.profiles set equipped_cosmetics = v_eq where id = v_uid;
  perform set_config('yks.cosmetic_rpc', 'off', true);
  return v_eq;
end $$;
revoke execute on function public.store_unequip_slot(text) from public, anon;
grant execute on function public.store_unequip_slot(text) to authenticated;

-- ---------- 10) Premium Ödeme Niyeti & Sunucu Makbuz Doğrulaması ----------
-- İstemci yalnızca "pending" niyet açabilir veya iptal/hata bildirebilir;
-- ASLA ürünü doğrudan hesabına tanımlayamaz.
create or replace function public.store_create_iap_intent(p_item_id uuid, p_platform text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_item public.store_items%rowtype;
  v_method text;
  v_sku text;
  v_pid uuid;
  v_locked_try numeric(10,2);
  v_intent_snap jsonb;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_item_id is null then raise exception 'invalid_item'; end if;
  if p_platform is null or p_platform not in ('android','ios') then raise exception 'invalid_platform'; end if;
  select * into v_item from public.store_items where id = p_item_id;
  if not found or v_item.archived or not v_item.is_active then raise exception 'item_unavailable'; end if;
  if not v_item.iap_enabled or v_item.price_try <= 0 then raise exception 'iap_disabled'; end if;
  if exists (select 1 from public.user_inventory where user_id = v_uid and item_id = p_item_id) then
    raise exception 'already_owned';
  end if;

  v_method := case when p_platform = 'ios' then 'apple_iap' else 'google_play' end;
  -- Gerçek mağaza SKU'su tanımlı değilse otomatik tahmin yapılmaz; satın alma güvenli biçimde devre dışı bırakılır.
  v_sku := case when p_platform = 'ios'
    then nullif(trim(coalesce(v_item.iap_product_id_ios, '')), '')
    else nullif(trim(coalesce(v_item.iap_product_id_android, '')), '')
  end;
  if v_sku is null then
    raise exception 'iap_sku_not_configured';
  end if;

  -- Fiyat değişikliği sırasında tutarlılık için ödeme başlangıcındaki fiyat, SKU ve ürün özeti kilitlenir.
  v_locked_try := round(v_item.price_try::numeric, 2);
  v_intent_snap := jsonb_build_object(
    'name', v_item.name,
    'description', v_item.description,
    'category', v_item.category,
    'rarity', v_item.rarity,
    'image_url', v_item.image_url,
    'visual_key', v_item.visual_key,
    'preview_config', v_item.preview_config,
    'try_paid', v_locked_try,
    'sku', v_sku
  );

  insert into public.store_purchases(
    user_id, item_id, payment_method, status, try_paid, expected_sku, intent_snapshot
  ) values (
    v_uid, p_item_id, v_method, 'pending', v_locked_try, v_sku, v_intent_snap
  ) returning id into v_pid;

  return jsonb_build_object(
    'purchase_id', v_pid,
    'item_id', p_item_id,
    'name', v_item.name,
    'price_try', v_locked_try,
    'payment_method', v_method,
    'product_id', v_sku
  );
end $$;
revoke execute on function public.store_create_iap_intent(uuid, text) from public, anon;
grant execute on function public.store_create_iap_intent(uuid, text) to authenticated;

create or replace function public.store_cancel_iap_intent(p_purchase_id uuid, p_status text default 'cancelled')
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if p_purchase_id is null then return; end if;
  if p_status is null or p_status not in ('cancelled','failed') then raise exception 'invalid_status'; end if;
  update public.store_purchases
    set status = p_status
    where id = p_purchase_id and user_id = auth.uid() and status = 'pending';
end $$;
revoke execute on function public.store_cancel_iap_intent(uuid, text) from public, anon;
grant execute on function public.store_cancel_iap_intent(uuid, text) to authenticated;

-- SADECE sunucu / Supabase Edge Function (service_role) tarafından çağrılır; istemci oturumu reddedilir!
drop function if exists public.store_complete_verified_iap(uuid,uuid,text,text,numeric,jsonb,uuid);
drop function if exists public.store_complete_verified_iap(uuid,uuid,text,text,numeric,jsonb,uuid,text);
create or replace function public.store_complete_verified_iap(
  p_user_id uuid,
  p_item_id uuid,
  p_payment_method text,
  p_platform_tx_id text,
  p_try_paid numeric default null,
  p_receipt jsonb default null,
  p_purchase_id uuid default null,
  p_receipt_hash text default null,
  p_expected_sku text default null
)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_item public.store_items%rowtype;
  v_existing public.store_purchases%rowtype;
  v_pur public.store_purchases%rowtype;
  v_pid uuid;
  v_src text;
  v_snap jsonb;
  v_rhash text;
  v_tx_id text;
  v_sku text;
  v_locked_sku text;
  v_req_sku text;
  v_expected_try numeric(10,2);
begin
  if current_user not in ('postgres','service_role','supabase_admin') then
    raise exception 'payment_server_only';
  end if;
  v_tx_id := nullif(trim(coalesce(p_platform_tx_id, '')), '');
  if p_user_id is null or p_item_id is null or v_tx_id is null then
    raise exception 'invalid_iap_payload';
  end if;
  if p_payment_method is null or p_payment_method not in ('google_play','apple_iap') then
    raise exception 'invalid_payment_method';
  end if;
  if p_try_paid is not null and p_try_paid < 0 then
    raise exception 'invalid_price';
  end if;
  if not exists (select 1 from public.profiles where id = p_user_id) then
    raise exception 'no_user';
  end if;

  v_rhash := nullif(trim(coalesce(p_receipt_hash, '')), '');
  v_req_sku := nullif(trim(coalesce(p_expected_sku, '')), '');

  -- Aynı transaction ID veya makbuz hash'i tekrar kullanılırsa kontrol et
  select * into v_existing
    from public.store_purchases
    where status = 'completed'
      and (
        (payment_method = p_payment_method and platform_tx_id = v_tx_id)
        or (v_rhash is not null and receipt_hash = v_rhash)
      )
    limit 1;

  if found then
    if v_existing.user_id = p_user_id
       and v_existing.item_id = p_item_id
       and v_existing.payment_method = p_payment_method then
      return jsonb_build_object('ok', true, 'already', true, 'item_id', p_item_id);
    end if;
    raise exception 'receipt_already_used';
  end if;

  select * into v_item from public.store_items where id = p_item_id for update;
  if not found then raise exception 'item_not_found'; end if;
  if v_item.archived or not v_item.is_active then raise exception 'item_unavailable'; end if;
  if not v_item.iap_enabled or v_item.price_try <= 0 then raise exception 'iap_disabled'; end if;

  v_sku := case when p_payment_method = 'apple_iap'
    then nullif(trim(coalesce(v_item.iap_product_id_ios, '')), '')
    else nullif(trim(coalesce(v_item.iap_product_id_android, '')), '')
  end;
  if v_sku is null then
    raise exception 'iap_sku_not_configured';
  end if;

  if exists (select 1 from public.user_inventory where user_id = p_user_id and item_id = p_item_id) then
    raise exception 'already_owned';
  end if;

  v_src := case when p_payment_method = 'apple_iap' then 'iap_ios' else 'iap_android' end;

  if p_purchase_id is not null then
    select * into v_pur
      from public.store_purchases
      where id = p_purchase_id
        and user_id = p_user_id
        and item_id = p_item_id
        and payment_method = p_payment_method
        and status = 'pending'
      for update;

    if not found then
      raise exception 'pending_purchase_mismatch';
    end if;

    v_locked_sku := coalesce(nullif(trim(coalesce(v_pur.expected_sku, '')), ''), v_sku);
    if v_req_sku is not null and v_req_sku is distinct from v_locked_sku then
      raise exception 'product_sku_mismatch';
    end if;

    -- Satın alma başlatılırken kaydedilen fiyatla doğrulama tutarlılığı zorunludur.
    v_expected_try := round(coalesce(nullif(v_pur.try_paid, 0), v_item.price_try)::numeric, 2);
    if p_try_paid is not null and round(p_try_paid::numeric, 2) is distinct from v_expected_try then
      raise exception 'iap_price_mismatch';
    end if;

    update public.store_purchases
      set status = 'completed',
          try_paid = v_expected_try,
          expected_sku = v_locked_sku,
          platform_tx_id = v_tx_id,
          receipt_hash = coalesce(v_rhash, receipt_hash),
          receipt_payload = p_receipt,
          verified_at = now()
      where id = v_pur.id
      returning id into v_pid;

    v_snap := jsonb_build_object(
      'name', coalesce(nullif(v_pur.intent_snapshot->>'name', ''), v_item.name),
      'description', coalesce(v_pur.intent_snapshot->>'description', v_item.description),
      'category', coalesce(nullif(v_pur.intent_snapshot->>'category', ''), v_item.category),
      'rarity', coalesce(nullif(v_pur.intent_snapshot->>'rarity', ''), v_item.rarity),
      'image_url', coalesce(v_pur.intent_snapshot->>'image_url', v_item.image_url),
      'visual_key', coalesce(nullif(v_pur.intent_snapshot->>'visual_key', ''), v_item.visual_key),
      'preview_config', coalesce(v_pur.intent_snapshot->'preview_config', v_item.preview_config),
      'try_paid', v_expected_try
    );
  else
    if v_req_sku is not null and v_req_sku is distinct from v_sku then
      raise exception 'product_sku_mismatch';
    end if;
    -- İstemciden/dış çağrıdan gelen tutara güvenilmez; ürünün veritabanındaki fiyatıyla tutarlılık zorunludur.
    v_expected_try := round(v_item.price_try::numeric, 2);
    if p_try_paid is not null and round(p_try_paid::numeric, 2) is distinct from v_expected_try then
      raise exception 'iap_price_mismatch';
    end if;

    insert into public.store_purchases(
      user_id, item_id, payment_method, status, try_paid, expected_sku, platform_tx_id, receipt_hash, receipt_payload, verified_at
    ) values (
      p_user_id, p_item_id, p_payment_method, 'completed',
      v_expected_try, v_sku, v_tx_id, v_rhash, p_receipt, now()
    ) returning id into v_pid;

    v_snap := jsonb_build_object(
      'name', v_item.name,
      'description', v_item.description,
      'category', v_item.category,
      'rarity', v_item.rarity,
      'image_url', v_item.image_url,
      'visual_key', v_item.visual_key,
      'preview_config', v_item.preview_config,
      'try_paid', v_expected_try
    );
  end if;

  insert into public.user_inventory(user_id, item_id, source, purchase_id, item_snapshot)
  values (p_user_id, p_item_id, v_src, v_pid, v_snap);

  update public.store_items
    set purchase_count = purchase_count + 1, updated_at = now()
    where id = p_item_id;

  return jsonb_build_object('ok', true, 'purchase_id', v_pid, 'item_id', p_item_id);
end $$;
revoke execute on function public.store_complete_verified_iap(uuid,uuid,text,text,numeric,jsonb,uuid,text,text) from public, anon, authenticated;
grant execute on function public.store_complete_verified_iap(uuid,uuid,text,text,numeric,jsonb,uuid,text,text) to service_role;

-- ---------- 11) Admin Mağaza Yönetimi RPC'leri ----------
create or replace function public.admin_store_upsert_item(
  p_id uuid default null,
  p_name text default null,
  p_description text default '',
  p_category text default 'frame',
  p_rarity text default 'normal',
  p_image_url text default null,
  p_visual_key text default 'default',
  p_preview_config jsonb default '{}'::jsonb,
  p_coin_enabled boolean default true,
  p_coin_price bigint default 0,
  p_iap_enabled boolean default false,
  p_price_try numeric default 0,
  p_iap_product_id_android text default null,
  p_iap_product_id_ios text default null,
  p_is_active boolean default true,
  p_is_featured boolean default false,
  p_sort_order int default 100
)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_old public.store_items%rowtype;
  v_id uuid;
  v_slug text;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if p_name is null or char_length(trim(p_name)) < 2 or char_length(trim(p_name)) > 80 then raise exception 'invalid_name'; end if;
  if p_category is null or p_category not in ('frame','theme','badge','name_effect','anim_effect','collectible') then raise exception 'invalid_category'; end if;
  if p_rarity is null or p_rarity not in ('normal','rare','epic','legendary') then raise exception 'invalid_rarity'; end if;
  if nullif(trim(coalesce(p_image_url, '')), '') is not null and trim(p_image_url) !~* '^https?://' then
    raise exception 'invalid_image_url';
  end if;
  if coalesce(p_coin_price, 0) < 0 or coalesce(p_price_try, 0) < 0 then raise exception 'invalid_price'; end if;
  if not coalesce(p_coin_enabled, false) and not coalesce(p_iap_enabled, false) then
    raise exception 'at_least_one_payment_method';
  end if;
  if coalesce(p_coin_enabled, false) and coalesce(p_coin_price, 0) <= 0 then
    raise exception 'coin_price_must_be_positive';
  end if;
  if coalesce(p_iap_enabled, false) and coalesce(p_price_try, 0) <= 0 then
    raise exception 'try_price_must_be_positive';
  end if;
  if coalesce(p_iap_enabled, false)
     and nullif(trim(coalesce(p_iap_product_id_android, '')), '') is null
     and nullif(trim(coalesce(p_iap_product_id_ios, '')), '') is null then
    raise exception 'iap_sku_required';
  end if;

  if p_id is not null then
    select * into v_old from public.store_items where id = p_id;
    if not found then raise exception 'item_not_found'; end if;

    update public.store_items set
      name = trim(p_name),
      description = coalesce(p_description, ''),
      category = p_category,
      rarity = p_rarity,
      image_url = nullif(trim(coalesce(p_image_url, '')), ''),
      visual_key = coalesce(nullif(trim(coalesce(p_visual_key, '')), ''), 'default'),
      preview_config = coalesce(p_preview_config, '{}'::jsonb),
      coin_enabled = coalesce(p_coin_enabled, false),
      coin_price = coalesce(p_coin_price, 0),
      iap_enabled = coalesce(p_iap_enabled, false),
      price_try = round(coalesce(p_price_try, 0)::numeric, 2),
      iap_product_id_android = nullif(trim(coalesce(p_iap_product_id_android, '')), ''),
      iap_product_id_ios = nullif(trim(coalesce(p_iap_product_id_ios, '')), ''),
      is_active = coalesce(p_is_active, true),
      is_featured = coalesce(p_is_featured, false),
      sort_order = coalesce(p_sort_order, 100),
      updated_by = v_uid,
      updated_at = now()
    where id = p_id
    returning id into v_id;

    if v_old.coin_enabled is distinct from coalesce(p_coin_enabled, false)
       or v_old.coin_price is distinct from coalesce(p_coin_price, 0)
       or v_old.iap_enabled is distinct from coalesce(p_iap_enabled, false)
       or v_old.price_try is distinct from round(coalesce(p_price_try, 0)::numeric, 2) then
      insert into public.store_price_history(
        item_id, actor_id,
        old_coin_enabled, new_coin_enabled,
        old_coin_price, new_coin_price,
        old_iap_enabled, new_iap_enabled,
        old_price_try, new_price_try,
        reason
      ) values (
        v_id, v_uid,
        v_old.coin_enabled, coalesce(p_coin_enabled, false),
        v_old.coin_price, coalesce(p_coin_price, 0),
        v_old.iap_enabled, coalesce(p_iap_enabled, false),
        v_old.price_try, round(coalesce(p_price_try, 0)::numeric, 2),
        'Ürün düzenleme'
      );
    end if;
    perform public.audit_log('store_edit_item', v_id, 'name=' || trim(p_name) || ' coin=' || coalesce(p_coin_price,0) || ' try=' || round(coalesce(p_price_try,0)::numeric,2));
  else
    v_slug := regexp_replace(lower(trim(p_name)), '[^a-z0-9]+', '_', 'g') || '_' || substr(replace(gen_random_uuid()::text,'-',''),1,6);
    insert into public.store_items(
      slug, name, description, category, rarity, image_url, visual_key, preview_config,
      coin_enabled, coin_price, iap_enabled, price_try,
      iap_product_id_android, iap_product_id_ios,
      is_active, is_featured, sort_order, created_by, updated_by
    ) values (
      v_slug, trim(p_name), coalesce(p_description, ''), p_category, p_rarity,
      nullif(trim(coalesce(p_image_url, '')), ''),
      coalesce(nullif(trim(coalesce(p_visual_key, '')), ''), 'default'),
      coalesce(p_preview_config, '{}'::jsonb),
      coalesce(p_coin_enabled, false), coalesce(p_coin_price, 0),
      coalesce(p_iap_enabled, false), round(coalesce(p_price_try, 0)::numeric, 2),
      nullif(trim(coalesce(p_iap_product_id_android, '')), ''),
      nullif(trim(coalesce(p_iap_product_id_ios, '')), ''),
      coalesce(p_is_active, true), coalesce(p_is_featured, false),
      coalesce(p_sort_order, 100), v_uid, v_uid
    ) returning id into v_id;

    perform public.audit_log('store_create_item', v_id, 'name=' || trim(p_name) || ' coin=' || coalesce(p_coin_price,0) || ' try=' || round(coalesce(p_price_try,0)::numeric,2));
  end if;

  return jsonb_build_object('ok', true, 'id', v_id);
end $$;
revoke execute on function public.admin_store_upsert_item(uuid,text,text,text,text,text,text,jsonb,boolean,bigint,boolean,numeric,text,text,boolean,boolean,int) from public, anon;
grant execute on function public.admin_store_upsert_item(uuid,text,text,text,text,text,text,jsonb,boolean,bigint,boolean,numeric,text,text,boolean,boolean,int) to authenticated;

create or replace function public.admin_store_update_pricing(
  p_item_id uuid,
  p_coin_enabled boolean,
  p_coin_price bigint,
  p_iap_enabled boolean,
  p_price_try numeric,
  p_reason text default null
)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_old public.store_items%rowtype;
  v_try numeric(10,2);
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if p_item_id is null then raise exception 'invalid_item'; end if;
  if coalesce(p_coin_price, 0) < 0 or coalesce(p_price_try, 0) < 0 then raise exception 'invalid_price'; end if;
  select * into v_old from public.store_items where id = p_item_id for update;
  if not found or v_old.archived then raise exception 'item_not_found'; end if;
  v_try := round(coalesce(p_price_try, 0)::numeric, 2);

  if not coalesce(p_coin_enabled, false) and not coalesce(p_iap_enabled, false) then
    raise exception 'at_least_one_payment_method';
  end if;
  if coalesce(p_coin_enabled, false) and coalesce(p_coin_price, 0) <= 0 then
    raise exception 'coin_price_must_be_positive';
  end if;
  if coalesce(p_iap_enabled, false) and v_try <= 0 then
    raise exception 'try_price_must_be_positive';
  end if;
  if coalesce(p_iap_enabled, false)
     and nullif(trim(coalesce(v_old.iap_product_id_android, '')), '') is null
     and nullif(trim(coalesce(v_old.iap_product_id_ios, '')), '') is null then
    raise exception 'iap_sku_required';
  end if;

  update public.store_items set
    coin_enabled = coalesce(p_coin_enabled, false),
    coin_price = coalesce(p_coin_price, 0),
    iap_enabled = coalesce(p_iap_enabled, false),
    price_try = v_try,
    updated_by = v_uid,
    updated_at = now()
  where id = p_item_id;

  insert into public.store_price_history(
    item_id, actor_id,
    old_coin_enabled, new_coin_enabled,
    old_coin_price, new_coin_price,
    old_iap_enabled, new_iap_enabled,
    old_price_try, new_price_try,
    reason
  ) values (
    p_item_id, v_uid,
    v_old.coin_enabled, coalesce(p_coin_enabled, false),
    v_old.coin_price, coalesce(p_coin_price, 0),
    v_old.iap_enabled, coalesce(p_iap_enabled, false),
    v_old.price_try, v_try,
    nullif(trim(coalesce(p_reason, '')), '')
  );

  perform public.audit_log(
    'store_price_change',
    p_item_id,
    'coin:' || v_old.coin_price || '->' || coalesce(p_coin_price,0) ||
    ' try:' || v_old.price_try || '->' || v_try ||
    coalesce(' · ' || nullif(trim(coalesce(p_reason,'')),''), '')
  );

  return jsonb_build_object('ok', true, 'id', p_item_id, 'coin_price', coalesce(p_coin_price,0), 'price_try', v_try);
end $$;
revoke execute on function public.admin_store_update_pricing(uuid,boolean,bigint,boolean,numeric,text) from public, anon;
grant execute on function public.admin_store_update_pricing(uuid,boolean,bigint,boolean,numeric,text) to authenticated;

create or replace function public.admin_store_toggle_flags(
  p_item_id uuid,
  p_is_active boolean default null,
  p_is_featured boolean default null
)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_item public.store_items%rowtype;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if p_item_id is null then raise exception 'invalid_item'; end if;
  select * into v_item from public.store_items where id = p_item_id for update;
  if not found or v_item.archived then raise exception 'item_not_found'; end if;
  update public.store_items set
    is_active = coalesce(p_is_active, v_item.is_active),
    is_featured = coalesce(p_is_featured, v_item.is_featured),
    updated_by = auth.uid(),
    updated_at = now()
  where id = p_item_id;
  perform public.audit_log('store_toggle', p_item_id, 'active=' || coalesce(p_is_active,v_item.is_active) || ' featured=' || coalesce(p_is_featured,v_item.is_featured));
  return jsonb_build_object('ok', true);
end $$;
revoke execute on function public.admin_store_toggle_flags(uuid,boolean,boolean) from public, anon;
grant execute on function public.admin_store_toggle_flags(uuid,boolean,boolean) to authenticated;

create or replace function public.admin_store_delete_item(p_item_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_item public.store_items%rowtype; v_has_owners boolean;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if p_item_id is null then raise exception 'invalid_item'; end if;
  select * into v_item from public.store_items where id = p_item_id for update;
  if not found then raise exception 'item_not_found'; end if;

  select exists(select 1 from public.user_inventory where item_id = p_item_id)
      or exists(select 1 from public.store_purchases where item_id = p_item_id)
    into v_has_owners;

  if v_has_owners then
    -- Eski satın almalar ve envanter sahipliği KALICI OLARAK korunur; mağazadan kaldırılır
    update public.store_items
      set archived = true, is_active = false, is_featured = false, updated_by = auth.uid(), updated_at = now()
      where id = p_item_id;
    perform public.audit_log('store_archive_item', p_item_id, 'name=' || v_item.name || ' (sahipler korundu)');
    return jsonb_build_object('ok', true, 'archived', true);
  else
    delete from public.store_items where id = p_item_id;
    perform public.audit_log('store_delete_item', p_item_id, 'name=' || v_item.name);
    return jsonb_build_object('ok', true, 'archived', false);
  end if;
end $$;
revoke execute on function public.admin_store_delete_item(uuid) from public, anon;
grant execute on function public.admin_store_delete_item(uuid) to authenticated;

create or replace function public.admin_store_stats()
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_hist jsonb;
  v_purch jsonb;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;
  select coalesce(jsonb_agg(row_to_json(t) order by t.created_at desc), '[]'::jsonb) into v_hist
    from (
      select h.*, s.name as item_name
      from public.store_price_history h
      left join public.store_items s on s.id = h.item_id
      order by h.created_at desc
      limit 40
    ) t;
  select coalesce(jsonb_agg(row_to_json(t) order by t.created_at desc), '[]'::jsonb) into v_purch
    from (
      select
        p.id,
        p.user_id,
        pr.username,
        pr.display_name,
        p.item_id,
        coalesce(s.name, p.intent_snapshot->>'name', 'Kozmetik Ürün') as item_name,
        p.payment_method,
        p.status,
        p.coin_paid,
        p.try_paid,
        p.verified_at,
        p.created_at
      from public.store_purchases p
      left join public.store_items s on s.id = p.item_id
      left join public.profiles pr on pr.id = p.user_id
      order by p.created_at desc
      limit 40
    ) t;
  return jsonb_build_object(
    'total_items', (select count(*) from public.store_items where archived = false),
    'active_items', (select count(*) from public.store_items where archived = false and is_active = true),
    'featured_items', (select count(*) from public.store_items where archived = false and is_featured = true),
    'archived_items', (select count(*) from public.store_items where archived = true),
    'total_purchases', (select count(*) from public.store_purchases where status = 'completed'),
    'total_coin_spent', coalesce((select sum(coin_paid) from public.store_purchases where status = 'completed' and payment_method = 'coin'), 0),
    'total_try_revenue', coalesce((select sum(try_paid) from public.store_purchases where status = 'completed' and payment_method in ('google_play','apple_iap')), 0),
    'price_history', v_hist,
    'recent_purchases', v_purch
  );
end $$;
revoke execute on function public.admin_store_stats() from public, anon;
grant execute on function public.admin_store_stats() to authenticated;

-- ---------- 12) Başlangıç Katalog Ürünleri (Idempotent — Admin Fiyatlarını Ezmez) ----------
insert into public.store_items(
  slug, name, description, category, rarity, visual_key,
  coin_enabled, coin_price, iap_enabled, price_try,
  iap_product_id_android, iap_product_id_ios, is_active, is_featured, sort_order
) values
  -- Profil Çerçeveleri
  ('frame_obsidian_steel', 'Obsidyen Çerçeve', 'Sade ve keskin metalik koyu hatlı profil çerçevesi.', 'frame', 'normal', 'frame_steel', true, 120, false, 0, null, null, true, false, 10),
  ('frame_cobalt_pulse', 'Kobalt Halesi', 'Mavi ışık kırılmalı nadir profil çerçevesi.', 'frame', 'rare', 'frame_cobalt', true, 260, true, 19.99, 'com.yksarena.frame_cobalt', 'com.yksarena.frame_cobalt', true, false, 20),
  ('frame_royal_amethyst', 'Kraliyet Ametist Çerçevesi', 'Çift katmanlı mor kristal ışıltılı epik çerçeve.', 'frame', 'epic', 'frame_amethyst', true, 520, true, 29.99, 'com.yksarena.frame_amethyst', 'com.yksarena.frame_amethyst', true, true, 30),
  ('frame_solar_laurel', 'Efsanevi Defne Tacı', 'Şampiyonlara özel altın defne halkalı efsanevi çerçeve.', 'frame', 'legendary', 'frame_laurel_gold', false, 0, true, 49.99, 'com.yksarena.frame_laurel_gold', 'com.yksarena.frame_laurel_gold', true, true, 40),

  -- Profil Temaları ve Arka Planları
  ('theme_slate_grid', 'Gece Izgarası Teması', 'Odaklı, düşük parlamalı koyu geometrik profil arka planı.', 'theme', 'normal', 'theme_slate_grid', true, 150, false, 0, null, null, true, false, 50),
  ('theme_aurora_fjord', 'Kuzey Işıkları Teması', 'Profil başlığında buz mavisi ve zümrüt geçişli arka plan.', 'theme', 'rare', 'theme_aurora', true, 320, true, 24.99, 'com.yksarena.theme_aurora', 'com.yksarena.theme_aurora', true, false, 60),
  ('theme_nebula_crown', 'Galaksi Nebulası Teması', 'Derin kozmik mor bulutlu yüksek kontrastlı profil teması.', 'theme', 'epic', 'theme_nebula', true, 640, true, 34.99, 'com.yksarena.theme_nebula', 'com.yksarena.theme_nebula', true, true, 70),
  ('theme_imperial_eclipse', 'Efsanevi Güneş Tutulması', 'Altın korona ışıltılı premium karanlık profil arka planı.', 'theme', 'legendary', 'theme_eclipse', false, 0, true, 59.99, 'com.yksarena.theme_eclipse', 'com.yksarena.theme_eclipse', true, true, 80),

  -- Özel Rozetler
  ('badge_night_owl', 'Gece Çalışanı Rozeti', 'Geç saatlere kadar çalışan öğrencilerin klasik amblemi.', 'badge', 'normal', 'badge_owl', true, 100, false, 0, null, null, true, false, 90),
  ('badge_compass_pro', 'Buzul Pusulası Rozeti', 'Hedefinden şaşmayanlar için kristal pusula rozeti.', 'badge', 'rare', 'badge_compass', true, 220, true, 14.99, 'com.yksarena.badge_compass', 'com.yksarena.badge_compass', true, false, 100),
  ('badge_arena_crest', 'Arena Nişanı', 'Epik kalkan formunda özel statü rozeti.', 'badge', 'epic', 'badge_crest', true, 450, true, 29.99, 'com.yksarena.badge_crest', 'com.yksarena.badge_crest', true, false, 110),
  ('badge_sovereign_star', 'Efsanevi Zirve Yıldızı', 'Parlayan altın yıldız amblemi — yalnızca seçkin koleksiyonerlere.', 'badge', 'legendary', 'badge_star_gold', false, 0, true, 39.99, 'com.yksarena.badge_star_gold', 'com.yksarena.badge_star_gold', true, true, 120),

  -- İsim Efektleri
  ('name_ice_tint', 'Buzul İsim Rengi', 'Kullanıcı adını net buz mavisi tonunda vurgular.', 'name_effect', 'rare', 'name_ice', true, 240, true, 19.99, 'com.yksarena.name_ice', 'com.yksarena.name_ice', true, false, 130),
  ('name_violet_shimmer', 'Mor Pırıltı İsim Efekti', 'Profil, sınıf ve sohbette akıcı mor gradyan isim efekti.', 'name_effect', 'epic', 'name_violet_shimmer', true, 480, true, 29.99, 'com.yksarena.name_violet', 'com.yksarena.name_violet', true, true, 140),
  ('name_solar_gold', 'Efsanevi Altın Yazı', 'Altın ışıltılı şampiyon isim stili.', 'name_effect', 'legendary', 'name_gold_shine', false, 0, true, 44.99, 'com.yksarena.name_gold_shine', 'com.yksarena.name_gold_shine', true, false, 150),

  -- Animasyonlu Görsel Efektler
  ('anim_starlight_mist', 'Yıldız Tozu Hareleri', 'Profil kartının üzerinde nazikçe süzülen ince yıldız ışıltıları.', 'anim_effect', 'epic', 'anim_stardust', true, 550, true, 34.99, 'com.yksarena.anim_stardust', 'com.yksarena.anim_stardust', true, false, 160),
  ('anim_aurora_wave', 'Efsanevi Kutup Dalgası', 'Profil çerçevesi ve başlığında akıcı ipek ışık dalgası.', 'anim_effect', 'legendary', 'anim_aurora_wave', false, 0, true, 54.99, 'com.yksarena.anim_aurora_wave', 'com.yksarena.anim_aurora_wave', true, true, 170),

  -- Özel Koleksiyon Ürünleri
  ('collectible_vintage_quill', 'Bilgelik Diviti', 'Profil vitrininde sergilenen klasik koleksiyon parçası.', 'collectible', 'rare', 'col_quill', true, 280, false, 0, null, null, true, false, 180),
  ('collectible_olympiad_chalice', 'Olimpiyat Kadehi', 'YKS Arena sezonuna özel numaralı altın koleksiyon objesi.', 'collectible', 'legendary', 'col_chalice', true, 1200, true, 69.99, 'com.yksarena.col_chalice', 'com.yksarena.col_chalice', true, true, 190)
on conflict (slug) do nothing;

select 'store_system_tamam' as sonuc;
