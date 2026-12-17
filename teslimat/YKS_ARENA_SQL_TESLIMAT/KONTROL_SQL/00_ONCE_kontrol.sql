-- ============================================================
-- YKS ARENA — TESLİM ÖNCESİ SALT OKUNUR KONTROL
-- Dosya: KONTROL_SQL/00_ONCE_kontrol.sql
--
-- BU DOSYA HİÇBİR ŞEYİ DEĞİŞTİRMEZ: yalnızca SELECT çalıştırır; tablo/veri/fonksiyon
-- oluşturmaz, silmez, güncellemez. Supabase SQL editöründe bir kez çalıştırıp
-- çıkan tek satırlık sonuca göre hangi dosyayı çalıştıracağınızı belirleyin.
-- Açıklamalar CALISTIRMA_SIRASI.md dosyasındadır.
-- ============================================================

select
  to_regclass('public.general_chat_messages') is not null                       as m17_tablo,
  exists (
    select 1 from pg_attribute
     where attrelid = to_regclass('public.general_chat_messages')
       and attname = 'deleted_at' and not attisdropped
  )                                                                             as m18_yumusak_silme,
  to_regclass('public.general_chat_presence') is not null                       as m19_presence,
  coalesce((
    select p.prosrc like '%70 seconds%'
      from pg_proc p
     where p.oid = to_regprocedure('public.general_chat_presence_tick()')
  ), false)                                                                     as m19_70sn,
  to_regprocedure('public.general_chat_my_state()') is not null                 as m20_yonetim,
  to_regclass('public.general_chat_sanctions') is not null                      as m20_cezalar,
  (select p.prosrc like '%muted_until%' and p.prosrc like '%banned_until%'
     from pg_proc p
    where p.oid = to_regprocedure('public.general_chat_presence_list()'))       as m20_list_alanlari,
  case
    when to_regprocedure('public.coin_credit_verified_payment(uuid,bigint,text)') is null then null
    else has_function_privilege('anon', to_regprocedure('public.coin_credit_verified_payment(uuid,bigint,text)'), 'EXECUTE')
  end                                                                           as m21_anon_coin_acigi,
  case
    when to_regprocedure('public.audit_log(text,uuid,text)') is null then null
    else has_function_privilege('anon', to_regprocedure('public.audit_log(text,uuid,text)'), 'EXECUTE')
  end                                                                           as m21_anon_audit_acigi,
  (select count(*)
     from pg_proc p
     join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.prokind = 'f'
      and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
      and has_function_privilege('anon', p.oid, 'EXECUTE'))                     as anon_cagirabildigi_fonksiyon_sayisi;
