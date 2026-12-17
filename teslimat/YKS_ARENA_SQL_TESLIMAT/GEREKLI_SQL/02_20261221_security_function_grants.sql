-- ============================================================
-- YKS ARENA — GÜVENLİK SERTLEŞTİRME: PUBLIC/anon FONKSİYON YETKİLERİ + audit_log + ödeme RPC'si
-- Dosya: supabase/migrations/20261221_security_function_grants.sql
--
-- NEDEN GEREKLİ
--   * PostgreSQL'de yeni oluşturulan her fonksiyon varsayılan olarak PUBLIC'e açıktır
--     (Supabase varsayılan yetkileri ayrıca anon/authenticated/service_role'a EXECUTE verir).
--     Bu yüzden dosyasında açık "revoke ... from public" satırı olmayan fonksiyonlar,
--     index.html içinde herkese açık olan anon anahtarıyla /rest/v1/rpc/... üzerinden
--     çağrılabilir.
--
-- ACİL DÜZELTME (kritik)
--   * public.coin_credit_verified_payment(uuid,bigint,text): hiçbir revoke/grant satırı yoktu.
--     Gövdesindeki "current_user in ('postgres','service_role','supabase_admin')" kontrolü
--     SECURITY DEFINER içinde HER ZAMAN doğrudur; çünkü current_user çağıran rol değil,
--     fonksiyonun sahibi olan postgres'tir. Sonuç: anon anahtarına sahip herkes istediği
--     kullanıcıya istediği kadar coin yazabilirdi (p_ref serbest olduğu için sınırsız).
--     Bu migration fonksiyonu public/anon/authenticated'dan REVOKE eder; yalnız
--     service_role / postgres (ödeme webhook'u) çağırabilir.
--
-- audit_log
--   * public.audit_log(text,uuid,text) herkese açıktı: anon dâhil herkes admin_audit_log'a
--     satır ekleyebiliyordu (sahte kayıt / tablo şişirme). İstemci bu RPC'yi hiç çağırmıyor
--     (index.html içinde çağrısı yok); çağıran 35 fonksiyonun tamamı SECURITY DEFINER'dır ve
--     sahip (postgres) yetkisiyle çalıştığı için EXECUTE geri alınmasından etkilenmez.
--     Bu yüzden authenticated'dan da kapatılır.
--
-- DİĞER KAPATILANLAR
--   * public.enforce_chat(text,text): yalnız general_chat_send içinden çağrılır (istemci çağırmaz).
--   * trg_* / guard_* tetikleyici fonksiyonları: istemciden çağrılamaz (tetikleyiciler çalışma
--     anında EXECUTE yetkisi istemez; yetki yalnız CREATE TRIGGER sırasında aranır).
--
-- YAKLAŞIM (geriye uyumlu)
--   1) Önce "şu an authenticated'ın çalıştırabildiği fonksiyonlar" canlı yetkilerden okunur.
--   2) public şemasındaki tüm fonksiyonlarda PUBLIC ve anon EXECUTE kapatılır.
--   3) 1. adımdaki fonksiyonlar authenticated'a AYNEN iade edilir -> oturum açmış kullanıcı için
--      hiçbir yetki kaybı olmaz (RLS politikalarının çağırdığı is_staff_auth / is_admin_auth /
--      is_room_member gibi fonksiyonlar dâhil).
--   4) Sunucu içi / ayrıcalıklı fonksiyonlar authenticated'dan da kapatılır.
--   5) Sonuç doğrulanır; koşullar sağlanmazsa migration hata verir (sessiz geçmez).
--
-- DOKUNULMAYANLAR
--   * Hiçbir tablo/veri değişmez, hiçbir fonksiyon gövdesi değişmez, hiçbir kullanıcı verisi
--     silinmez/yazılmaz. Yalnız EXECUTE yetkileri (GRANT/REVOKE) ve SQL editöründe (postgres)
--     oluşturulacak YENİ fonksiyonlar için varsayılan yetkiler düzenlenir.
--
-- ÖN KOŞUL: yok (mevcut tüm migration'lardan sonra çalıştırılabilir; 20261217–20261220 dâhil
--   hiçbirine bağımlı değildir, onların yetkilerini bozmaz).
-- IDEMPOTENT: Tekrar çalıştırılabilir.
-- ============================================================

-- 0) ÖN KONTROL
do $$
begin
  if to_regrole('authenticated') is null or to_regrole('anon') is null then
    raise exception 'guvenlik on kontrol: authenticated/anon rolleri bulunamadi (Supabase projesinde calistirin)';
  end if;
end $$;

-- 1) TÜM public FONKSİYONLARI: PUBLIC + anon EXECUTE kapat, authenticated yetkisini AYNEN koru
do $$
declare
  r record;
  v_sig text;
  v_auth_sigs text[] := array[]::text[];
  v_total int := 0;
