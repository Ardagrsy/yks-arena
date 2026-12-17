-- YKS ARENA 5.2: ogretmen devri (ownership transfer) + joker dukkani altyapisi
-- Veri silmez. Mevcut tablolar/fonksiyonlar korunur.

-- ===== 1) Ogretmen devri: sahibi degistir, eski sahip uye olur, yeni sahip seat 0 (ogretmen masasi) alir =====
create or replace function public.transfer_room_owner(p_room uuid, p_new_owner uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_owner uuid; v_role_old text := 'member';
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_room_owner(p_room) then raise exception 'only_owner'; end if;
  if p_new_owner is null or p_new_owner = auth.uid() then raise exception 'invalid_user'; end if;
  if not public.is_room_member(p_room) then raise exception 'not_member'; end if;
  select owner_id into v_owner from public.study_rooms where id = p_room;
  if v_owner is null then raise exception 'room_not_found'; end if;
  -- Yeni sahibin koltugu bossa ogretmen koltuguna (0) oturt; doluysa dokunma (unique index korur)
  update public.study_room_members set seat_number = 0
   where room_id = p_room and user_id = p_new_owner and seat_number is null;
  -- Eski sahibin ogretmen koltugunu birak (yeni sahibi atadiysak 0 dolu olabilir; eski sahibe member rolde birak)
  update public.study_room_members set role = 'member', seat_number = null
   where room_id = p_room and user_id = auth.uid() and seat_number = 0;
  -- Rolleri guncelle
  update public.study_room_members set role = 'owner'
   where room_id = p_room and user_id = p_new_owner;
  update public.study_rooms set owner_id = p_new_owner, updated_at = now() where id = p_room;
  perform public.audit_log('room_transfer_owner', p_room, 'new_owner=' || p_new_owner);
end $$;
grant execute on function public.transfer_room_owner(uuid, uuid) to authenticated;

-- ===== 2) Joker dukkani: bakiyeden atomik dusum + envanter kaydi (joker altyapisi) =====
-- NOT: g_joker (grup maci) zaten sunucuda coin dusuyor. Bu RPC, 1v1/bot maclarinda
--     ve genel satin almada kullanilan bagimsiz dukkan alimidir; cift alima karsi idempotenttir.
create table if not exists public.user_joker_inventory(
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  kind text not null check (kind in ('5050','time','skip','hint','double')),
  qty int not null default 0, created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(user_id, kind));
alter table public.user_joker_inventory enable row level security;
drop policy if exists jinv_own on public.user_joker_inventory;
create policy jinv_own on public.user_joker_inventory for select to authenticated using (user_id = auth.uid() or public.is_staff_auth());

create or replace function public.buy_joker(p_kind text, p_ref text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_price bigint; v_bal bigint; v_already boolean := false;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_kind not in ('5050','time','skip','hint','double') then raise exception 'invalid_kind'; end if;
  -- Fiyat app_config'ten (joker_prices); yoksa varsayilan
  v_price := coalesce(((select value_json from public.app_config where key='joker_prices')->>p_kind)::bigint,
               case p_kind when '5050' then 10 when 'time' then 15 when 'skip' then 20 when 'hint' then 12 else 25 end);
  if p_ref is not null and p_ref <> '' then
    select exists(select 1 from public.coin_transactions where user_id=v_uid and kind='joker_shop' and ref=p_ref) into v_already;
    if v_already then return jsonb_build_object('already', true); end if;
  end if;
  select coins into v_bal from public.profiles where id=v_uid for update;
  if v_bal is null then raise exception 'no_user'; end if;
  if v_bal < v_price then raise exception 'insufficient_coins'; end if;
  v_bal := v_bal - v_price;
  update public.profiles set coins = v_bal where id = v_uid;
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
  select qty into v_qty from public.user_joker_inventory where user_id=v_uid and kind=p_kind for update;
  if v_qty is null or v_qty <= 0 then return jsonb_build_object('ok', false, 'reason', 'no_joker'); end if;
  update public.user_joker_inventory set qty = qty - 1, updated_at = now() where user_id=v_uid and kind=p_kind;
  return jsonb_build_object('ok', true, 'remaining', v_qty - 1, 'kind', p_kind);
end $$;
grant execute on function public.consume_joker(text) to authenticated;

create or replace function public.my_joker_inventory()
returns table(kind text, qty int) language sql security definer set search_path=public as $$
  select kind, qty from public.user_joker_inventory where user_id = auth.uid() $$;
grant execute on function public.my_joker_inventory() to authenticated;
