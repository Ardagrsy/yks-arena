-- ============================================================
-- YKS ARENA fix51 — Kapsamlı düzeltme (geriye uyumlu, additive)
-- 1) study_tasks, coach_messages, coach_settings tabloları (yoksa oluşturur; RLS açık, sahibi kendi verisini görür)
-- 2) study_rooms / study_room_members / study_sessions için authenticated grant + güvenli RLS politikaları (varsa dokunmaz, yoksa ekler)
-- 3) create_virtual_room / join_virtual_room grant doğrulama (authenticated)
-- 4) Joker: consume_joker idempotent-güvenli (FOR UPDATE zaten var) — grant doğrulama
-- Hiçbir veri silinmez. RLS hiçbir tabloda kapatılmaz.
-- ============================================================

-- ---------- 1) Takvim + Koç tabloları ----------
create table if not exists public.study_tasks(
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table if not exists public.coach_messages(
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create table if not exists public.coach_settings(
  user_id uuid primary key references public.profiles(id) on delete cascade,
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);
alter table public.study_tasks enable row level security;
alter table public.coach_messages enable row level security;
alter table public.coach_settings enable row level security;

do $$
begin
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='study_tasks' and policyname='study_tasks_own') then
    create policy study_tasks_own on public.study_tasks for all to authenticated
      using (auth.uid() = user_id) with check (auth.uid() = user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='coach_messages' and policyname='coach_messages_own') then
    create policy coach_messages_own on public.coach_messages for all to authenticated
      using (auth.uid() = user_id) with check (auth.uid() = user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='coach_settings' and policyname='coach_settings_own') then
    create policy coach_settings_own on public.coach_settings for all to authenticated
      using (auth.uid() = user_id) with check (auth.uid() = user_id);
  end if;
end $$;
grant select, insert, update, delete on public.study_tasks, public.coach_messages, public.coach_settings to authenticated;

-- ---------- 2) Çalışma odaları / oturumları yetkileri ----------
do $$
begin
  if to_regclass('public.study_rooms') is not null then
    execute 'grant select, insert, update, delete on public.study_rooms to authenticated';
    execute 'alter table public.study_rooms enable row level security';
    if not exists (select 1 from pg_policies where schemaname='public' and tablename='study_rooms' and policyname='rooms_select_auth') then
      execute 'create policy rooms_select_auth on public.study_rooms for select to authenticated using (true)';
    end if;
    if not exists (select 1 from pg_policies where schemaname='public' and tablename='study_rooms' and policyname='rooms_insert_owner') then
      execute 'create policy rooms_insert_owner on public.study_rooms for insert to authenticated with check (auth.uid() = owner_id)';
    end if;
    if not exists (select 1 from pg_policies where schemaname='public' and tablename='study_rooms' and policyname='rooms_update_owner') then
      execute 'create policy rooms_update_owner on public.study_rooms for update to authenticated using (auth.uid() = owner_id) with check (auth.uid() = owner_id)';
    end if;
    if not exists (select 1 from pg_policies where schemaname='public' and tablename='study_rooms' and policyname='rooms_delete_owner') then
      execute 'create policy rooms_delete_owner on public.study_rooms for delete to authenticated using (auth.uid() = owner_id)';
    end if;
  end if;

  if to_regclass('public.study_room_members') is not null then
    execute 'grant select, insert, update, delete on public.study_room_members to authenticated';
    execute 'alter table public.study_room_members enable row level security';
    if not exists (select 1 from pg_policies where schemaname='public' and tablename='study_room_members' and policyname='room_members_select_auth') then
      execute 'create policy room_members_select_auth on public.study_room_members for select to authenticated using (true)';
    end if;
    if not exists (select 1 from pg_policies where schemaname='public' and tablename='study_room_members' and policyname='room_members_insert_self') then
      execute 'create policy room_members_insert_self on public.study_room_members for insert to authenticated with check (auth.uid() = user_id)';
    end if;
    if not exists (select 1 from pg_policies where schemaname='public' and tablename='study_room_members' and policyname='room_members_update_self') then
      execute 'create policy room_members_update_self on public.study_room_members for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id)';
    end if;
  end if;

  if to_regclass('public.study_sessions') is not null then
    execute 'grant select, insert, update, delete on public.study_sessions to authenticated';
    execute 'alter table public.study_sessions enable row level security';
    if not exists (select 1 from pg_policies where schemaname='public' and tablename='study_sessions' and policyname='sessions_own') then
      execute 'create policy sessions_own on public.study_sessions for all to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id)';
    end if;
  end if;
end $$;

-- ---------- 3) Oda + joker RPC grant doğrulama (fonksiyon yoksa hata vermez) ----------
do $$
begin
  execute 'grant execute on function public.create_virtual_room(text,text,text,text,text,boolean,text) to authenticated';
exception when others then raise notice 'create_virtual_room grant atlandi: %', sqlerrm;
end $$;
do $$
begin
  execute 'grant execute on function public.join_virtual_room(uuid,text) to authenticated';
exception when others then raise notice 'join_virtual_room grant atlandi: %', sqlerrm;
end $$;
do $$
begin
  execute 'grant execute on function public.buy_joker(text,text) to authenticated';
  execute 'grant execute on function public.consume_joker(text) to authenticated';
  execute 'grant execute on function public.my_joker_inventory() to authenticated';
exception when others then raise notice 'joker grant atlandi: %', sqlerrm;
end $$;

select 'fix51 tamam' as sonuc;
