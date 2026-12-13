-- ============================================================
-- YKS ARENA fix28 — OTOMATIK MODERASYON HATA DUZELTMESI
-- 1) Durdur/Baslat: tek merkezden okunan mod (enforce/ shadow/ off).
--    apply_moderation her cagrida app_config'ten modu okur: cache yok,
--    tum mekanizmalar (trigger'lar, moderate_message, send_room_message,
--    send_dm_secure) ayni fonksiyondan gecer.
--      enforce = tespit + kayit + kademeli ceza
--      shadow  = tespit + kayit (flagged), CEZA YOK, mesaj gecer
--      off     = hicbir sey (kayit da yok); mevcut manuel yasaklar yine denetlenir
-- 2) Hafif ifadeler (mal/salak/aptal...) ASLA dogrudan ceza vermez:
--    sadece flagged kayit; puan/kademe sayacina GOLMEZ. Ceza puanlari
--    yalnizca seviye>=2 (agir kufur/taciz/tehdit/cinsel/spam) kayitlarindan hesaplanir.
-- 3) banned_word_hit2: normalize metin ASCII'ye cevrildigi icin tehdit/cinsel
--    listelerindeki Turkce karakterli kaliblar eslesmiyordu; ASCII karsiliklari eklendi.
-- Yeni tablo yok. Mevcut kayitlar/banlar korunur.
-- ============================================================

-- ---------- Mod yardimcisi (tek kaynak) ----------
create or replace function public.auto_mod_mode() returns text
 language plpgsql stable security definer set search_path=public as $$
declare v jsonb;
begin
  select value_json into v from public.app_config where key='auto_moderation';
  if v is null then return 'enforce'; end if;
  if coalesce(v->>'mode','') <> '' then return v->>'mode'; end if;
  if coalesce(v->>'shadow', 'false')::boolean then return 'shadow'; end if;
  if coalesce((v->>'enabled')::boolean, true) = false then return 'off'; end if;
  return 'enforce';
end $$;
grant execute on function public.auto_mod_mode() to authenticated;

-- ---------- Tespit: ASCII kalipciklar + ayni kategoriler ----------
create or replace function public.banned_word_hit2(p_text text)
returns jsonb language plpgsql immutable set search_path=public as $$
declare v_norm text:=public.norm_text(p_text);
        v_join text:=replace(public.norm_text(p_text),' ','');
        v_tok text; v_tokc text;
  v_heavy text[]:=array['amk','aq','sik','siktir','orospu','fahise','kaltak','gavat','pezevenk','ibne','oc','got','sikerim','yarrak','yarak','amcik','amina','pic','surtuk','surttuk','kahpe','amq','siker','sikiyim','sikim','amanakoyim','anakodum','anamna','godos','pust','dalyarak','yavsak','kasar','amc','sikik','sikis','orospucocugu','anan','sikti','sikeyim','sikicem','yavsak','got','amcik','orospu','kancik','amc'];
  v_light text[]:=array['mal','salak','aptal','gerzek','beyinsiz','densiz','terbiyesiz','ahlaksiz','namussuz','haysiyetsiz','serefsiz','beceriksiz','tembel','yumusek','korkak','ezik','pasakli'];
  v_threat text[]:=array['oldur','oldurmek','seni bulacagim','bulurum seni','bulacagim seni','adresi','adresini','evini biliyorum','yakarim','keserim','bogarim','doverim','satarim','tehdit','sikicem seni','sikecem','goreceksin sen','intikam','ailemeni','aileni','yerini biliyorum','okulunu biliyorum','sinifini biliyorum'];
  v_sexual text[]:=array['nude','fotografini','ciplak','seks','cinsel','goster bana','goster bakalim','kivrak','kalcan','porno','cinsel organ','sikis','sikmek istiyorum','seviselim','seni sikmek','fotin','fotoni'];
  v_hit text:=null; v_cat text:=null; v_sev int:=0; v_targeted boolean:=false;
