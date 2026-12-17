-- YKS ARENA 7.2 sohbet yasagi kaldirma + neden kaydi duzeltmesi
-- SORUN 1: Otomatik moderasyon (apply_moderation) user_bans'a KAYIT INSERT ETMiyordu;
--          sebep hicbir yerde gorunmuyordu, panelden kaldirma kaydi bulamayip etkisiz oluyordu.
-- SORUN 2: admin_set_ban kaldirma dalinda BUGUN partner DIŞI tum aktif user_bans satirlarini
--          (hem sohbet hem ban) unbanned yapiyordu ve p_chat_only=false ise AYNI ANDA
--          hem banned_until hem chat_banned_until'i siliyordu.
-- Düzeltme: (a) apply_moderation artik her cezada user_bans'a reason'li kayit acar (veren = NULL -> "Otomatik sistem").
--          (b) admin_set_ban YALNIZCA ilgili turu (sadece sohbet / sadece ban) kaldirir, dogru satiri isaretler,
--              audit'e tur+sebep yazar. Yetki (staff_only / main_admin_protected) sunucuda aynen korunur.
-- Veri silme YOK; RLS/tablolar degismez.

-- (a) apply_moderation: cezada user_bans kaydi (neden: "Küfür ve hakaret: <kelime> (Alan: <area>, İhlal <n>)")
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
  -- YENI: her cezada user_bans kaydi ac (kaldirma + neden goruntuleme buradan calisir)
  insert into public.user_bans(user_id,banned_by,chat_only,reason,until_at)
  values(v_uid,null,true,
    'Küfür ve hakaret' || case when v_word is not null then ' ('||v_word||')' else '' end
    || ' · Alan: '||coalesce(p_area,'dm')||' · İhlal no: '||v_count,
    v_until);
  return jsonb_build_object('status','penalty','minutes',v_min,'violation_no',v_count,'until',v_until,'word',v_word);
end $$;

-- (b) admin_set_ban: yalniz ilgili turu kaldirir/dogrular
create or replace function public.admin_set_ban(p_user uuid,p_minutes int,p_reason text,p_chat_only boolean) returns void
 language plpgsql security definer set search_path=public as $$
declare v_role text; v_until timestamptz; v_chat boolean:=coalesce(p_chat_only,false);
begin
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;
  select role into v_role from public.profiles where id=p_user;
  if v_role='admin' then raise exception 'main_admin_protected'; end if;
  if p_minutes is null or p_minutes<=0 then
    if v_chat then
      update public.profiles set chat_banned_until=null where id=p_user;
      update public.user_bans set unbanned_at=now(),unbanned_by=auth.uid()
        where user_id=p_user and chat_only=true and unbanned_at is null;
    else
      update public.profiles set banned_until=null where id=p_user;
      update public.user_bans set unbanned_at=now(),unbanned_by=auth.uid()
        where user_id=p_user and chat_only=false and unbanned_at is null;
    end if;
    perform public.audit_log('unban',p_user,(case when v_chat then 'sohbet yasagi kaldirildi' else 'ban kaldirildi' end)||' :: '||coalesce(p_reason,''));
    return;
  end if;
  v_until:= case when p_minutes>=5256000 then 'infinity'::timestamptz else now()+make_interval(mins=>p_minutes) end;
  if v_chat then update public.profiles set chat_banned_until=v_until where id=p_user;
  else update public.profiles set banned_until=v_until where id=p_user; end if;
  -- ayni turden onceki aktif kayitlari kapat (cift kayit/birikme onleme; tarih korunur, silinmez)
  update public.user_bans set unbanned_at=now(),unbanned_by=auth.uid()
    where user_id=p_user and chat_only=v_chat and unbanned_at is null;
  insert into public.user_bans(user_id,banned_by,chat_only,reason,until_at)
  values(p_user,auth.uid(),v_chat,p_reason,v_until);
  perform public.audit_log('ban',p_user,'minutes='||p_minutes||' chat_only='||v_chat||' '||coalesce(p_reason,''));
end $$;
grant execute on function public.admin_set_ban(uuid,int,text,boolean) to authenticated;
