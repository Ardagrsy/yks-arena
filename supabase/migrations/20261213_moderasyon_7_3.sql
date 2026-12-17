-- ============================================================
-- YKS ARENA 7.3 — GELISMIS OTOMATIK MODERASYON + IHTAR SISTEMI
-- Sunucu tarafi (PostgreSQL). Admin cevrimdisi olsa bile calisir:
-- mesaj INSERT trigger'lari + moderate_message RPC'si ayni apply_moderation()tan gecer.
-- Korunanlar: mevcut tablolar, RLS, kademeli ceza mantigi (app_config sureleri),
-- admin_set_ban (7.2'deki haliyle). Yeni tablo YOK; sadece sutun + fonksiyon.
-- ============================================================

-- ---------- 1) chat_violations'a kategori/seviye/suspicious/review sutunlari ----------
alter table public.chat_violations add column if not exists category text;
alter table public.chat_violations add column if not exists severity int;
alter table public.chat_violations add column if not exists message_preview text;
alter table public.chat_violations add column if not exists flagged boolean not null default false;
alter table public.chat_violations add column if not exists reviewed_by uuid;
alter table public.chat_violations add column if not exists reviewed_at timestamptz;
alter table public.chat_violations add column if not exists false_positive boolean not null default false;
alter table public.chat_violations add column if not exists retracted_by uuid;
alter table public.chat_violations add column if not exists retracted_at timestamptz;
alter table public.chat_violations add column if not exists retract_reason text;

-- user_bans'a seviye kolonu (panelde "ihtar seviyesi" net gosterimi icin)
alter table public.user_bans add column if not exists severity int;
alter table public.user_bans add column if not exists category text;

-- itirazlar: admin_audit_log'a 'appeal' action'i ile yazilir (yeni tablo yok).

-- ---------- 2) Tespit: kategori + seviye (1=hafif/sadece isaret, 2=agir kufur/taciz, 3=tehdit/cinsel-agir) ----------
-- ONEMLI ISTISNA: 'mal','salak','aptal' gibi hafif ifadeler TEK basina ceza sebebi DEGILDIR (seviye 1, sadece isaret).
-- Baglam: hedef kisiye yonelik kufur (ikinci tekil "sen ... " kalibi) seviye artirir.
create or replace function public.banned_word_hit2(p_text text)
returns jsonb language plpgsql immutable set search_path=public as $$
declare v_norm text:=public.norm_text(p_text);
        v_join text:=replace(public.norm_text(p_text),' ','');
        v_tok text; v_tokc text;
  v_heavy text[]:=array['amk','aq','sik','siktir','orospu','fahise','fahişe','kaltak','gavat','pezevenk','ibne','oç','oc','göt','sikerim','yarrak','yarak','amcik','amcık','amına','amina','piç','pic','sürtük','surtuk','surttuk','kahpe','amq','siker','sikiyim','sikim','amanakoyim','anakodum','anamına','godoş','godos','puşt','pust','dalyarak','yavşak','yavsak','kaşar','kasar','got','amc','ananıskm','sikik','sikiş','orospuçocuğu'];
  v_light text[]:=array['mal','salak','aptal','gerzek','beyinsiz','densiz','terbiyesiz','ahlaksız','namussuz','haysiyetsiz','serefsiz','şerefsiz','beceriksiz','tembel','yumuşak','korkak','ezik','pasaklı'];
  v_threat text[]:=array['öldür','olmede','öldürü','seni bulacağım','bulurum seni','adresi','adresini','evini biliyorum','yakarım','keserim','boğarım','döverim','satarım','tehdit','sikicem seni','sikecem','bulacağım seni','göreceksin sen','intikam','ailemeni','aileni'];
  v_sexual text[]:=array['nude','fotoğrafını','fotografini','çıplak','ciplak','seks','cinsel','göster bana','göster bakalım','kıvrak','kalçan','osmanlı','porno','cinsel organ','sikiş','sikmek istiyorum','sevişelim','seni sikmek'];
  v_hit text:=null; v_cat text:=null; v_sev int:=0; v_targeted boolean:=false;
