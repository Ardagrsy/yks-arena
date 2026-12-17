-- ============================================================
-- YKS ARENA fix29 — BAN NEDENI + KALICI IHLAL KAYDI + GOLGE SIMULASYONU
-- 1) chat_violations'a: violation_id (baglanti), simulated_minutes (golge sim), penalty_applied (ceza dakikasi)
--    Banlar artik ihlal kaydina baglidir (violation_id); "smk" ornegi gibi kok neden panelde gorunur.
-- 2) Golge modu: gercek cezayla ayni kademe hesabi simulate edilir, simulated_minutes'a yazilir; ceza UYGULANMAZ.
-- 3) Seviye ayari: admin_set_warning_level(user,level,reason) — hedef seviyeden fazlayi retract eder,
--    eksigini sistem kaydi (seviye1 flagged) acar; banlara DOKUNMAZ. Kayitlar silinmez.
-- Yeni tablo yok.
-- ============================================================

alter table public.chat_violations add column if not exists sim_minutes int;
alter table public.chat_violations add column if not exists penalty_minutes int;
alter table public.chat_violations add column if not exists level_no int;
alter table public.user_bans add column if not exists violation_id uuid;
alter table public.user_bans add column if not exists word_matched text;
alter table public.user_bans add column if not exists message_preview text;

-- ---------- apply_moderation (fix29): ihlal->ban baglantisi + golge sim ----------
create or replace function public.apply_moderation(p_area text,p_content text) returns jsonb
 language plpgsql security definer set search_path=public as $$
declare v_uid uuid:=auth.uid(); v_role text; v_frozen boolean; v_chat_until timestamptz; v_ban_until timestamptz;
        v_hit jsonb; v_spam jsonb; v_word text; v_cat text; v_sev int:=0;
        v_mode text; v_cnt int; v_prior int; v_min int:=0; v_until timestamptz; v_vid uuid;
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

  select count(*) into v_prior from public.chat_violations
   where user_id=v_uid and retracted_at is null and coalesce(severity,2)>=2 and coalesce(action,'blocked')<>'shadow';
  v_cnt:=v_prior+1;

  -- Kademe simulemesi (golge de ayni hesabi kullanir)
  if v_sev>=3 then
    if v_prior>=2 then v_min:=5256000;
    elsif v_prior=1 then v_min:=public.config_minutes('penalty_4_min',10080);
    else v_min:=public.config_minutes('penalty_3_min',1440); end if;
  elsif v_sev=2 then
    case v_prior
      when 0 then v_min:=public.config_minutes('penalty_1_min',10);
      when 1 then v_min:=public.config_minutes('penalty_2_min',60);
      when 2 then v_min:=public.config_minutes('penalty_3_min',1440);
      when 3 then v_min:=public.config_minutes('penalty_4_min',10080);
      else v_min:=5256000; end case;
  else v_min:=0; end if;

  if v_sev<=1 then
    insert into public.chat_violations(user_id,area,word_matched,action,category,severity,message_preview,flagged,level_no,sim_minutes,penalty_minutes)
    values(v_uid,p_area,v_word,case when v_mode='shadow' then 'shadow' else 'flagged' end,v_cat,1,v_preview,true,null,0,0);
    return jsonb_build_object('status','ok','flagged',true,'mode',v_mode,'category',v_cat,'severity',1);
  end if;

  -- IHLAL KAYDI ONCE (ceza ancak kayit basariliysa uygulanir)
  insert into public.chat_violations(user_id,area,word_matched,action,category,severity,message_preview,flagged,level_no,sim_minutes,penalty_minutes)
  values(v_uid,p_area,v_word,case when v_mode='shadow' then 'shadow' else 'blocked' end,v_cat,v_sev,v_preview,true,v_cnt,
         case when v_mode='shadow' then v_min else null end,
         case when v_mode='shadow' then null else v_min end)
  returning id into v_vid;

  if v_mode='shadow' then
    return jsonb_build_object('status','ok','flagged',true,'mode','shadow','violation_id',v_vid,
      'sim_minutes',v_min,'category',v_cat,'severity',v_sev,'level_no',v_cnt);
  end if;

  v_until:=case when v_min>=5256000 then 'infinity'::timestamptz else now()+make_interval(mins=>v_min) end;
  update public.profiles set chat_banned_until=v_until where id=v_uid;
  insert into public.user_bans(user_id,banned_by,chat_only,reason,until_at,severity,category,violation_id,word_matched,message_preview)
  values(v_uid,null,true,
    'Otomatik moderasyon: '||coalesce(v_cat,'Küfür ve hakaret')||' ('||coalesce(v_word,'')||') — mesaj: "'||v_preview||'" · Alan: '||coalesce(p_area,'dm')||' · Ciddi ihlal no: '||v_cnt||' · Seviye: '||v_sev,
    v_until,v_sev,v_cat,v_vid,v_word,v_preview);
  return jsonb_build_object('status','penalty','minutes',v_min,'violation_no',v_cnt,'violation_id',v_vid,'until',v_until,'word',v_word,'category',v_cat,'severity',v_sev,'mode','enforce');
end $$;

-- ---------- Ihtar seviyesi ayari (artir/azalt/sifirla; kayit silinmez) ----------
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
    -- fazlayi en yenilerden baslayarak geri cek (kayit kalir, isaretlenir)
    update public.chat_violations set retracted_at=now(),retracted_by=auth.uid(),
      retract_reason=coalesce(nullif(trim(p_reason),''),'Admin ihlal seviyesini düşürdü')
     where id in (select id from public.chat_violations
       where user_id=p_user and retracted_at is null and coalesce(severity,2)>=2 and coalesce(action,'blocked')<>'shadow'
       order by created_at desc limit (v_active-v_level));
  elsif v_level > v_active then
    -- eksigi admin seviyesi kaydiyla tamamla (seviye 1 hafif isaret; ceza yok)
    for v_i in 1..(v_level-v_active) loop
      insert into public.chat_violations(user_id,area,word_matched,action,category,severity,message_preview,flagged,level_no)
      values(p_user,'admin','seviye-ayari','admin_level','Admin ihlal seviyesi ayarı',1,'','false',null);
    end loop;
  end if;
  perform public.audit_log('warning_level',p_user,'level='||v_level||' '||coalesce(p_reason,''));
end $$;
grant execute on function public.admin_set_warning_level(uuid,int,text) to authenticated;

-- ---------- Ceza bilgisini ihlal detayiyla birlikte dondur (panel tek sorgu) ----------
create or replace function public.admin_violation_detail(p_user uuid) returns jsonb
 language plpgsql security definer set search_path=public as $$
declare v_uid uuid:=auth.uid();
begin
  if auth.uid() is null then return jsonb_build_object('status','auth_required'); end if;
  return jsonb_build_object(
    'level', (select count(*) from public.chat_violations where user_id=p_user and retracted_at is null and coalesce(severity,2)>=2 and coalesce(action,'blocked')<>'shadow'),
    'total', (select count(*) from public.chat_violations where user_id=p_user),
    'shadow_total', (select count(*) from public.chat_violations where user_id=p_user and action='shadow'),
    'recent', coalesce((select jsonb_agg(row_to_json(t) order by t.created_at desc) from (
      select * from public.chat_violations where user_id=p_user order by created_at desc limit 20) t), '[]'::jsonb)
  );
end $$;
grant execute on function public.admin_violation_detail(uuid) to authenticated;
