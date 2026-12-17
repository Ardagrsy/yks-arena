-- ============================================================
-- YKS ARENA — TESLİM SONRASI SALT OKUNUR DOĞRULAMA
-- Dosya: KONTROL_SQL/01_SONRA_dogrulama.sql
--
-- BU DOSYA HİÇBİR ŞEYİ DEĞİŞTİRMEZ: yalnızca SELECT çalıştırır.
-- GEREKLI_SQL/01_20261220 ve 02_20261221 çalıştırıldıktan sonra bir kez çalıştırın.
-- BEKLENEN: tüm boolean satırlar true; anon_cagirabildigi_fonksiyon_sayisi = 0;
--           fonksiyonlar_eksik = 'yok'; sorunlar = boş ('{}').
-- ============================================================

-- 1) Özet: beklenen değerler
select
  to_regprocedure('public.general_chat_moderate(uuid,text,int,text)') is not null        as m20_moderate,
  to_regprocedure('public.general_chat_moderation_revoke(uuid,text,text)') is not null  as m20_revoke,
  to_regprocedure('public.general_chat_my_state()') is not null                         as m20_my_state,
  to_regclass('public.general_chat_sanctions') is not null                              as m20_cezalar_tablosu,
  coalesce((select p.prosrc like '%muted_until%' and p.prosrc like '%banned_until%'
              from pg_proc p where p.oid = to_regprocedure('public.general_chat_presence_list()')), false)
                                                                                         as m20_list_alanlari,
  coalesce((select p.prosrc like '%chat_banned%'
              from pg_proc p where p.oid = to_regprocedure('public.general_chat_list(int)')), false)
                                                                                         as m20_list_ban_kontrolu,
  coalesce((select p.prosrc like '%chat_muted%'
              from pg_proc p where p.oid = to_regprocedure('public.general_chat_send(text)')), false)
                                                                                         as m20_send_susturma_kontrolu,
  coalesce((select p.prosrc like '%chat_banned%'
              from pg_proc p where p.oid = to_regprocedure('public.general_chat_presence_tick()')), false)
                                                                                         as m20_tick_ban_kontrolu,
  coalesce((select p.prosrc like '%not_allowed%' and p.prosrc like '%is_staff_auth%'
              from pg_proc p where p.oid = to_regprocedure('public.admin_set_ban(uuid,int,text,boolean)')), false)
                                                                                         as m20_admin_set_ban_hiyerarsi,
  -- güvenlik: istemci rollerine kapalı olması gerekenler
  case when to_regprocedure('public.coin_credit_verified_payment(uuid,bigint,text)') is null then null
       else not has_function_privilege('anon', to_regprocedure('public.coin_credit_verified_payment(uuid,bigint,text)'), 'EXECUTE')
        and not has_function_privilege('authenticated', to_regprocedure('public.coin_credit_verified_payment(uuid,bigint,text)'), 'EXECUTE') end
                                                                                         as m21_coin_istemciye_kapali,
  case when to_regprocedure('public.audit_log(text,uuid,text)') is null then null
       else not has_function_privilege('anon', to_regprocedure('public.audit_log(text,uuid,text)'), 'EXECUTE')
        and not has_function_privilege('authenticated', to_regprocedure('public.audit_log(text,uuid,text)'), 'EXECUTE') end
                                                                                         as m21_audit_istemciye_kapali,
  (select count(*)
     from pg_proc p
     join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.prokind = 'f'
      and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
      and has_function_privilege('anon', p.oid, 'EXECUTE'))                              as anon_cagirabildigi_fonksiyon_sayisi;

-- 2) RLS ve politikalar
select
  c.relname,
  c.relrowsecurity as rls_acik,
  (select count(*) from pg_policies p where p.schemaname = 'public' and p.tablename = c.relname) as politika_sayisi
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and c.relname in ('general_chat_messages', 'general_chat_presence', 'general_chat_sanctions')
order by c.relname;

-- 3) Realtime yayını (üç tablo da listelenmeli)
select tablename
from pg_publication_tables
where pubname = 'supabase_realtime'
  and schemaname = 'public'
  and tablename in ('general_chat_messages', 'general_chat_presence', 'general_chat_sanctions')
order by tablename;

-- 4) Eksik/yanlış kalan nesnelerin özeti (boş liste = sorun yok)
select coalesce(array_remove(array[
  case when to_regprocedure('public.general_chat_moderate(uuid,text,int,text)') is null then 'general_chat_moderate eksik' end,
  case when to_regprocedure('public.general_chat_moderation_revoke(uuid,text,text)') is null then 'general_chat_moderation_revoke eksik' end,
  case when to_regprocedure('public.general_chat_my_state()') is null then 'general_chat_my_state eksik' end,
  case when to_regclass('public.general_chat_sanctions') is null then 'general_chat_sanctions tablosu eksik' end,
  case when to_regprocedure('public.coin_credit_verified_payment(uuid,bigint,text)') is not null
             and has_function_privilege('anon', to_regprocedure('public.coin_credit_verified_payment(uuid,bigint,text)'), 'EXECUTE')
       then 'coin_credit_verified_payment hala anon cagirabiliyor' end,
  case when to_regprocedure('public.audit_log(text,uuid,text)') is not null
             and has_function_privilege('authenticated', to_regprocedure('public.audit_log(text,uuid,text)'), 'EXECUTE')
       then 'audit_log hala authenticated cagirabiliyor' end,
  case when (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
              where n.nspname = 'public' and p.prokind = 'f'
                and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
                and has_function_privilege('anon', p.oid, 'EXECUTE')) > 0
       then 'anon hala public fonksiyonu cagirabiliyor' end,
  case when not coalesce((select p.prosrc like '%muted_until%' and p.prosrc like '%banned_until%'
              from pg_proc p where p.oid = to_regprocedure('public.general_chat_presence_list()')), false)
       then 'general_chat_presence_list susturma/yasak alanlari eksik (20261220 calismamis olabilir)' end,
  case when not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime'
              and schemaname = 'public' and tablename = 'general_chat_sanctions')
       then 'general_chat_sanctions realtime yayininda degil' end
], null), '{}'::text[]) as sorunlar;