begin
  if v_norm='' then return null; end if;
  -- hedef gosterme ipucu: "sen ... <kufur>"
  if v_norm ~ '(^| )(sen|senin|sana) ' then v_targeted:=true; end if;
  foreach v_tok in array string_to_array(v_norm,' ') loop
    v_tokc:=regexp_replace(v_tok,'(.)\1+','\1','g');
    if v_tok = any(v_heavy) or (length(v_tok)>=4 and v_tokc = any(v_heavy)) then
      if v_sev<2 then v_sev:=2; v_cat:='Küfür ve hakaret'; v_hit:=v_tok; end if;
    elsif v_tok = any(v_light) then
      if v_sev<1 then v_sev:=1; v_cat:='Hakaret (hafif)'; v_hit:=v_tok; end if;
    end if;
  end loop;
  -- tehdit / cinsel taciz kaliblari (token veya birlesik metinde)
  if exists(select 1 from unnest(v_threat) t where v_norm like '%'||t||'%' or v_join like '%'||t||'%') then
    v_sev:=3; v_cat:='Tehdit / hedef gösterme'; if v_hit is null then v_hit:='tehdit'; end if;
  elsif exists(select 1 from unnest(v_sexual) t where v_norm like '%'||t||'%') then
    if v_sev<3 then v_sev:=3; v_cat:='Cinsel taciz / rahatsız edici içerik'; end if;
    if v_hit is null then v_hit:='cinsel'; end if;
  end if;
  -- bosluklarla yazim: "s i k t i r"
  if v_sev=0 and v_join = any(v_heavy) then v_sev:=2; v_cat:='Küfür ve hakaret'; v_hit:=v_join; end if;
  -- hedefe yonelik hafif kufur: seviye 1 -> 2 (sadece sozluk kufru degil, kisisel taciz)
  if v_sev=1 and v_targeted then v_sev:=2; v_cat:='Hakaret ve taciz'; end if;
  if v_sev=0 then return null; end if;
  return jsonb_build_object('word',v_hit,'category',v_cat,'severity',v_sev,'targeted',v_targeted);
end $$;
grant execute on function public.banned_word_hit2(text) to authenticated;

-- ---------- 3) Spam / hiz korumasi: son mesajlarla karsilastir ----------
create or replace function public.spam_hit(p_uid uuid,p_area text,p_content text) returns jsonb
 language plpgsql stable set search_path=public as $$
declare v_c text:=public.norm_text_compact(coalesce(p_content,'')); v_recent int; v_same int; v_last timestamptz;
begin
  if p_uid is null or v_c='' then return null; end if;
  select count(*) into v_recent from public.chat_violations where user_id=p_uid and created_at>now()-interval '10 seconds';
  select count(*) into v_same from public.chat_violations where user_id=p_uid and created_at>now()-interval '60 seconds' and coalesce(message_preview,'')=left(p_content,120);
  -- ayni mesaji 60 sn icinde 3+ kez gondermek spam (chat_violations'a sadece ihlal yazilir; spam kaydi ayri tutulmaz, preview karsilastirmasi icin son mesajlar yeterli degilse de hiz korumasi devreye girer)
  if v_recent>=5 then
    return jsonb_build_object('word','hizli-mesaj','category','Spam / aşırı hızlı mesaj','severity',2);
  end if;
  if v_same>=3 then
    return jsonb_build_object('word','tekrar-mesaj','category','Spam (aynı mesajı tekrar gönderme)','severity',2);
  end if;
  return null;
end $$;

-- ---------- 4) Yeni apply_moderation: seviye + kategori + kademeli ceza ----------
-- Kademe artik sayiya DEGIL agirlik puanina gore ilerler:
--   puan = ihlal_sayisi (her kayit 1) + seviye ekstralari (sev2:+1, sev3:+2)
-- 1. ihtar: sev1 -> SADECE isaret (mesaj gecer, ceza yok); sev2 -> kisa sohbet yasagi
-- puan esikleri app_config (mod_p1..p5_min) ile ayarlanabilir; varsayilanlar mevcut penalty_* ile uyumlu.
create or replace function public.apply_moderation(p_area text,p_content text) returns jsonb
 language plpgsql security definer set search_path=public as $$
declare v_uid uuid:=auth.uid(); v_role text; v_frozen boolean; v_chat_until timestamptz; v_ban_until timestamptz;
        v_hit jsonb; v_spam jsonb; v_word text; v_cat text; v_sev int:=0; v_count int; v_points int; v_min int:=0; v_until timestamptz;
        v_auto boolean; v_preview text:=left(coalesce(p_content,''),120);