begin
  -- 1a) Anlık görüntü: şu an authenticated'ın çalıştırabildiği fonksiyonlar (revoke'dan ÖNCE)
  for r in
    select p.oid,
           format('%I.%I(%s)', n.nspname, p.proname, pg_get_function_identity_arguments(p.oid)) as sig
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public'
       and p.prokind = 'f'
       and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
  loop
    v_total := v_total + 1;
    if has_function_privilege('authenticated', r.oid, 'EXECUTE') then
      v_auth_sigs := array_append(v_auth_sigs, r.sig);
    end if;
  end loop;

  -- 1b) PUBLIC ve anon için EXECUTE kapatılır (extension'a ait fonksiyonlar hariç)
  for r in
    select format('%I.%I(%s)', n.nspname, p.proname, pg_get_function_identity_arguments(p.oid)) as sig
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public'
       and p.prokind = 'f'
       and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
  loop
    execute format('revoke execute on function %s from public, anon', r.sig);
  end loop;

  -- 1c) Girişli kullanıcının önceden çalıştırabildiği fonksiyonlar aynen iade edilir
  foreach v_sig in array v_auth_sigs loop
    execute format('grant execute on function %s to authenticated', v_sig);
  end loop;

  -- 2) YALNIZ SUNUCU İÇİ / AYRICALIKLI FONKSİYONLAR: authenticated'dan da kapatılır
  if to_regprocedure('public.audit_log(text,uuid,text)') is not null then
    execute 'revoke execute on function public.audit_log(text,uuid,text) from public, anon, authenticated';
  end if;

  if to_regprocedure('public.coin_credit_verified_payment(uuid,bigint,text)') is not null then
    execute 'revoke execute on function public.coin_credit_verified_payment(uuid,bigint,text) from public, anon, authenticated';
    if to_regrole('service_role') is not null then
      execute 'grant execute on function public.coin_credit_verified_payment(uuid,bigint,text) to service_role';
    end if;
  end if;

  if to_regprocedure('public.enforce_chat(text,text)') is not null then
    execute 'revoke execute on function public.enforce_chat(text,text) from public, anon, authenticated';
  end if;

  -- Tetikleyici fonksiyonları (trg_ / guard_): istemciden çağrılamaz
  for r in
    select format('%I.%I(%s)', n.nspname, p.proname, pg_get_function_identity_arguments(p.oid)) as sig
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public'
       and p.prokind = 'f'
       and (p.proname like 'trg\_%' escape '\' or p.proname like 'guard\_%' escape '\')
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', r.sig);
  end loop;

  -- 3) DOĞRULAMA: koşullar sağlanmazsa migration hata verir (sessiz geçmez)
  if exists (
    select 1
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public'
       and p.prokind = 'f'
       and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
       and has_function_privilege('anon', p.oid, 'EXECUTE')
  ) then
    raise exception 'guvenlik dogrulama: anon hala en az bir public fonksiyonunu calistirabiliyor';
  end if;

  if to_regprocedure('public.audit_log(text,uuid,text)') is not null
     and has_function_privilege('authenticated', to_regprocedure('public.audit_log(text,uuid,text)')::oid, 'EXECUTE') then
    raise exception 'guvenlik dogrulama: audit_log hala authenticated tarafindan cagrilabiliyor';
  end if;

  if to_regprocedure('public.coin_credit_verified_payment(uuid,bigint,text)') is not null
     and (has_function_privilege('authenticated', to_regprocedure('public.coin_credit_verified_payment(uuid,bigint,text)')::oid, 'EXECUTE')
          or has_function_privilege('anon', to_regprocedure('public.coin_credit_verified_payment(uuid,bigint,text)')::oid, 'EXECUTE')) then
    raise exception 'guvenlik dogrulama: coin_credit_verified_payment hala istemci rollerine acik';
  end if;

  raise notice 'guvenlik: % public fonksiyonu tarandi; authenticated icin % fonksiyon yetkisi korundu', v_total, cardinality(v_auth_sigs);
end $$;

-- 4) YENİ FONKSİYONLAR İÇİN VARSAYILAN YETKİLER (bu migration'ı çalıştıran rol = postgres adına)
--    SQL editöründe oluşturulacak yeni fonksiyonlar PUBLIC/anon EXECUTE almasın;
--    authenticated (ve varsa service_role) alsın.
do $$
begin
  if to_regrole('authenticated') is not null and to_regrole('anon') is not null then
    execute 'alter default privileges in schema public revoke execute on functions from public';
    execute 'alter default privileges in schema public revoke execute on functions from anon';
    execute 'alter default privileges in schema public grant execute on functions to authenticated';
    if to_regrole('service_role') is not null then
      execute 'alter default privileges in schema public grant execute on functions to service_role';
    end if;
  end if;
end $$;
