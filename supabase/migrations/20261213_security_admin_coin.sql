-- YKS ARENA 5.0 guvenlik/admin/moderator/coin/moderasyon
-- Veri silmez. Tum yetkili islemler security definer RPC + rol kontrolu ile.
-- ONEMLI: Asagidaki "ANA ADMIN" bolumunde kendi kullanici id'nizi girip o UPDATE'i calistirin.

alter table public.profiles add column if not exists role text not null default 'user';
alter table public.profiles add column if not exists profile_theme text not null default 'default';
alter table public.profiles add column if not exists banned_until timestamptz;
alter table public.profiles add column if not exists chat_banned_until timestamptz;
alter table public.profiles add column if not exists coins bigint not null default 0;
do $$ begin
  if not exists (select 1 from pg_constraint where conname='profiles_role_check') then
    alter table public.profiles add constraint profiles_role_check check (role in ('user','moderator','admin'));
  end if;
exception when others then raise notice 'role check atlandi: %', sqlerrm; end $$;

create table if not exists public.user_bans(
  id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id) on delete cascade,
  banned_by uuid, chat_only boolean not null default false, reason text, until_at timestamptz,
  created_at timestamptz not null default now(), unbanned_at timestamptz, unbanned_by uuid);
create table if not exists public.chat_violations(
  id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id) on delete cascade,
  area text not null default 'dm', word_matched text, action text, created_at timestamptz not null default now());
create table if not exists public.admin_audit_log(
  id uuid primary key default gen_random_uuid(), actor_id uuid, action text not null,
  target_id uuid, details text, created_at timestamptz not null default now());
create table if not exists public.coin_transactions(
  id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id) on delete cascade,
  amount bigint not null, kind text not null default 'adjust', ref text, reason text,
  actor_id uuid, balance_after bigint, created_at timestamptz not null default now());
create unique index if not exists coin_tx_idem on public.coin_transactions(user_id,kind,ref) where ref is not null;
create table if not exists public.app_config(
  key text primary key, value_json jsonb not null default '{}'::jsonb, updated_at timestamptz not null default now(), updated_by uuid);
create table if not exists public.chat_freeze(
  area text primary key check (area in ('global','clan','dm','room')),
  frozen boolean not null default false, reason text, updated_by uuid, updated_at timestamptz not null default now());
insert into public.chat_freeze(area) values ('global'),('clan'),('dm'),('room') on conflict (area) do nothing;
insert into public.app_config(key,value_json) values
 ('penalty_1_min','{"minutes":10}'::jsonb),('penalty_2_min','{"minutes":60}'::jsonb),
 ('penalty_3_min','{"minutes":1440}'::jsonb),('penalty_4_min','{"minutes":10080}'::jsonb),
 ('joker_prices','{"5050":10,"time":15,"skip":20}'::jsonb),
 ('coin_packs','[{"id":"pack_s","coins":100,"price_try":29.99},{"id":"pack_m","coins":550,"price_try":129.99},{"id":"pack_l","coins":1200,"price_try":249.99}]'::jsonb)
on conflict (key) do nothing;

create or replace function public.current_role() returns text language sql stable security definer set search_path=public as $$
  select coalesce((select role from public.profiles where id=auth.uid()),'user') $$;
create or replace function public.is_staff_auth() returns boolean language sql stable security definer set search_path=public as $$
  select public.current_role() in ('admin','moderator') $$;
create or replace function public.is_admin_auth() returns boolean language sql stable security definer set search_path=public as $$
  select public.current_role()='admin' $$;

alter table public.user_bans enable row level security;
alter table public.chat_violations enable row level security;
alter table public.admin_audit_log enable row level security;
alter table public.coin_transactions enable row level security;
alter table public.app_config enable row level security;
alter table public.chat_freeze enable row level security;
drop policy if exists bans_staff_read on public.user_bans;
create policy bans_staff_read on public.user_bans for select to authenticated using (public.is_staff_auth());
drop policy if exists viol_staff_read on public.chat_violations;
create policy viol_staff_read on public.chat_violations for select to authenticated using (public.is_staff_auth());
create policy viol_own_read on public.chat_violations for select to authenticated using (user_id=auth.uid());
drop policy if exists audit_staff_read on public.admin_audit_log;
create policy audit_staff_read on public.admin_audit_log for select to authenticated using (public.is_staff_auth());
drop policy if exists coin_own_read on public.coin_transactions;
create policy coin_own_read on public.coin_transactions for select to authenticated using (user_id=auth.uid() or public.is_staff_auth());
create policy config_read on public.app_config for select to authenticated using (true);
create policy freeze_read on public.chat_freeze for select to authenticated using (true);