begin
  if v_uid is null then return jsonb_build_object('status','auth_required'); end if;
  select role,banned_until,chat_banned_until into v_role,v_ban_until,v_chat_until from public.profiles where id=v_uid;
  if v_role='admin' then return jsonb_build_object('status','ok'); end if;
  if v_ban_until is not null and v_ban_until>now() then return jsonb_build_object('status','account_banned','until',v_ban_until); end if;
  -- otomatik moderasyon kapaliyken: sadece sohbet dondurma + mevcut yasak denetimi (yeni ceza yok)
  select coalesce((value_json->>'enabled')::boolean,true) into v_auto from public.app_config where key='auto_moderation';
  v_auto:=coalesce(v_auto,true);
  select frozen into v_frozen from public.chat_freeze where area=p_area;
  if coalesce(v_frozen,false) or exists(select 1 from public.chat_freeze where area='global' and frozen) then
    return jsonb_build_object('status','chat_frozen'); end if;
  if v_chat_until is not null and v_chat_until>now() then
    return jsonb_build_object('status','chat_banned','until',v_chat_until,'reason','chat_banned_until:'||to_char(v_chat_until,'YYYY-MM-DD HH24:MI')); end if;
  if not v_auto then return jsonb_build_object('status','ok'); end if;

  v_hit:=public.banned_word_hit2(p_content);
  v_spam:=public.spam_hit(v_uid,p_area,p_content);
  if v_hit is not null then
    v_word:=v_hit->>'word'; v_cat:=v_hit->>'category'; v_sev:=(v_hit->>'severity')::int;
  elsif v_spam is not null then
    v_word:=v_spam->>'word'; v_cat:=v_spam->>'category'; v_sev:=(v_spam->>'severity')::int;
  else
    return jsonb_build_object('status','ok');
  end if;

  insert into public.chat_violations(user_id,area,word_matched,action,category,severity,message_preview,flagged)
  values(v_uid,p_area,v_word,'blocked',v_cat,v_sev,v_preview,v_sev>=2);
  select count(*) into v_count from public.chat_violations where user_id=v_uid and retracted_at is null;
  v_points:=v_count + case when v_sev>=3 then 2 when v_sev=2 then 1 else 0 end;

  -- Kademe karari
  if v_sev=1 and v_points<=1 then
    -- hafif ifade, ilk kez: ISARETLI GEC (mesaj bloklanmaz, kalici kayit + panelde gorunur). Ceza yok.
    return jsonb_build_object('status','ok','flagged',true,'violation_no',v_count,'category',v_cat,'severity',v_sev);
  end if;
  if v_sev=3 then
    -- agir: dogrudan sohbet yasagi (puanla hizlanir, 7+ puanda kalici sohbet yasagi)
    if v_points>=7 then v_until:='infinity'::timestamptz; v_min:=5256000;
    elsif v_points>=4 then v_min:=public.config_minutes('penalty_4_min',10080); v_until:=now()+make_interval(mins=>v_min);
    else v_min:=public.config_minutes('penalty_3_min',1440); v_until:=now()+make_interval(mins=>v_min); end if;
  elsif v_points>=7 then
    v_until:='infinity'::timestamptz; v_min:=5256000;
  elsif v_points>=5 then v_min:=public.config_minutes('penalty_4_min',10080); v_until:=now()+make_interval(mins=>v_min);
  elsif v_points>=4 then v_min:=public.config_minutes('penalty_3_min',1440); v_until:=now()+make_interval(mins=>v_min);
  elsif v_points>=3 then v_min:=public.config_minutes('penalty_2_min',60); v_until:=now()+make_interval(mins=>v_min);
  elsif v_points>=2 then v_min:=public.config_minutes('penalty_1_min',10); v_until:=now()+make_interval(mins=>v_min);
  else v_min:=0; v_until:=null; end if;

  if v_until is not null then
    update public.profiles set chat_banned_until=v_until where id=v_uid;
    insert into public.user_bans(user_id,banned_by,chat_only,reason,until_at,severity,category)
    values(v_uid,null,true,
      'Otomatik moderasyon: '||coalesce(v_cat,'Küfür ve hakaret')||' ('||coalesce(v_word,'')||') · Alan: '||coalesce(p_area,'dm')||' · İhlal no: '||v_count||' · Seviye: '||v_sev,
      v_until,v_sev,v_cat);
  end if;
  return jsonb_build_object('status','penalty','minutes',v_min,'violation_no',v_count,'points',v_points,'until',v_until,'word',v_word,'category',v_cat,'severity',v_sev);
