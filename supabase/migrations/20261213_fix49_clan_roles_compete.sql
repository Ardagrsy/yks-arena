-- ============================================================
-- YKS ARENA fix49 — Klan yardımcı (Yönetici) + yarışma izni
-- Ekleme: clan_members.compete_enabled (nullable; NULL = açık sayılır, eski satırlar bozulmaz)
-- RPC'ler (hepsi SECURITY DEFINER + kimlik kontrolü):
--   clan_set_member_role(p_user uuid, p_role text)  — sadece klan lideri; rol 'Yönetici'|'Üye'
--   clan_set_compete(p_user uuid, p_enabled bool)   — lider/yardımcı; hedef kendini değiştiremez
--   clan_kick(p_user uuid)                          — lider/yardımcı; lider atılamaz, lider kendini atamaz
-- Dinamik: clans/clan_members tabloları canlıda yoksa hiçbir şey yapmadan biter.
-- ============================================================

do $$
begin
  if to_regclass('public.clan_members') is null then
    raise notice 'clan_members yok — fix49 atlandi';
    return;
  end if;

  if not exists (select 1 from information_schema.columns
                 where table_schema='public' and table_name='clan_members' and column_name='compete_enabled') then
    execute 'alter table public.clan_members add column compete_enabled boolean';
  end if;
end $$;

create or replace function public._clan_my(p_clan uuid)
returns text language plpgsql stable security definer set search_path=public as $$
declare v_role text;
begin
  select role into v_role from public.clan_members
   where clan_id = p_clan and user_id = auth.uid();
  if v_role is null then
    if exists (select 1 from public.clans c where c.id = p_clan and c.leader_id = auth.uid()) then
      return 'Lider';
    end if;
    return null;
  end if;
  return v_role;
end $$;
revoke all on function public._clan_my(uuid) from public;

create or replace function public.clan_set_member_role(p_user uuid, p_role text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_uid uuid := auth.uid();
  v_clan uuid; v_my text; v_target_role text;
begin
  perform set_config('yks.coin_rpc','on',true);
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_role not in ('Yönetici','Yonetici','Üye','Uye') then raise exception 'invalid_role'; end if;
  if p_user is null or p_user = v_uid then raise exception 'invalid_user'; end if;

  select clan_id, role into v_clan, v_target_role from public.clan_members where user_id = p_user;
  if v_clan is null then raise exception 'not_member'; end if;
  v_my := public._clan_my(v_clan);
  if v_my is distinct from 'Lider' and not exists (select 1 from public.clans c where c.id=v_clan and c.leader_id=v_uid) then
    raise exception 'only_clan_leader';
  end if;
  if v_target_role = 'Lider' then raise exception 'cannot_change_leader'; end if;
  if exists (select 1 from public.clans c where c.id=v_clan and c.leader_id=p_user) then
    raise exception 'cannot_change_leader';
  end if;

  update public.clan_members set role = case when p_role in ('Yönetici','Yonetici') then 'Yönetici' else 'Üye' end
   where clan_id = v_clan and user_id = p_user;
  perform public.audit_log('clan_role', p_user, 'clan='||v_clan||' role='||(case when p_role in ('Yönetici','Yonetici') then 'Yönetici' else 'Üye' end));
  return jsonb_build_object('ok', true, 'role', case when p_role in ('Yönetici','Yonetici') then 'Yönetici' else 'Üye' end);
end $$;
grant execute on function public.clan_set_member_role(uuid,text) to authenticated;

create or replace function public.clan_set_compete(p_user uuid, p_enabled boolean)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_uid uuid := auth.uid();
  v_clan uuid; v_my text;
begin
  perform set_config('yks.coin_rpc','on',true);
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_user is null or p_user = v_uid then raise exception 'invalid_user'; end if;
  if p_enabled is null then raise exception 'invalid_enabled'; end if;

  select clan_id into v_clan from public.clan_members where user_id = p_user;
  if v_clan is null then raise exception 'not_member'; end if;
  v_my := public._clan_my(v_clan);
  if not (v_my = 'Lider' or v_my in ('Yönetici','Yonetici')
          or exists (select 1 from public.clans c where c.id=v_clan and c.leader_id=v_uid)) then
    raise exception 'only_clan_leader_or_helper';
  end if;
  if exists (select 1 from public.clans c where c.id=v_clan and c.leader_id=p_user) then
    raise exception 'cannot_change_leader';
  end if;

  if not exists (select 1 from information_schema.columns
                 where table_schema='public' and table_name='clan_members' and column_name='compete_enabled') then
    raise exception 'no_compete_column';
  end if;
  update public.clan_members set compete_enabled = p_enabled
   where clan_id = v_clan and user_id = p_user;
  perform public.audit_log('clan_compete', p_user, 'clan='||v_clan||' enabled='||p_enabled);
  return jsonb_build_object('ok', true, 'compete_enabled', p_enabled);
end $$;
grant execute on function public.clan_set_compete(uuid,boolean) to authenticated;

create or replace function public.clan_kick(p_user uuid)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_uid uuid := auth.uid();
  v_clan uuid; v_my text; v_target text;
begin
  perform set_config('yks.coin_rpc','on',true);
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_user is null or p_user = v_uid then raise exception 'invalid_user'; end if;

  select clan_id, role into v_clan, v_target from public.clan_members where user_id = p_user;
  if v_clan is null then raise exception 'not_member'; end if;
  v_my := public._clan_my(v_clan);
  if not (v_my = 'Lider' or v_my in ('Yönetici','Yonetici')
          or exists (select 1 from public.clans c where c.id=v_clan and c.leader_id=v_uid)) then
    raise exception 'only_clan_leader_or_helper';
  end if;
  if v_target = 'Lider' or exists (select 1 from public.clans c where c.id=v_clan and c.leader_id=p_user) then
    raise exception 'cannot_kick_leader';
  end if;

  delete from public.clan_members where clan_id = v_clan and user_id = p_user;
  perform public.audit_log('clan_kick', p_user, 'clan='||v_clan);
  return jsonb_build_object('ok', true);
end $$;
grant execute on function public.clan_kick(uuid) to authenticated;