begin
  if v_norm='' then return null; end if;
  if v_norm ~ '(^| )(sen|senin|sana) ' then v_targeted:=true; end if;
  foreach v_tok in array string_to_array(v_norm,' ') loop
    v_tokc:=regexp_replace(v_tok,'(.)\1+','\1','g');
    if v_tok = any(v_heavy) or (length(v_tok)>=4 and v_tokc = any(v_heavy)) then
      if v_sev<2 then v_sev:=2; v_cat:='Küfür ve hakaret'; v_hit:=v_tok; end if;
    elsif v_tok = any(v_light) then
      if v_sev<1 then v_sev:=1; v_cat:='Hakaret (hafif)'; v_hit:=v_tok; end if;
    end if;
  end loop;
  if exists(select 1 from unnest(v_threat) t where v_norm like '%'||t||'%' or v_join like '%'||t||'%') then
    v_sev:=3; v_cat:='Tehdit / hedef gösterme'; if v_hit is null then v_hit:='tehdit'; end if;
  elsif exists(select 1 from unnest(v_sexual) t where v_norm like '%'||t||'%') then
    if v_sev<3 then v_sev:=3; v_cat:='Cinsel taciz / rahatsız edici içerik'; end if;
    if v_hit is null then v_hit:='cinsel'; end if;
  end if;
  if v_sev=0 and v_join = any(v_heavy) then v_sev:=2; v_cat:='Küfür ve hakaret'; v_hit:=v_join; end if;
  if v_sev=1 and v_targeted then v_sev:=2; v_cat:='Hakaret ve taciz'; end if;
  if v_sev=0 then return null; end if;
  return jsonb_build_object('word',v_hit,'category',v_cat,'severity',v_sev,'targeted',v_targeted);
end $$;
grant execute on function public.banned_word_hit2(text) to authenticated;

-- ---------- apply_moderation (fix28): mod + hafif kelime asla ceza vermez ----------
create or replace function public.apply_moderation(p_area text,p_content text) returns jsonb
 language plpgsql security definer set search_path=public as $$
declare v_uid uuid:=auth.uid(); v_role text; v_frozen boolean; v_chat_until timestamptz; v_ban_until timestamptz;
        v_hit jsonb; v_spam jsonb; v_word text; v_cat text; v_sev int:=0;
        v_mode text; v_cnt int; v_prior int; v_min int:=0; v_until timestamptz;
        v_preview text:=left(coalesce(p_content,''),120);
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

  v_mode:=public.auto_mod_mode();
  if v_mode='off' then return jsonb_build_object('status','ok','mode','off'); end if;

  v_hit:=public.banned_word_hit2(p_content);
  v_spam:=public.spam_hit(v_uid,p_area,p_content);
  if v_hit is not null then
    v_word:=v_hit->>'word'; v_cat:=v_hit->>'category'; v_sev:=(v_hit->>'severity')::int;
  elsif v_spam is not null then
    v_word:=v_spam->>'word'; v_cat:=v_spam->>'category'; v_sev:=(v_spam->>'severity')::int;
  else
    return jsonb_build_object('status','ok','mode',v_mode);
  end if;

  -- HAFIF (seviye 1): asla ceza yok, kademe sayacina girmez; sadece inceleme kaydi.
  if v_sev<=1 then
    insert into public.chat_violations(user_id,area,word_matched,action,category,severity,message_preview,flagged)
    values(v_uid,p_area,v_word,case when v_mode='shadow' then 'shadow' else 'flagged' end,v_cat,1,v_preview,true);
    return jsonb_build_object('status','ok','flagged',true,'mode',v_mode,'category',v_cat,'severity',1);
  end if;

  -- GOLGE MOD: kayit tut, ceza uygulama, mesaj gecsin.
  if v_mode='shadow' then
    insert into public.chat_violations(user_id,area,word_matched,action,category,severity,message_preview,flagged)
    values(v_uid,p_area,v_word,'shadow',v_cat,v_sev,v_preview,true);
    return jsonb_build_object('status','ok','flagged',true,'mode','shadow','category',v_cat,'severity',v_sev);
  end if;

  -- ENFORCE: onceki SERI ihlal sayisi (hafifler haric, geri cekilenler haric)
  select count(*) into v_prior from public.chat_violations
   where user_id=v_uid and retracted_at is null and coalesce(severity,2)>=2 and coalesce(action,'blocked')<>'shadow';
  insert into public.chat_violations(user_id,area,word_matched,action,category,severity,message_preview,flagged)
  values(v_uid,p_area,v_word,'blocked',v_cat,v_sev,v_preview,true);
  v_cnt:=v_prior+1;

  if v_sev>=3 then
    if v_prior>=2 then v_until:='infinity'::timestamptz; v_min:=5256000;
    elsif v_prior=1 then v_min:=public.config_minutes('penalty_4_min',10080); v_until:=now()+make_interval(mins=>v_min);
    else v_min:=public.config_minutes('penalty_3_min',1440); v_until:=now()+make_interval(mins=>v_min); end if;
  else
    if v_prior=0 then v_min:=public.config_minutes('penalty_1_min',10); v_until:=now()+make_interval(mins=>v_min);
    elsif v_prior=1 then v_min:=public.config_minutes('penalty_2_min',60); v_until:=now()+make_interval(mins=>v_min);
    elsif v_prior=2 then v_min:=public.config_minutes('penalty_3_min',1440); v_until:=now()+make_interval(mins=>v_min);
    elsif v_prior=3 then v_min:=public.config_minutes('penalty_4_min',10080); v_until:=now()+make_interval(mins=>v_min);
    else v_until:='infinity'::timestamptz; v_min:=5256000; end if;
  end if;

  update public.profiles set chat_banned_until=v_until where id=v_uid;
  insert into public.user_bans(user_id,banned_by,chat_only,reason,until_at,severity,category)
  values(v_uid,null,true,
    'Otomatik moderasyon: '||coalesce(v_cat,'Küfür ve hakaret')||' ('||coalesce(v_word,'')||') · Alan: '||coalesce(p_area,'dm')||' · Ciddi ihlal no: '||v_cnt||' · Seviye: '||v_sev,
    v_until,v_sev,v_cat);
  return jsonb_build_object('status','penalty','minutes',v_min,'violation_no',v_cnt,'until',v_until,'word',v_word,'category',v_cat,'severity',v_sev,'mode','enforce');
