-- ============================================================
-- OKUMA PARÇASI (OTOMATİK ÜRETİLDİ) — ÇALIŞTIRILMAZ
-- Kaynak: supabase/migrations/20261216_store_v4_stage2.sql
-- Bu parça tek başına çalıştırılmaz; tam dosya tek transaction'da çalıştırılır.
-- ============================================================

-- ============================================================
-- 2) SUNUCU DOĞRULAMALI ÜCRETSİZ ÖDÜL SİSTEMİ
-- ============================================================
-- Ödül tanımları app_config('store_free_rewards') içinde JSON olarak tutulur:
-- {
--   "reward_key": {
--     "item_id": "<store_items.id uuid>",
--     "active": true,
--     "min_level": 1,
--     "min_xp": 0,
--     "min_streak_days": 0,
--     "min_total_seconds": 0
--   }
-- }
-- Tüm eşikler SUNUCUDA doğrulanır; istemciden gelen hiçbir seviye/coin bilgisine
-- güvenilmez. Coin harcanmaz, sahte satın alma kaydı oluşturulmaz.
-- Varsayılan config boş nesnedir (sahte ödül tanımı eklenmez).

insert into public.app_config(key, value_json)
values ('store_free_rewards', '{}'::jsonb)
on conflict (key) do nothing;

create table if not exists public.store_free_reward_claims (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  reward_key text not null check (length(trim(reward_key)) between 1 and 80),
  item_id uuid not null,
  claimed_at timestamptz not null default now(),
  constraint store_free_reward_claims_uid_key unique (user_id, reward_key)
);
create index if not exists store_free_reward_claims_user_idx on public.store_free_reward_claims(user_id, claimed_at desc);

alter table public.store_free_reward_claims enable row level security;
revoke all on public.store_free_reward_claims from public, anon;
revoke insert, update, delete on public.store_free_reward_claims from authenticated;
grant select on public.store_free_reward_claims to authenticated;
drop policy if exists store_reward_claim_select_own on public.store_free_reward_claims;
create policy store_reward_claim_select_own on public.store_free_reward_claims
  for select to authenticated using (user_id = auth.uid());
drop policy if exists store_reward_claim_select_staff on public.store_free_reward_claims;
create policy store_reward_claim_select_staff on public.store_free_reward_claims
  for select to authenticated using (public.is_staff_auth());

-- Yardımcı: çalışma serisi (Europe/Istanbul gününe göre, günde >=60 sn oturum).
-- İstemciye AÇILMAZ (başka kullanıcının verisi sorgulanabilir olmasın diye).
create or replace function public.store_study_streak_days(p_uid uuid)
returns int language plpgsql security definer set search_path=public as $$
declare
  v_today date := (now() at time zone 'Europe/Istanbul')::date;
  v_last date;
  v_day date;
  v_streak int := 0;
begin
  if p_uid is null then return 0; end if;
  select max(d.day) into v_last
  from (
    select distinct (ss.started_at at time zone 'Europe/Istanbul')::date as day
    from public.study_sessions ss
    where ss.user_id = p_uid and ss.duration_seconds >= 60 and ss.started_at <= now()
  ) d;
  if v_last is null or v_last < v_today - 1 then return 0; end if;
  v_day := v_last;
  loop
    exit when not exists (
      select 1 from public.study_sessions ss
      where ss.user_id = p_uid and ss.duration_seconds >= 60
        and (ss.started_at at time zone 'Europe/Istanbul')::date = v_day
    );
    v_streak := v_streak + 1;
    v_day := v_day - 1;
  end loop;
  return v_streak;
end $$;
revoke all on function public.store_study_streak_days(uuid) from public, anon, authenticated;