create or replace function public.audit_log(p_action text,p_target uuid,p_details text) returns void
 language plpgsql security definer set search_path=public as $$
begin insert into public.admin_audit_log(actor_id,action,target_id,details) values(auth.uid(),p_action,p_target,p_details); end $$;

-- Profil hassas kolon korumasi: dogrudan istemci guncellemesi rol/coin/ban/tema degistiremez.
-- (security definer RPC'ler postgres olarak calisir, onlar izinlidir.)
create or replace function public.guard_profile_sensitive() returns trigger language plpgsql set search_path=public as $$
begin
  if current_user in ('postgres','service_role','supabase_admin') then return new; end if;
  if new.role is distinct from old.role then raise exception 'role_locked'; end if;
  if new.coins is distinct from old.coins then raise exception 'coin_locked'; end if;
  if new.banned_until is distinct from old.banned_until or new.chat_banned_until is distinct from old.chat_banned_until then raise exception 'ban_locked'; end if;
  if new.profile_theme is distinct from old.profile_theme then raise exception 'theme_locked'; end if;
  return new;
end $$;
drop trigger if exists trg_guard_profile on public.profiles;
create trigger trg_guard_profile before update on public.profiles for each row execute function public.guard_profile_sensitive();

-- ===== Moderasyon: normalize + kademeli ceza =====
create or replace function public.norm_text(p text) returns text language plpgsql immutable as $$
declare v text:=lower(coalesce(p,''));
begin
  v:=translate(v,'0123456789@#$€!|','oizeasgtbqasheil');
  v:=translate(v,'àáâäèéêëìíîïòóôöùúûüýÿñçşğışöüâîû','aaaaeeeeiiiioooouuuuyyncsgisouuaiu');
  v:=regexp_replace(v,'[^a-zçğıöşü ]',' ','g');
  v:=regexp_replace(v,'\s+',' ','g');
  return trim(v);
end $$;
create or replace function public.banned_word_hit(p_text text) returns text language plpgsql immutable as $$
declare v_norm text:=public.norm_text(p_text); v_join text:=replace(public.norm_text(p_text),' ',''); v_tok text;
  v_bad text[]:=array['amk','aq','sik','siktir','orospu','fahise','kaltak','gavat','pezevenk','ibne','oç','göt','sikerim','yarrak','yarak','amcik','amcık','amına','amina','piç','pic','sürtük','surtuk','kahpe','allahsız','kitapsız','aptall','gerzek','salak','beyinsiz','haysiyetsiz','serefsiz','şerefsiz','terbiyesiz'];
begin
  if v_norm='' then return null; end if;
  foreach v_tok in array string_to_array(v_norm,' ') loop
    if v_tok = any(v_bad) then return v_tok; end if;
    if length(v_tok)>=5 then
      -- tekrarlanan harf sisirilmis yazim: aaamk -> amk karsiligi
      if regexp_replace(v_tok,'(.)\1+','\1','g') = any(v_bad) then return v_tok; end if;
    end if;
  end loop;
  -- bosluklarla harf harf yazim (s i k t i r) -> birlesik metinde tam eslesme
  if v_join = any(v_bad) then return v_join; end if;
  return null;
end $$;
create or replace function public.config_minutes(p_key text,p_def int) returns int language sql stable as $$
  select coalesce(((select value_json from public.app_config where key=p_key)->>'minutes')::int,p_def) $$;
create or replace function public.apply_moderation(p_area text,p_content text) returns jsonb
 language plpgsql security definer set search_path=public as $$
declare v_uid uuid:=auth.uid(); v_word text; v_count int; v_min int:=0; v_until timestamptz; v_role text; v_frozen boolean; v_chat_until timestamptz; v_ban_until timestamptz;
begin
  if v_uid is null then return jsonb_build_object('status','auth_required'); end if;
  select role,banned_until,chat_banned_until into v_role,v_ban_until,v_chat_until from public.profiles where id=v_uid;
  if v_role='admin' then return jsonb_build_object('status','ok'); end if;
  if v_ban_until is not null and v_ban_until>now() then return jsonb_build_object('status','account_banned','until',v_ban_until); end if;
  select frozen into v_frozen from public.chat_freeze where area=p_area;
  if coalesce(v_frozen,false) or exists(select 1 from public.chat_freeze where area='global' and frozen) then
    return jsonb_build_object('status','chat_frozen'); end if;
  if v_chat_until is not null and v_chat_until>now() then
    return jsonb_build_object('status','chat_banned','until',v_chat_until,'reason','chat_banned_until:'||to_char(v_chat_until,'YYYY-MM-DD HH24:MI')); end if;
  v_word:=public.banned_word_hit(p_content);
  if v_word is null then return jsonb_build_object('status','ok'); end if;
  insert into public.chat_violations(user_id,area,word_matched,action) values(v_uid,p_area,v_word,'blocked');
  select count(*) into v_count from public.chat_violations where user_id=v_uid;
  if v_count>=5 then v_until:='infinity'::timestamptz;
  elsif v_count=1 then v_min:=public.config_minutes('penalty_1_min',10); v_until:=now()+make_interval(mins=>v_min);
  elsif v_count=2 then v_min:=public.config_minutes('penalty_2_min',60); v_until:=now()+make_interval(mins=>v_min);
  elsif v_count=3 then v_min:=public.config_minutes('penalty_3_min',1440); v_until:=now()+make_interval(mins=>v_min);
  else v_min:=public.config_minutes('penalty_4_min',10080); v_until:=now()+make_interval(mins=>v_min); end if;
  update public.profiles set chat_banned_until=v_until where id=v_uid;
  return jsonb_build_object('status','penalty','minutes',v_min,'violation_no',v_count,'until',v_until,'word',v_word);
end $$;
create or replace function public.enforce_chat(p_area text,p_content text) returns void
 language plpgsql security definer set search_path=public as $$
declare r jsonb:=public.apply_moderation(p_area,p_content); st text:=r->>'status';
begin
  if st='ok' then return; end if;
  if st='penalty' then
    if (r->>'violation_no')::int>=5 then raise exception 'profanity_violation_permanent'; end if;
    raise exception 'profanity_violation:% dk', coalesce(r->>'minutes','0');
  elsif st='chat_frozen' then raise exception 'chat_frozen';
  elsif st='chat_banned' then raise exception '%', coalesce(r->>'reason','chat_banned');
  elsif st='account_banned' then raise exception 'account_banned';
  else raise exception '%', st; end if;
end $$;
create or replace function public.moderate_message(p_area text,p_text text) returns jsonb
 language plpgsql security definer set search_path=public as $$
declare r jsonb:=public.apply_moderation(p_area,p_text); st text:=r->>'status';
begin
  if st='ok' then return jsonb_build_object('allowed',true); end if;
  if st='penalty' then
    if coalesce((r->>'violation_no')::int,0)>=5 then
      return jsonb_build_object('allowed',false,'reason','profanity_violation_permanent','until',r->>'until','violation_no',r->>'violation_no');
    end if;
    return jsonb_build_object('allowed',false,'reason','profanity_violation:'||coalesce(r->>'minutes','0')||' dk','until',r->>'until','violation_no',r->>'violation_no');
  end if;
  return jsonb_build_object('allowed',false,'reason',coalesce(r->>'reason',st),'until',r->>'until');
end $$;
grant execute on function public.moderate_message(text,text) to authenticated;

create or replace function public.trg_moderate_dm() returns trigger language plpgsql security definer set search_path=public as $$
declare r jsonb:=public.apply_moderation('dm',new.content);
begin if coalesce(r->>'status','ok')<>'ok' then return null; end if; return new; end $$;
create or replace function public.trg_moderate_clan() returns trigger language plpgsql security definer set search_path=public as $$
declare r jsonb:=public.apply_moderation('clan',new.content);
begin if coalesce(r->>'status','ok')<>'ok' then return null; end if; return new; end $$;
create or replace function public.trg_moderate_room() returns trigger language plpgsql security definer set search_path=public as $$
declare r jsonb:=public.apply_moderation('room',new.content);
begin if coalesce(r->>'status','ok')<>'ok' then return null; end if; return new; end $$;
drop trigger if exists trg_mod_dm on public.direct_messages;
create trigger trg_mod_dm before insert on public.direct_messages for each row execute function public.trg_moderate_dm();
drop trigger if exists trg_mod_clan on public.clan_messages;
create trigger trg_mod_clan before insert on public.clan_messages for each row execute function public.trg_moderate_clan();
drop trigger if exists trg_mod_room on public.study_room_messages;
create trigger trg_mod_room before insert on public.study_room_messages for each row execute function public.trg_moderate_room();

-- ===== Admin RPC'leri =====
create or replace function public.admin_set_role(p_user uuid,p_role text) returns void
 language plpgsql security definer set search_path=public as $$
declare v_target_role text;
begin
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if p_role not in ('user','moderator') then raise exception 'invalid_role_use_seed_for_admin'; end if;
  select role into v_target_role from public.profiles where id=p_user;
  if v_target_role='admin' then raise exception 'main_admin_protected'; end if;
  update public.profiles set role=p_role where id=p_user;
  perform public.audit_log('set_role',p_user,'role='||p_role);
end $$;
grant execute on function public.admin_set_role(uuid,text) to authenticated;

create or replace function public.admin_set_ban(p_user uuid,p_minutes int,p_reason text,p_chat_only boolean) returns void
 language plpgsql security definer set search_path=public as $$
declare v_role text; v_until timestamptz;
begin
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;
  select role into v_role from public.profiles where id=p_user;
  if v_role='admin' then raise exception 'main_admin_protected'; end if;
  if p_minutes is null or p_minutes<=0 then
    update public.profiles set banned_until=null, chat_banned_until=null where id=p_user and not coalesce(p_chat_only,false);
    if coalesce(p_chat_only,false) then update public.profiles set chat_banned_until=null where id=p_user; end if;
    update public.user_bans set unbanned_at=now(),unbanned_by=auth.uid() where user_id=p_user and unbanned_at is null;
    perform public.audit_log('unban',p_user,coalesce(p_reason,'')); return;
  end if;
  v_until:= case when p_minutes>=5256000 then 'infinity'::timestamptz else now()+make_interval(mins=>p_minutes) end;
  if coalesce(p_chat_only,false) then update public.profiles set chat_banned_until=v_until where id=p_user;
  else update public.profiles set banned_until=v_until where id=p_user; end if;
  insert into public.user_bans(user_id,banned_by,chat_only,reason,until_at) values(p_user,auth.uid(),coalesce(p_chat_only,false),p_reason,v_until);
  perform public.audit_log('ban',p_user,'minutes='||p_minutes||' chat_only='||coalesce(p_chat_only,false)||' '||coalesce(p_reason,''));
end $$;
grant execute on function public.admin_set_ban(uuid,int,text,boolean) to authenticated;

create or replace function public.admin_set_chat_freeze(p_area text,p_frozen boolean) returns void
 language plpgsql security definer set search_path=public as $$
begin
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;
  update public.chat_freeze set frozen=p_frozen,updated_by=auth.uid(),updated_at=now() where area=p_area;
  perform public.audit_log('chat_freeze',null,p_area||'='||p_frozen);
end $$;
grant execute on function public.admin_set_chat_freeze(text,boolean) to authenticated;

create or replace function public.admin_delete_message(p_kind text,p_id uuid) returns void
 language plpgsql security definer set search_path=public as $$
begin
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;
  if p_kind='dm' then delete from public.direct_messages where id=p_id;
  elsif p_kind='clan' then delete from public.clan_messages where id=p_id;
  elsif p_kind='room' then delete from public.study_room_messages where id=p_id;
  else raise exception 'invalid_kind'; end if;
  perform public.audit_log('delete_message',p_id,p_kind);
end $$;
grant execute on function public.admin_delete_message(text,uuid) to authenticated;

create or replace function public.admin_coin_adjust(p_user uuid,p_amount bigint,p_reason text) returns jsonb
 language plpgsql security definer set search_path=public as $$
declare v_bal bigint;
begin
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if p_amount=0 then raise exception 'amount_zero'; end if;
  select coins into v_bal from public.profiles where id=p_user for update;
  if v_bal is null then raise exception 'no_user'; end if;
  if v_bal+p_amount<0 then raise exception 'insufficient_coins'; end if;
  v_bal:=v_bal+p_amount;
  update public.profiles set coins=v_bal where id=p_user;
  insert into public.coin_transactions(user_id,amount,kind,reason,actor_id,balance_after)
    values(p_user,p_amount,'admin_adjust',p_reason,auth.uid(),v_bal);
  perform public.audit_log('coin_adjust',p_user,'amount='||p_amount||' '||coalesce(p_reason,''));
  return jsonb_build_object('new_balance',v_bal);
end $$;
grant execute on function public.admin_coin_adjust(uuid,bigint,text) to authenticated;

-- Joker kaydi: mevcut g_joker bakiyeyi dusurur; bu RPC yalnizca deftere idempotent kayit yazar (cift dusum yok).
create or replace function public.coin_record_joker(p_match text,p_kind text,p_price bigint) returns void
 language plpgsql security definer set search_path=public as $$
declare v_bal bigint;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if p_price is null or p_price<=0 then return; end if;
  select coins into v_bal from public.profiles where id=auth.uid();
  insert into public.coin_transactions(user_id,amount,kind,ref,reason,balance_after)
    values(auth.uid(),-p_price,'joker',p_match||':'||p_kind,'g_joker',v_bal)
  on conflict (user_id,kind,ref) where ref is not null do nothing;
end $$;
grant execute on function public.coin_record_joker(text,text,bigint) to authenticated;

create or replace function public.coin_config_list() returns table(key text,value_json jsonb)
 language sql security definer set search_path=public as $$ select key,value_json from public.app_config order by key $$;
grant execute on function public.coin_config_list() to authenticated;

create or replace function public.admin_set_config(p_key text,p_value jsonb) returns void
 language plpgsql security definer set search_path=public as $$
begin
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  insert into public.app_config(key,value_json,updated_by) values(p_key,p_value,auth.uid())
    on conflict(key) do update set value_json=excluded.value_json,updated_by=excluded.updated_by,updated_at=now();
  perform public.audit_log('set_config',null,p_key);
end $$;
grant execute on function public.admin_set_config(text,jsonb) to authenticated;

create or replace function public.admin_set_my_theme(p_theme text) returns void
 language plpgsql security definer set search_path=public as $$
begin
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;
  if p_theme not in ('default','crimson','ocean','royal','forest','sunset','gold','midnight') then raise exception 'invalid_theme'; end if;
  update public.profiles set profile_theme=p_theme where id=auth.uid();
  perform public.audit_log('set_theme',auth.uid(),p_theme);
end $$;
grant execute on function public.admin_set_my_theme(text) to authenticated;

-- Satin alma: odeme dogrulamasi olmadan coin YUKLENMEZ. Saglayici baglaninca webhook bu RPC'yi cagirir.
create or replace function public.coin_credit_verified_payment(p_user uuid,p_amount bigint,p_ref text) returns void
 language plpgsql security definer set search_path=public as $$
declare v_bal bigint;
begin
  -- yalnizca service_role / postgres (webhook) cagirabilir; kullanici oturumu reddedilir
  if current_user not in ('postgres','service_role','supabase_admin') then raise exception 'payment_webhook_only'; end if;
  select coins into v_bal from public.profiles where id=p_user for update;
  v_bal:=v_bal+p_amount;
  update public.profiles set coins=v_bal where id=p_user;
  insert into public.coin_transactions(user_id,amount,kind,ref,reason,balance_after)
    values(p_user,p_amount,'purchase_verified',p_ref,'payment webhook',v_bal)
  on conflict (user_id,kind,ref) where ref is not null do nothing;
end $$;

-- ===== ANA ADMIN (kendi hesabiniz) =====
-- 1) Kendinizin user id'sini bulun:
--    select id,email from auth.users;  -- veya profildeki id
-- 2) Fonksiyon tanimlarindan SONRA asagidaki satiri id'nizle calistirin (yorumu kaldirin):
-- update public.profiles set role='admin' where id = 'BURAYA_KENDI_UUIDINIZ';
