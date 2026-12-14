-- ============================================================
-- YKS ARENA fix52 — 'answer' (Doğru Cevap) jokeri + qb_sources kataloğu
-- Geriye uyumlu: kind CHECK listesine 'answer' eklenir (mevcut satırlar kalır),
-- buy/consume/duel_joker/g_joker kind listesi 'answer' kabul eder, fiyat 30.
-- qb_sources: kullanıcı kaynak kataloğu (RLS: sahibi kendi kayıtlarını görür).
-- ============================================================

alter table public.user_joker_inventory drop constraint if exists user_joker_inventory_kind_check;
alter table public.user_joker_inventory add constraint user_joker_inventory_kind_check
  check (kind in ('5050','time','skip','hint','double','phone','answer'));

insert into public.app_config(key,value_json) values('joker_prices',
  '{"answer":30}'::jsonb)
on conflict(key) do update set value_json = public.app_config.value_json || '{"answer":30}'::jsonb;

-- ---------- Kaynak kataloğu ----------
create table if not exists public.qb_sources(
  id text primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
alter table public.qb_sources enable row level security;
do $$
begin
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='qb_sources' and policyname='qb_sources_own') then
    create policy qb_sources_own on public.qb_sources for all to authenticated
      using (auth.uid() = user_id) with check (auth.uid() = user_id);
  end if;
end $$;
grant select, insert, update, delete on public.qb_sources to authenticated;
create index if not exists qb_sources_user_idx on public.qb_sources(user_id);

-- ---------- buy_joker / consume_joker: 'answer' kind kabul et (gövde fix36 ile aynı + answer) ----------
create or replace function public.buy_joker(p_kind text, p_ref text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_price bigint; v_bal bigint; v_already boolean := false; v_check bigint;
begin
  perform set_config('yks.coin_rpc','on',true);
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_kind not in ('5050','time','phone','hint','double','answer') then raise exception 'invalid_kind'; end if;
  v_price := coalesce(((select value_json from public.app_config where key='joker_prices')->>p_kind)::bigint,
               case p_kind when '5050' then 15 when 'time' then 20 when 'phone' then 25 when 'hint' then 10 when 'answer' then 30 else 30 end);
  if v_price is null or v_price < 0 then raise exception 'bad_price'; end if;
  if p_ref is not null and p_ref <> '' then
    select exists(select 1 from public.coin_transactions where user_id=v_uid and kind='joker_shop' and ref=p_ref) into v_already;
    if v_already then return jsonb_build_object('already', true); end if;
  end if;
  select coins into v_bal from public.profiles where id=v_uid for update;
  if v_bal is null then raise exception 'no_user'; end if;
  if v_bal < v_price then raise exception 'insufficient_coins'; end if;
  v_bal := v_bal - v_price;
  update public.profiles set coins = v_bal where id = v_uid;
  select coins into v_check from public.profiles where id=v_uid;
  if v_check is distinct from v_bal then raise exception 'coin_write_failed'; end if;
  insert into public.coin_transactions(user_id,amount,kind,ref,reason,balance_after)
    values(v_uid,-v_price,'joker_shop',p_ref,'joker:'||p_kind,v_bal)
  on conflict (user_id,kind,ref) where ref is not null do nothing;
  insert into public.user_joker_inventory(user_id,kind,qty) values(v_uid,p_kind,1)
    on conflict(user_id,kind) do update set qty = public.user_joker_inventory.qty + 1, updated_at = now();
  perform public.audit_log('buy_joker', v_uid, p_kind||' price='||v_price);
  return jsonb_build_object('new_balance', v_bal, 'price', v_price, 'kind', p_kind);
end $$;
grant execute on function public.buy_joker(text,text) to authenticated;

create or replace function public.consume_joker(p_kind text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_qty int;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_kind not in ('5050','time','phone','hint','double','answer') then raise exception 'invalid_kind'; end if;
  select qty into v_qty from public.user_joker_inventory where user_id=v_uid and kind=p_kind for update;
  if v_qty is null or v_qty <= 0 then return jsonb_build_object('ok', false, 'reason', 'no_joker'); end if;
  update public.user_joker_inventory set qty = qty - 1, updated_at = now() where user_id=v_uid and kind=p_kind;
  return jsonb_build_object('ok', true, 'remaining', v_qty - 1, 'kind', p_kind);
end $$;
grant execute on function public.consume_joker(text) to authenticated;

-- duel_joker_uses kind check'e answer ekle (tablo varsa)
do $$
begin
  if to_regclass('public.duel_joker_uses') is not null then
    execute 'alter table public.duel_joker_uses drop constraint if exists duel_joker_uses_kind_check';
    execute 'alter table public.duel_joker_uses add constraint duel_joker_uses_kind_check check (kind in (''5050'',''time'',''phone'',''hint'',''double'',''answer''))';
  end if;
exception when others then raise notice 'duel_joker_uses kind check atlandi: %', sqlerrm;
end $$;

select 'fix52 tamam' as sonuc;
