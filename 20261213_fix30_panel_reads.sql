-- ============================================================
-- YKS ARENA fix30 — PANEL OKUMA + SEVIYE AYARI GUCLENDIRME
-- Sorun: fix29 SQL'i calisti (admin_login RPC'ler kisii: auth_required/admin_violation_detail aktif),
-- ancak admin paneli ihlal listesi bosldu. Kok nedenler:
--   (a) chat_violations/admin_audit_log icin authenticated'a SELECT yetkisi (GRANT) eksik:
--       RLS politikasi var ama tablo yetkisi yoksa PostgREST 42501 doner, client [].call duser.
--   (b) user_bans SELECT yetkisi de eksik olabilir (panel banlari goremedi).
-- Duzeltme: authenticated'a SELECT (violations/bans/audit) + staff politikalar korunur.
-- Ayrica admin_set_warning_level: kademe sayacina giren "admin_level" kayitlari severity=2 yapilir
--   (seviye artirma gercekten kademe sayacini artirir; ceza UYGULAMAZ, attributed=admindir).
-- "Invalid Date" istemci tarafinda duzeltildi (fix30 client).
-- ============================================================

grant select on public.chat_violations to authenticated;
grant select on public.user_bans to authenticated;
grant select on public.admin_audit_log to authenticated;
grant select on public.profiles to authenticated;

-- Panel list() RPC'si (staff): violations + bans + audit tek cagrida, RLS bypass degil (security definer + staff kontrolu)
create or replace function public.admin_panel_data() returns jsonb
 language plpgsql security definer set search_path=public as $$
declare v_uid uuid:=auth.uid();
begin
  if v_uid is null then return jsonb_build_object('status','auth_required'); end if;
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;
  return jsonb_build_object(
    'violations', coalesce((select jsonb_agg(row_to_json(t) order by t.created_at desc) from (select * from public.chat_violations order by created_at desc limit 200) t), '[]'::jsonb),
    'bans', coalesce((select jsonb_agg(row_to_json(t) order by t.created_at desc) from (select * from public.user_bans order by created_at desc limit 300) t), '[]'::jsonb),
    'audit', coalesce((select jsonb_agg(row_to_json(t) order by t.created_at desc) from (select * from public.admin_audit_log order by created_at desc limit 200) t), '[]'::jsonb)
  );
end $$;
grant execute on function public.admin_panel_data() to authenticated;

-- Seviye ayari (seviye kaydi severity=2: kademe sayacina girer ama ceza uretmez)
create or replace function public.admin_set_warning_level(p_user uuid,p_level int,p_reason text) returns void
 language plpgsql security definer set search_path=public as $$
declare v_role text; v_level int:=greatest(0,least(coalesce(p_level,0),20)); v_active int; v_i int;
begin
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;
  select role into v_role from public.profiles where id=p_user;
  if v_role='admin' then raise exception 'main_admin_protected'; end if;
  select count(*) into v_active from public.chat_violations
   where user_id=p_user and retracted_at is null and coalesce(severity,2)>=2 and coalesce(action,'blocked')<>'shadow';
  if v_level < v_active then
    update public.chat_violations set retracted_at=now(),retracted_by=auth.uid(),
      retract_reason=coalesce(nullif(trim(p_reason),''),'Admin ihlal seviyesini düşürdü')
     where id in (select id from public.chat_violations
       where user_id=p_user and retracted_at is null and coalesce(severity,2)>=2 and coalesce(action,'blocked')<>'shadow'
       order by created_at desc limit (v_active-v_level));
  elsif v_level > v_active then
    for v_i in 1..(v_level-v_active) loop
      insert into public.chat_violations(user_id,area,word_matched,action,category,severity,message_preview,flagged,level_no,sim_minutes,penalty_minutes)
      values(p_user,'admin','seviye-ayari','admin_level','Admin ihlal seviyesi ayarı',2,'',false,v_active+v_i,null,null);
    end loop;
  end if;
  perform public.audit_log('warning_level',p_user,'level='||v_level||' '||coalesce(p_reason,''));
end $$;
grant execute on function public.admin_set_warning_level(uuid,int,text) to authenticated;