drop function if exists public.store_claim_free_reward(text);
create function public.store_claim_free_reward(p_reward_key text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_uid uuid := auth.uid();
  v_cfg_all jsonb; v_cfg jsonb;
  v_item uuid; v_claim_id uuid; v_item_row jsonb;
  v_lvl int; v_xp bigint; v_streak int; v_secs bigint;
  v_min_lvl int; v_min_xp bigint; v_min_streak int; v_min_secs bigint;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_reward_key is null or length(trim(p_reward_key)) = 0 then raise exception 'reward_not_found'; end if;

  select value_json into v_cfg_all from public.app_config where key = 'store_free_rewards';
  v_cfg := v_cfg_all -> p_reward_key;
  if v_cfg is null or jsonb_typeof(v_cfg) <> 'object' then raise exception 'reward_not_found'; end if;
  if coalesce((v_cfg->>'active')::boolean, false) is not true then raise exception 'reward_inactive'; end if;

  begin
    v_item := (v_cfg->>'item_id')::uuid;
  exception when others then
    raise exception 'reward_item_missing';
  end;
  select to_jsonb(si) into v_item_row from public.store_items si where si.id = v_item;
  if v_item is null or v_item_row is null then
    raise exception 'reward_item_missing';
  end if;

  -- Idempotent: daha önce alınmışsa tekrar envanter/kayıt üretmez
  -- (ödül sonradan pasife alınsa bile daha önce alınmış ödül "already" döner)
  select id into v_claim_id from public.store_free_reward_claims where user_id = v_uid and reward_key = p_reward_key;
  if v_claim_id is not null then
    return jsonb_build_object('ok', true, 'already', true, 'reward_key', p_reward_key, 'item_id', v_item);
  end if;

  if coalesce((v_item_row->>'is_active')::boolean, false) is not true then
    raise exception 'reward_item_inactive';
  end if;

  -- Sunucu tarafı doğrulama: seviye, XP, çalışma serisi, toplam çalışma süresi
  select level, xp into v_lvl, v_xp from public.profiles where id = v_uid;
  if not found then raise exception 'auth_required'; end if;
  v_min_lvl := coalesce((v_cfg->>'min_level')::int, 1);
  v_min_xp := coalesce((v_cfg->>'min_xp')::bigint, 0);
  v_min_streak := coalesce((v_cfg->>'min_streak_days')::int, 0);
  v_min_secs := coalesce((v_cfg->>'min_total_seconds')::bigint, 0);
  if coalesce(v_lvl, 1) < v_min_lvl then raise exception 'reward_level_required'; end if;
  if coalesce(v_xp, 0) < v_min_xp then raise exception 'reward_xp_required'; end if;
  if v_min_streak > 0 then
    v_streak := public.store_study_streak_days(v_uid);
    if v_streak < v_min_streak then raise exception 'reward_streak_required'; end if;
  end if;
  if v_min_secs > 0 then
    select coalesce(sum(duration_seconds), 0) into v_secs from public.study_sessions where user_id = v_uid;
    if v_secs < v_min_secs then raise exception 'reward_study_required'; end if;
  end if;

  -- Yarış durumu: unique(user_id,reward_key) + on conflict do nothing
  insert into public.store_free_reward_claims(user_id, reward_key, item_id)
  values (v_uid, p_reward_key, v_item)
  on conflict (user_id, reward_key) do nothing
  returning id into v_claim_id;
  if v_claim_id is null then
    return jsonb_build_object('ok', true, 'already', true, 'reward_key', p_reward_key, 'item_id', v_item);
  end if;

  -- Envantere ekle (zaten sahipse çift kayıt oluşmaz)
  -- Canlı user_inventory.source NOT NULL + CHECK('admin_grant','coin','iap_android','iap_ios')
  insert into public.user_inventory(user_id, item_id, source, item_snapshot)
  values (v_uid, v_item, 'admin_grant', coalesce(v_item_row, '{}'::jsonb))
  on conflict (user_id, item_id) do nothing;

  perform public.audit_log('store_reward_claim', v_uid, 'reward=' || p_reward_key || ' item=' || v_item::text);
  return jsonb_build_object('ok', true, 'already', false, 'reward_key', p_reward_key, 'item_id', v_item);
end $$;
revoke all on function public.store_claim_free_reward(text) from public, anon;
grant execute on function public.store_claim_free_reward(text) to authenticated;

drop function if exists public.store_my_free_rewards();
create function public.store_my_free_rewards()
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_uid uuid := auth.uid();
  v_cfg_all jsonb;
  v_key text; v_cfg jsonb; v_item uuid; v_item_row jsonb;
  v_lvl int; v_xp bigint; v_streak int; v_secs bigint;
  v_claimed boolean; v_eligible boolean; v_block text[];
  v_arr jsonb := '[]'::jsonb;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  select level, xp into v_lvl, v_xp from public.profiles where id = v_uid;
  if not found then raise exception 'auth_required'; end if;
  select value_json into v_cfg_all from public.app_config where key = 'store_free_rewards';
  if v_cfg_all is null or jsonb_typeof(v_cfg_all) <> 'object' then
    return jsonb_build_object('ok', true, 'rewards', '[]'::jsonb);
  end if;
  v_streak := public.store_study_streak_days(v_uid);
  select coalesce(sum(duration_seconds), 0) into v_secs from public.study_sessions where user_id = v_uid;

  for v_key, v_cfg in select e.key, e.value from jsonb_each(v_cfg_all) e loop
    continue when jsonb_typeof(v_cfg) <> 'object';
    v_block := array[]::text[];
    begin
      v_item := (v_cfg->>'item_id')::uuid;
    exception when others then
      v_item := null;
    end;
    select to_jsonb(si) into v_item_row from public.store_items si where si.id = v_item;
    if v_item is null or v_item_row is null then
      v_block := array_append(v_block, 'item_missing');
    elsif coalesce((v_item_row->>'is_active')::boolean, false) is not true then
      -- store_claim_free_reward pasif ürünü reward_item_inactive ile reddeder
      v_block := array_append(v_block, 'item_inactive');
    end if;
    if coalesce((v_cfg->>'active')::boolean, false) is not true then v_block := array_append(v_block, 'inactive'); end if;
    if coalesce(v_lvl, 1) < coalesce((v_cfg->>'min_level')::int, 1) then v_block := array_append(v_block, 'level'); end if;
    if coalesce(v_xp, 0) < coalesce((v_cfg->>'min_xp')::bigint, 0) then v_block := array_append(v_block, 'xp'); end if;
    if v_streak < coalesce((v_cfg->>'min_streak_days')::int, 0) then v_block := array_append(v_block, 'streak'); end if;
    if v_secs < coalesce((v_cfg->>'min_total_seconds')::bigint, 0) then v_block := array_append(v_block, 'study_time'); end if;
    v_claimed := exists(select 1 from public.store_free_reward_claims where user_id = v_uid and reward_key = v_key);
    v_eligible := (cardinality(v_block) = 0);
    v_arr := v_arr || jsonb_build_array(jsonb_build_object(
      'reward_key', v_key,
      'item_id', v_item,
      'item_name', v_item_row->>'name',
      'item_category', v_item_row->>'category',
      'item_rarity', v_item_row->>'rarity',
      'min_level', coalesce((v_cfg->>'min_level')::int, 1),
      'min_xp', coalesce((v_cfg->>'min_xp')::bigint, 0),
      'min_streak_days', coalesce((v_cfg->>'min_streak_days')::int, 0),
      'min_total_seconds', coalesce((v_cfg->>'min_total_seconds')::bigint, 0),
      'active', coalesce((v_cfg->>'active')::boolean, false),
      'eligible', v_eligible,
      'claimed', v_claimed,
      'blockers', to_jsonb(v_block),
      'can_claim', v_eligible and not v_claimed
    ));
  end loop;
  return jsonb_build_object('ok', true, 'rewards', v_arr);
end $$;
revoke all on function public.store_my_free_rewards() from public, anon;
grant execute on function public.store_my_free_rewards() to authenticated;


