-- Defterim: kullanicinin bos sayfali defteri (yazi + kucuk fotograf, sayfa sayfa)
-- Supabase SQL Editor'de tek seferlik calistirilir.
create table if not exists public.notebook_pages(
  user_id uuid not null references public.profiles(id) on delete cascade,
  client_id text not null,
  data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (user_id, client_id)
);
alter table public.notebook_pages enable row level security;
drop policy if exists notebook_pages_all_own on public.notebook_pages;
create policy notebook_pages_all_own on public.notebook_pages for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
grant select, insert, update, delete on public.notebook_pages to authenticated;
