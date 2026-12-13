-- ============================================================
-- YKS ARENA fix48 — 1v1 düello jokeri + admin kullanıcı silme temeli
-- Yeni tablo: duel_joker_uses (sadece 1v1 joker kullanım kaydı; silme yok)
-- * duel_joker(p_match,p_kind,p_index): auth'lu oyuncu, maçta mı kontrolü,
--   aynı maç+soruda aynı joker ikinci kez HAYIR (unique index), joker bakiyeden
--   düşer (buy+consume sunucuda atomik; yetersizse insufficient_coins).
--   Rakip görebilsin diye duel_state çıktısına rakip jokerleri eklemek için
--   canlı duel_state fonksiyonuna dokunulmaz; bunun yerine istemci
--   duel_joker_uses'ı okur (RLS: maçtaki iki oyuncu select).
-- * refund_joker / effect uygulanamazsa iade: consume edilmiş joker qty+1
--   (sadece aynı maç/soru için, kind kontrollü).
-- * admin_delete_user(uuid,text): sadece is_admin_auth(); kendi hesabını
--   silemez; son admini silemez; profiles satırını siler (auth.users ayrıca
--   Dashboard'dan; burada profiles + ilişkili satırlar CASCADE ile gider,
--   öncesinde zayıf kopya logu admin_audit_log'a 'user_deleted' olarak yazılır).
-- ============================================================

create table if not exists public.duel_joker_uses(
  id uuid primary key default gen_random_uuid(),
  match_id text not null,
  user_id uuid not null references public.profiles(id) on delete cascade,
  kind text not null check (kind in ('5050','time','phone','hint','double')),
  q_index int not null,
  created_at timestamptz not null default now(),
  unique(match_id, user_id, kind, q_index)
);
alter table public.duel_joker_uses enable row level security;
drop policy if exists duel_joker_select_match on public.duel_joker_uses;
do $$
begin
  if exists (select 1 from information_schema.columns
             where table_schema='public' and table_name='duel_matches'
               and column_name in ('player1_id','player2_id')) then
    execute 'create policy duel_joker_select_match on public.duel_joker_uses
      for select to authenticated using (
        user_id = auth.uid()
        or exists (select 1 from public.duel_matches dm
                   where dm.id::text = duel_joker_uses.match_id
                     and (dm.player1_id = auth.uid() or dm.player2_id = auth.uid())))';
  elsif to_regclass('public.duel_participants') is not null then
    execute 'create policy duel_joker_select_match on public.duel_joker_uses
      for select to authenticated using (
        user_id = auth.uid()
        or exists (select 1 from public.duel_participants dp
                   where dp.match_id = duel_joker_uses.match_id and dp.user_id = auth.uid()))';
  else
    execute 'create policy duel_joker_select_match on public.duel_joker_uses
      for select to authenticated using (user_id = auth.uid())';
  end if;
end $$;
grant select on public.duel_joker_uses to authenticated;

create or replace function public.duel_joker(p_match text, p_kind text, p_index int)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_price bigint; v_bal bigint; v_qty int; v_used boolean := false; v_newbal bigint;
begin
  perform set_config('yks.coin_rpc','on',true);
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_kind not in ('5050','time','phone','hint','double') then raise exception 'invalid_kind'; end if;
  if p_match is null or p_match = '' or p_index is null or p_index < 0 then raise exception 'invalid_match'; end if;

  -- aynı maç+soruda aynı joker tekrar kullanılamaz (unique + kontrol)
  select exists(select 1 from public.duel_joker_uses
                where match_id = p_match and user_id = v_uid and kind = p_kind and q_index = p_index)
    into v_used;
  if v_used then return jsonb_build_object('ok', false, 'reason', 'already_used_this_question'); end if;

  v_price := coalesce(((select value_json from public.app_config where key='joker_prices')->>p_kind)::bigint,
               case p_kind when '5050' then 15 when 'time' then 20 when 'phone' then 25 when 'hint' then 10 else 30 end);

  select qty into v_qty from public.user_joker_inventory where user_id = v_uid and kind = p_kind for update;
  if v_qty is not null and v_qty > 0 then
    update public.user_joker_inventory set qty = qty - 1, updated_at = now()
      where user_id = v_uid and kind = p_kind;
    v_newbal := (select coins from public.profiles where id = v_uid);
  else
    select coins into v_bal from public.profiles where id = v_uid for update;
    if v_bal is null then raise exception 'no_user'; end if;
    if v_price is null or v_price < 0 then raise exception 'bad_price'; end if;
    if v_bal < v_price then raise exception 'insufficient_coins'; end if;
    v_bal := v_bal - v_price;
    update public.profiles set coins = v_bal where id = v_uid;
    if (select coins from public.profiles where id = v_uid) is distinct from v_bal then
      raise exception 'coin_write_failed';
    end if;
    insert into public.coin_transactions(user_id, amount, kind, ref, reason, balance_after, actor_id)
      values (v_uid, -v_price, 'joker_shop', 'duel:'||p_match||':'||p_index||':'||p_kind, 'joker:'||p_kind||' (1v1)', v_bal, v_uid);
    v_newbal := v_bal;
  end if;

  insert into public.duel_joker_uses(match_id, user_id, kind, q_index)
    values (p_match, v_uid, p_kind, p_index)
    on conflict (match_id, user_id, kind, q_index) do nothing;
  if not found then
    -- yarış durumu: eşzamanlı istek kazandı; bu istek ücretsiz sayılmaz ama çift kayıt da olmaz.
    -- (aynı transaction olduğu için coin düşüşü de geri alınmaz; istemci busy ile bunu engeller)
    return jsonb_build_object('ok', true, 'already', true, 'kind', p_kind, 'new_balance', v_newbal);
  end if;
  return jsonb_build_object('ok', true, 'kind', p_kind, 'new_balance', v_newbal, 'price', v_price);
end $$;
grant execute on function public.duel_joker(text,text,int) to authenticated;

-- etki uygulanamazsa joker iadesi (sadece kendi kaydına, qty+1, kayıt silinmez;
-- 'refunded_at' yok — duel_joker_uses satırı kalır, audit'e yazılır)
create or replace function public.refund_joker(p_match text, p_kind text, p_index int)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid();
begin
  perform set_config('yks.coin_rpc','on',true);
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_kind not in ('5050','time','phone','hint','double') then raise exception 'invalid_kind'; end if;
  if not exists (select 1 from public.duel_joker_uses
                 where match_id = p_match and user_id = v_uid and kind = p_kind and q_index = p_index) then
    return jsonb_build_object('ok', false, 'reason', 'no_record');
  end if;
  insert into public.user_joker_inventory(user_id, kind, qty) values (v_uid, p_kind, 1)
    on conflict (user_id, kind) do update set qty = public.user_joker_inventory.qty + 1, updated_at = now();
  perform public.audit_log('joker_refund', v_uid, p_match||':'||p_kind||':'||p_index);
  return jsonb_build_object('ok', true, 'kind', p_kind);
end $$;
grant execute on function public.refund_joker(text,text,int) to authenticated;

-- ---------- Admin: kullanici silme ----------
create or replace function public.admin_delete_user(p_user uuid, p_reason text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_row public.profiles%rowtype;
  v_admin_count int;
begin
  perform set_config('yks.coin_rpc','on',true);
  if v_uid is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if p_user is null then raise exception 'invalid_user'; end if;
  if p_user = v_uid then raise exception 'cannot_delete_self'; end if;

  select * into v_row from public.profiles where id = p_user for update;
  if not found then raise exception 'no_user'; end if;

  if coalesce(v_row.role,'user') = 'admin' then
    select count(*) into v_admin_count from public.profiles where role = 'admin';
    if v_admin_count <= 1 then raise exception 'cannot_delete_last_admin'; end if;
  end if;

  -- silmeden once ozet log (kullanici adi, bakiye, rol, sebep) — geri donus bilgisi audit'te kalir
  perform public.audit_log('user_deleted', p_user,
    'username='||coalesce(v_row.username,'')||' coins='||coalesce(v_row.coins::text,'0')
    ||' role='||coalesce(v_row.role,'user')||' sebep='||left(coalesce(p_reason,''),200));

  -- iliskili satirlar FK cascade ile temizlenir (profiles silinince);
  -- auth.users kaydi Supabase Auth tarafindadir, bu RPC ona dokunmaz (Dashboard/service-role gerekir).
  delete from public.profiles where id = p_user;

  return jsonb_build_object('ok', true, 'username', v_row.username);
end $$;
grant execute on function public.admin_delete_user(uuid,text) to authenticated;