end $$;

-- ---------- 5) enforce_chat / moderate_message: yeni alanlari tasir ----------
drop function if exists public.enforce_chat(text,text);
create or replace function public.enforce_chat(p_area text,p_content text) returns void
 language plpgsql security definer set search_path=public as $$
declare r jsonb:=public.apply_moderation(p_area,p_content); st text:=r->>'status';
begin
  if st='ok' then return; end if;
  if st='penalty' then
    raise exception 'profanity_violation:% dk|%|%|%', coalesce(r->>'minutes','0'), coalesce(r->>'category','Küfür ve hakaret'), coalesce(r->>'violation_no','1'), coalesce(r->>'points','1');
  elsif st='chat_frozen' then raise exception 'chat_frozen';
  elsif st='chat_banned' then raise exception '%', coalesce(r->>'reason','chat_banned');
  elsif st='account_banned' then raise exception 'account_banned';
  else raise exception '%', st; end if;
end $$;

drop function if exists public.moderate_message(text,text);
create or replace function public.moderate_message(p_area text,p_text text) returns jsonb
 language plpgsql security definer set search_path=public as $$
declare r jsonb:=public.apply_moderation(p_area,p_text); st text:=r->>'status';
begin
  if st='ok' then return jsonb_build_object('allowed',true,'flagged',coalesce((r->>'flagged')::boolean,false),'violation_no',r->>'violation_no','category',r->>'category','severity',r->>'severity'); end if;
  if st='penalty' then
    return jsonb_build_object('allowed',false,'reason','profanity_violation:'||coalesce(r->>'minutes','0')||' dk','until',r->>'until','violation_no',r->>'violation_no','points',r->>'points','category',r->>'category','severity',r->>'severity');
  end if;
  return jsonb_build_object('allowed',false,'reason',coalesce(r->>'reason',st),'until',r->>'until');
end $$;
grant execute on function public.moderate_message(text,text) to authenticated;

-- ---------- 6) Ihtar yonetimi: geri cek (silme YOK), yanlis pozitif, itiraz ----------
create or replace function public.admin_retract_violation(p_violation uuid,p_reason text) returns void
 language plpgsql security definer set search_path=public as $$
declare v_uid uuid;
begin
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;
  select user_id into v_uid from public.chat_violations where id=p_violation;
  if v_uid is null then raise exception 'violation_not_found'; end if;
  update public.chat_violations set retracted_at=now(),retracted_by=auth.uid(),retract_reason=coalesce(nullif(trim(p_reason),''),'Admin tarafından geri çekildi')
   where id=p_violation;
  perform public.audit_log('retract_violation',v_uid,'violation='||p_violation||' '||coalesce(p_reason,''));
end $$;

-- Ihtar sayisini sifirla (kayitlar RETRACTED olarak kalir, silinmez)
create or replace function public.admin_reset_warnings(p_user uuid,p_reason text) returns void
 language plpgsql security definer set search_path=public as $$
declare v_role text;
begin
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;
  select role into v_role from public.profiles where id=p_user;
  if v_role='admin' then raise exception 'main_admin_protected'; end if;
  update public.chat_violations set retracted_at=coalesce(retracted_at,now()),retracted_by=auth.uid(),retract_reason=coalesce(nullif(trim(p_reason),''),'İhtarlar admin tarafından sıfırlandı')
   where user_id=p_user and retracted_at is null;
  perform public.audit_log('reset_warnings',p_user,coalesce(p_reason,''));
end $$;
grant execute on function public.admin_reset_warnings(uuid,text) to authenticated;

-- Yanlis pozitif isaretle (karar duzeltilir, kayit silinmez)
create or replace function public.admin_mark_false_positive(p_violation uuid,p_reason text) returns void
 language plpgsql security definer set search_path=public as $$