end $$;

-- enforce_chat / moderate_message ayni imzalarla korunur (mod bilgisi tasir)
drop function if exists public.enforce_chat(text,text);
create or replace function public.enforce_chat(p_area text,p_content text) returns void
 language plpgsql security definer set search_path=public as $$
declare r jsonb:=public.apply_moderation(p_area,p_content); st text:=r->>'status';
begin
  if st='ok' then return; end if;
  if st='penalty' then
    raise exception 'profanity_violation:% dk|%|%|%', coalesce(r->>'minutes','0'), coalesce(r->>'category','Küfür ve hakaret'), coalesce(r->>'violation_no','1'), coalesce(r->>'violation_no','1');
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
  if st='ok' then return jsonb_build_object('allowed',true,'flagged',coalesce((r->>'flagged')::boolean,false),'mode',coalesce(r->>'mode','enforce'),'violation_no',r->>'violation_no','category',r->>'category','severity',r->>'severity'); end if;
  if st='penalty' then
    return jsonb_build_object('allowed',false,'reason','profanity_violation:'||coalesce(r->>'minutes','0')||' dk','until',r->>'until','violation_no',r->>'violation_no','category',r->>'category','severity',r->>'severity','mode','enforce');
  end if;
  return jsonb_build_object('allowed',false,'reason',coalesce(r->>'reason',st),'until',r->>'until');
end $$;
grant execute on function public.moderate_message(text,text) to authenticated;
grant execute on function public.enforce_chat(text,text) to authenticated;

-- ---------- Mod ayari RPC (2 parametreli; eski 1 parametreli kaldirilir) ----------
drop function if exists public.admin_set_auto_moderation(boolean);
create or replace function public.admin_set_auto_moderation(p_enabled boolean, p_shadow boolean default false) returns void
 language plpgsql security definer set search_path=public as $$
declare v_mode text:=case when p_shadow then 'shadow' when coalesce(p_enabled,true) then 'enforce' else 'off' end;
begin
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  insert into public.app_config(key,value_json,updated_by)
  values('auto_moderation',jsonb_build_object('enabled',v_mode<>'off','shadow',v_mode='shadow','mode',v_mode),auth.uid())
   on conflict(key) do update set value_json=excluded.value_json,updated_by=excluded.updated_by,updated_at=now();
  perform public.audit_log('auto_moderation_toggle',null,'mode='||v_mode);
end $$;
grant execute on function public.admin_set_auto_moderation(boolean,boolean) to authenticated;

-- ---------- Stats: mode alani ----------
create or replace function public.auto_moderation_stats() returns jsonb
 language sql security definer set search_path=public as $$
  select jsonb_build_object(
    'enabled', public.auto_mod_mode()='enforce',
    'mode', public.auto_mod_mode(),
    'today_violations', (select count(*) from public.chat_violations where created_at::date=current_date),
    'today_flagged', (select count(*) from public.chat_violations where created_at::date=current_date and flagged),
    'today_penalties', (select count(*) from public.user_bans where created_at::date=current_date and banned_by is null),
    'false_positives', (select count(*) from public.chat_violations where false_positive),
    'retracted', (select count(*) from public.chat_violations where retracted_at is not null),
    'flagged_unreviewed', (select count(*) from public.chat_violations where flagged and reviewed_at is null),
    'top_categories', coalesce((select jsonb_agg(row_to_json(t)) from (select coalesce(category,'Bilinmiyor') as category, count(*)::int as n from public.chat_violations where created_at>now()-interval '30 days' group by 1 order by 2 desc limit 5) t), '[]'::jsonb)
  ) $$;
grant execute on function public.auto_moderation_stats() to authenticated;
