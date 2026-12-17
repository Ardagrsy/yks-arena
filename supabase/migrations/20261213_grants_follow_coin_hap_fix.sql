-- YKS ARENA fix: follows/tablolara eksik GRANT duzeltmesi + hap kart hazirligini sagla
-- Veri silmez. RLS politikalarina dokunmaz (policy'ler zaten dogru).

-- 1) follows: RLS politikasi var ama tablo izni eksikti -> "permission denied for table follows"
grant select, insert, delete on public.follows to authenticated;

-- 2) Kendisi haric diger tablolara da guvenli grant (varsa uygula, yoksa hata vermez)
do $$
declare t text;
begin
  foreach t in array array['public.profiles','public.notifications','public.notification_prefs',
    'public.study_rooms','public.study_room_members','public.study_sessions'] loop
    if to_regclass(t) is not null then
      execute format('grant select, insert, update, delete on %s to authenticated', t);
    end if;
  end loop;
exception when others then
  raise notice 'grant step skipped: %', sqlerrm;
end $$;

-- 3) Akilli kartlar tablosu (cloud modda hap kartlar buraya yazilir); yoksa olustur
create table if not exists public.smart_cards(
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now());
alter table public.smart_cards enable row level security;
drop policy if exists smart_cards_all_own on public.smart_cards;
create policy smart_cards_all_own on public.smart_cards for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
grant select, insert, update, delete on public.smart_cards to authenticated;
