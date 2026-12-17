-- ============================================================
-- YKS ARENA fix35 — profiles uzerindeki coin'i geri alan gizli trigger
-- Belirti (fix34 dogrulamasi): coin_write_failed expected=100 actual=0
-- Yani UPDATE calisiyor ama ayni transaction icinde deger 0 kaliyor:
-- canlida, adi bilinmeyen baska bir BEFORE UPDATE trigger'i
-- NEW.coins'i OLD degeri ile eziyor (sessizce). Bu SQL:
--   1) profiles uzerindeki, govdesinde "coins" gecen TUM trigger'lari
--      bulur ve bizim guard haric hepsini kapatir (isim tahmini YOK).
--   2) Guard trigger'i tek ve guncel haliyle yeniden kurar.
--   3) admin_coin_adjust'i yaz-dogrula surumuyle yeniden kurar.
-- ============================================================

do $$
declare r record;
begin
  for r in
    select t.tgname
    from pg_trigger t
    join pg_class c on c.oid = t.tgrelid
    join pg_namespace n on n.oid = c.relnamespace
    join pg_proc p on p.oid = t.tgfoid
    where n.nspname = 'public'
      and c.relname = 'profiles'
      and not t.tgisinternal
      and t.tgname <> 'trg_guard_profile'
      and (p.prosrc ilike '%coins%' or t.tgname ilike '%coin%')
  loop
    execute format('alter table public.profiles disable trigger %I', r.tgname);
  end loop;
end $$;

drop trigger if exists trg_guard_profile on public.profiles;
create or replace function public.guard_profile_sensitive() returns trigger
 language plpgsql set search_path=public as $$
declare v_allow text;
begin
  if current_user in ('postgres','service_role','supabase_admin') then return new; end if;
  v_allow := current_setting('yks.coin_rpc', true);
  if v_allow = 'on' then return new; end if;
  if new.role is distinct from old.role then raise exception 'role_locked'; end if;
  if new.coins is distinct from old.coins then raise exception 'coin_locked'; end if;
  if new.banned_until is distinct from old.banned_until or new.chat_banned_until is distinct from old.chat_banned_until then raise exception 'ban_locked'; end if;
  if new.profile_theme is distinct from old.profile_theme then raise exception 'theme_locked'; end if;
  return new;
end $$;
create trigger trg_guard_profile before update on public.profiles for each row execute function public.guard_profile_sensitive();
alter table public.profiles enable trigger trg_guard_profile;

create or replace function public.admin_coin_adjust(p_user uuid,p_amount bigint,p_reason text) returns jsonb
 language plpgsql security definer set search_path=public as $$
declare v_bal bigint; v_check bigint;
begin
  perform set_config('yks.coin_rpc','on',true);
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if p_amount=0 then raise exception 'amount_zero'; end if;
  select coins into v_bal from public.profiles where id=p_user for update;
  if v_bal is null then raise exception 'no_user'; end if;
  if v_bal+p_amount<0 then raise exception 'insufficient_coins'; end if;
  v_bal:=v_bal+p_amount;
  update public.profiles set coins=v_bal where id=p_user;
  select coins into v_check from public.profiles where id=p_user;
  if v_check is distinct from v_bal then raise exception 'coin_write_failed expected=% actual=%', v_bal, v_check; end if;
  insert into public.coin_transactions(user_id,amount,kind,reason,actor_id,balance_after)
    values(p_user,p_amount,'admin_adjust',p_reason,auth.uid(),v_bal);
  perform public.audit_log('coin_adjust',p_user,'amount='||p_amount||' '||coalesce(p_reason,''));
  return jsonb_build_object('new_balance',v_bal);
end $$;
grant execute on function public.admin_coin_adjust(uuid,bigint,text) to authenticated;