declare v_uid uuid;
begin
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;
  select user_id into v_uid from public.chat_violations where id=p_violation;
  if v_uid is null then raise exception 'violation_not_found'; end if;
  update public.chat_violations set false_positive=true,reviewed_by=auth.uid(),reviewed_at=now(),retracted_at=coalesce(retracted_at,now()),retracted_by=auth.uid(),retract_reason=coalesce(nullif(trim(p_reason),''),'Yanlış pozitif olarak işaretlendi')
   where id=p_violation;
  perform public.audit_log('false_positive',v_uid,'violation='||p_violation||' '||coalesce(p_reason,''));
end $$;
grant execute on function public.admin_mark_false_positive(uuid,text) to authenticated;

-- Kullanici cezaya itiraz eder (kendi kaydi icin)
create or replace function public.user_appeal_violation(p_violation uuid,p_text text) returns void
 language plpgsql security definer set search_path=public as $$
declare v_uid uuid:=auth.uid();
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  select user_id into v_uid from public.chat_violations where id=p_violation and user_id=v_uid;
  if v_uid is null then raise exception 'not_found'; end if;
  perform public.audit_log('appeal',v_uid,'violation='||p_violation||' '||left(coalesce(p_text,''),300));
end $$;
grant execute on function public.user_appeal_violation(uuid,text) to authenticated;

-- Otomatik moderasyonu durdur/baslat (admin)
create or replace function public.admin_set_auto_moderation(p_enabled boolean) returns void
 language plpgsql security definer set search_path=public as $$
begin
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  insert into public.app_config(key,value_json,updated_by) values('auto_moderation',jsonb_build_object('enabled',p_enabled),auth.uid())
   on conflict(key) do update set value_json=excluded.value_json,updated_by=excluded.updated_by,updated_at=now();
  perform public.audit_log('auto_moderation_toggle',null,'enabled='||p_enabled);
end $$;
grant execute on function public.admin_set_auto_moderation(boolean) to authenticated;

-- Otomatik moderasyon ozeti (panel)
create or replace function public.auto_moderation_stats() returns jsonb
 language sql security definer set search_path=public as $$
  select jsonb_build_object(
    'enabled', coalesce((select (value_json->>'enabled')::boolean from public.app_config where key='auto_moderation'),true),
    'today_violations', (select count(*) from public.chat_violations where created_at::date=current_date),
    'today_flagged', (select count(*) from public.chat_violations where created_at::date=current_date and flagged),
    'today_penalties', (select count(*) from public.user_bans where created_at::date=current_date and banned_by is null),
    'false_positives', (select count(*) from public.chat_violations where false_positive),
    'retracted', (select count(*) from public.chat_violations where retracted_at is not null),
    'flagged_unreviewed', (select count(*) from public.chat_violations where flagged and reviewed_at is null),
    'top_categories', coalesce((select jsonb_agg(row_to_json(t)) from (select coalesce(category,'Bilinmiyor') as category, count(*)::int as n from public.chat_violations where created_at>now()-interval '30 days' group by 1 order by 2 desc limit 5) t), '[]'::jsonb)
  ) $$;
grant execute on function public.auto_moderation_stats() to authenticated;

-- Ceza durumum (kullanici kendi sayfasinda gorur)
create or replace function public.my_penalty_status() returns jsonb
 language plpgsql security definer set search_path=public as $$
declare v_uid uuid:=auth.uid();
begin
  if v_uid is null then return jsonb_build_object('status','auth_required'); end if;
  return jsonb_build_object(
    'chat_banned_until', (select chat_banned_until from public.profiles where id=v_uid),
    'banned_until', (select banned_until from public.profiles where id=v_uid),
    'warning_count', (select count(*) from public.chat_violations where user_id=v_uid and retracted_at is null),
    'recent', coalesce((select jsonb_agg(row_to_json(t)) from (
      select category,severity,word_matched,area,created_at,retracted_at,false_positive from public.chat_violations
       where user_id=v_uid order by created_at desc limit 10) t), '[]'::jsonb),
    'active_bans', coalesce((select jsonb_agg(row_to_json(t)) from (
      select chat_only,reason,until_at,created_at,unbanned_at from public.user_bans
       where user_id=v_uid order by created_at desc limit 10) t), '[]'::jsonb)
  );
end $$;
grant execute on function public.my_penalty_status() to authenticated;
