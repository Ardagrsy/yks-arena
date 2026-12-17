-- YKS ARENA fix27: Sinif sohbeti "Yetkin yok" duzeltmesi + send_room_message moderasyon baglantisi.
-- Kok neden 1: banned_word_hit2'deki cift tirnak ('"seni bulacagim"') PostgreSQL'de kolon adi saniliyordu
--   -> her moderate_message cagrisi 42703 hatasi veriyordu. Bu fix, duzeltilmis tespit fonksiyonunu yeniden tanimlar.
-- Kok neden 2: send_room_message RPC'sine authenticated EXECUTE yetkisi eksikti; dogrudan INSERT de
--   tabloda insert politikasi olmadigi icin RLS'e takiliyordu. RPC'ye yetki + moderasyon baglaniyor.
-- Yeni tablo yok. Mesaj yine yalnizca uyelere acik (is_room_member), moderasyon yine sunucu tarafinda.

-- ---------- 1) Duzeltilmis tespit (cift tirnak hatasi giderildi) ----------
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

-- ---------- 2) Sinif mesaji RPC: moderasyon + yetki ----------
create or replace function public.send_room_message(p_room uuid, p_content text)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid; v_txt text := trim(coalesce(p_content,''));
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_room_member(p_room) then raise exception 'not_member'; end if;
  if char_length(v_txt) < 1 or char_length(v_txt) > 2000 then raise exception 'invalid_content'; end if;
  perform public.enforce_chat('room', v_txt);
  insert into public.study_room_messages(room_id, sender_id, content) values (p_room, auth.uid(), v_txt)
  returning id into v_id;
  return v_id;
end $$;
grant execute on function public.send_room_message(uuid,text) to authenticated;
grant execute on function public.is_room_member(uuid) to authenticated;

-- ---------- 3) Tablo yetkileri (RLS politikalarina ek olarak gerekli) ----------
grant select, insert on public.study_room_messages to authenticated;
grant select, insert, update, delete on public.study_room_members to authenticated;
grant select, insert, update, delete on public.study_rooms to authenticated;
