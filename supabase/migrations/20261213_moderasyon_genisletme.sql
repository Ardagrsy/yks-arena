-- YKS ARENA 7.1 moderasyon genisletme: daha guclu kufur/hakaret tespiti + bildirim tercihi
-- Mevcut apply_moderation / ceza kademeleri / RLS AYNEN korunur; sadece banned_word_hit guclenir.
-- normalize: norm_text zaten rakam/sembol cevirimi (0->o,1->i,4->a,7->t...) + aksan duzeltme yapar.
-- Bu guncelleme: (1) harf tekrarlarini indirgeme (aammiinnk -> amink karsilastirmasi icin temel),
-- (2) bosluklu/birlesik yazimda kume ici arama, (3) daha genis kufur/hakaretader-listesi.

create or replace function public.norm_text_compact(p text) returns text language plpgsql immutable as $$
declare v text:=public.norm_text(p);
begin
  v:=regexp_replace(v,'[\s]+','','g');
  -- tekrarli harfleri teke indir (aaa -> a, ssik -> sik karsilastirmasini kolaylastirir)
  v:=regexp_replace(v,'(.)\1+','\1','g');
  return v;
end $$;

create or replace function public.banned_word_hit(p_text text) returns text language plpgsql immutable as $$
declare v_norm text:=public.norm_text(p_text);
        v_compact text:=public.norm_text_compact(p_text);
        v_tok text; v_tokc text;
  v_bad text[]:=array['amk','aq','sik','siktir','orospu','fahise','kaltak','gavat','pezevenk','ibne','oç','göt','sikerim','yarrak','yarak','amcik','amcık','amına','amina','piç','pic','sürtük','surtuk','kahpe','allahsız','kitapsız','aptall','gerzek','salak','beyinsiz','haysiyetsiz','serefsiz','şerefsiz','terbiyesiz',
    'amq','siker','sikiyim','sikim','amanakoyim','anakodum','anamına','anani','ananı','sürtük','orospu','fahişe','kahpe','godoş','godos','mal','salak','escort','eskişehir','sürtük','pezevenk','puşt','pust','dalyarak','yarrağım','sıçayım','bok','boktan','namussuz','ahlaksız','densiz','terbiyesiz','yavşak','yavsak','serefsiz','haysiyetsiz','kaltak','sürtük','kaşar','kasar','orospu','fahise','sürtük','got','göt','oç','oc','amk','aq','piç','pic','amc','amkçocuk','amkcocugu','ananıskm'];
begin
  if v_norm='' then return null; end if;
  foreach v_tok in array string_to_array(v_norm,' ') loop
    if v_tok = any(v_bad) then return v_tok; end if;
    v_tokc:=regexp_replace(v_tok,'(.)\1+','\1','g');
    if length(v_tok)>=4 and v_tokc = any(v_bad) then return v_tok; end if;
    if length(v_tok)>=6 then
      -- ekli yazimlar: siktirgit, amkoyim gibi kok+ek
      if exists(select 1 from unnest(v_bad) b where length(b)>=4 and v_tok like b||'%') then return v_tok; end if;
    end if;
  end loop;
  -- bosluklarla harf harf / birlesik yazim: "s i k t i r", "a m k" -> compact icinde tam eslesme
  if v_compact = any(v_bad) then return v_compact; end if;
  if exists(select 1 from unnest(v_bad) b where length(b)>=4 and v_compact like '%'||b||'%') then
    return (select b from unnest(v_bad) b where length(b)>=4 and v_compact like '%'||b||'%' order by length(b) desc limit 1);
  end if;
  return null;
end $$;

-- Bildirim tercihlerine sinif duyurulari (var olan prefs tablosuna sutun ekler; veri silmez)
alter table public.notification_prefs add column if not exists room_announcement boolean not null default true;
