-- ============================================================
-- YKS ARENA — Mağaza v4 AŞAMA 3
-- Dosya: supabase/migrations/20261217_store_v4_stage3.sql
--
-- KAPSAM (yalnızca ekleme / create-or-replace; veri silinmez):
--   1) Ücretli profil arka planı fotoğrafı gönderimi:
--      * app_config 'store_photo_settings' = {submit_fee_coins, refund_on_reject}
--      * profile_background_photos: fee_charged, fee_refunded, fee_refunded_at
--      * profile_bg_photo_register: ücret yalnız yeni gönderimde, bir kez tahsil
--        (coin_transactions kind='photo_submit_fee', ref='photo_fee:<photo_id>');
--        bekleyen/onaylı aynı yolun tekrar kaydında tekrar ücret ALINMAZ.
--      * profile_bg_photo_moderate: ret halinde politika açıksa tek kez iade
--        (kind='photo_refund', ref='photo_refund:<photo_id>').
--   2) Ücretsiz ödüller:
--      * min_solved_questions koşulu (question_bank.data->>'solvedCount' toplamı)
--      * store_claim_free_reward / store_my_free_rewards güncellenir (progress + just_granted)
--      * ortak teslim yardımcısı store_grant_free_reward: envanter + hak kaydı +
--        bildirim (notifications type='system', dedupe_key='store_reward:<key>') + audit
--      * otomatik teslim tetikleyicileri: profiles(level,xp), study_sessions,
--        question_bank (varsa) -> store_run_free_rewards(uid)
--      * admin kural yönetimi: store_free_reward_admin_list/save/delete
--      * admin toplu uygulama: store_rewards_admin_backfill
--      * ilk kurulum tohumu: 4 örnek kural, eşleşen ürün varsa eklenir
--   3) Admin mağaza alt bölümleri için RPC'ler:
--      * store_photo_settings_get / store_admin_photo_settings_get/save
--      * admin_store_search_users / admin_store_user_detail
--      * admin_store_audit_log (işlem geçmişi)
--
-- GÜVENLİK:
--   * Tüm admin RPC'leri sunucuda is_admin_auth() kontrol eder; anon/public'e kapalıdır.
--   * Mevcut RLS politikaları, tablo verileri, coin/envanter/geçmiş kayıtları korunur.
--   * Mevcut store_* fonksiyonları yeniden yazılmaz; yalnızca yukarıdaki 3 fonksiyon
--     (register/moderate/claim/my_free_rewards) aynı imza ile create or replace edilir.
--   * Tekrar çalıştırılabilir (idempotent).
--
-- ÖN KOŞUL: 20261216_store_v4_stage2.sql çalıştırılmış olmalıdır.
-- ============================================================


-- ============================================================
-- 0) ÖN KONTROL (PREFLIGHT)
-- ============================================================
do $$
declare
  v_missing text[] := array[]::text[];
  v_con text;
begin
  -- 0.1 Gerekli tablolar
  if to_regclass('public.store_items') is null then v_missing := array_append(v_missing,'store_items'); end if;
  if to_regclass('public.user_inventory') is null then v_missing := array_append(v_missing,'user_inventory'); end if;
  if to_regclass('public.profiles') is null then v_missing := array_append(v_missing,'profiles'); end if;
  if to_regclass('public.coin_transactions') is null then v_missing := array_append(v_missing,'coin_transactions'); end if;
  if to_regclass('public.admin_audit_log') is null then v_missing := array_append(v_missing,'admin_audit_log'); end if;
  if to_regclass('public.app_config') is null then v_missing := array_append(v_missing,'app_config'); end if;
  if to_regclass('public.study_sessions') is null then v_missing := array_append(v_missing,'study_sessions'); end if;
  if to_regclass('public.notifications') is null then v_missing := array_append(v_missing,'notifications'); end if;
  if to_regclass('public.store_free_reward_claims') is null then v_missing := array_append(v_missing,'store_free_reward_claims'); end if;
  if to_regclass('public.store_gifts') is null then v_missing := array_append(v_missing,'store_gifts'); end if;
  if to_regclass('public.profile_background_photos') is null then v_missing := array_append(v_missing,'profile_background_photos'); end if;
  if cardinality(v_missing) > 0 then
    raise exception 'store_v4_stage3 on kontrol: eksik tablo/nesne: % (once 20261216_store_v4_stage2.sql calistirilmali)', array_to_string(v_missing, ', ');
  end if;

  -- 0.2 Gerekli fonksiyonlar
  if to_regprocedure('public.is_admin_auth()') is null then v_missing := array_append(v_missing,'is_admin_auth()'); end if;
  if to_regprocedure('public.is_staff_auth()') is null then v_missing := array_append(v_missing,'is_staff_auth()'); end if;
  if to_regprocedure('public.audit_log(text,uuid,text)') is null then v_missing := array_append(v_missing,'audit_log(text,uuid,text)'); end if;
  if to_regprocedure('public.store_study_streak_days(uuid)') is null then v_missing := array_append(v_missing,'store_study_streak_days(uuid)'); end if;
  if to_regprocedure('public.store_claim_free_reward(text)') is null then v_missing := array_append(v_missing,'store_claim_free_reward(text)'); end if;
  if to_regprocedure('public.store_my_free_rewards()') is null then v_missing := array_append(v_missing,'store_my_free_rewards()'); end if;
  if to_regprocedure('public.profile_bg_photo_register(text,text,bigint)') is null then v_missing := array_append(v_missing,'profile_bg_photo_register(text,text,bigint)'); end if;
  if to_regprocedure('public.profile_bg_photo_moderate(uuid,text,text)') is null then v_missing := array_append(v_missing,'profile_bg_photo_moderate(uuid,text,text)'); end if;
  if cardinality(v_missing) > 0 then
    raise exception 'store_v4_stage3 on kontrol: eksik fonksiyon: % (once 20261216_store_v4_stage2.sql calistirilmali)', array_to_string(v_missing, ', ');
  end if;

  -- 0.3 Gerekli kolonlar
  if (select count(*) from information_schema.columns where table_schema='public' and table_name='profiles' and column_name in ('id','coins','level','xp','username','display_name','equipped_cosmetics')) <> 7 then
    raise exception 'store_v4_stage3 on kontrol: profiles beklenen kolonlardan biri eksik';
  end if;
  if (select count(*) from information_schema.columns where table_schema='public' and table_name='coin_transactions' and column_name in ('user_id','amount','kind','ref','reason','actor_id','balance_after')) <> 7 then
    raise exception 'store_v4_stage3 on kontrol: coin_transactions beklenen kolonlardan biri eksik';
  end if;
  if (select count(*) from information_schema.columns where table_schema='public' and table_name='notifications' and column_name in ('user_id','type','payload','dedupe_key')) <> 4 then
    raise exception 'store_v4_stage3 on kontrol: notifications(user_id,type,payload,dedupe_key) kolonlari eksik';
  end if;
  -- Yalnızca Stage 2'de var olan temel kolonlar burada aranır; fee_charged /
  -- fee_refunded / fee_refunded_at aşağıda (bölüm 1) add column if not exists ile eklenir.
  if (select count(*) from information_schema.columns where table_schema='public' and table_name='profile_background_photos' and column_name in ('id','user_id','storage_path','status','visibility')) <> 5 then
    raise exception 'store_v4_stage3 on kontrol: profile_background_photos temel kolonlari eksik';
  end if;

  -- 0.4 coin_transactions.kind uzerinde CHECK olmamali (photo_submit_fee / photo_refund)
  select pg_get_constraintdef(oid) into v_con
  from pg_constraint
  where conrelid='public.coin_transactions'::regclass and contype='c'
    and pg_get_constraintdef(oid) ilike '%kind%'
  limit 1;
  if v_con is not null then
    raise exception 'store_v4_stage3 on kontrol: coin_transactions.kind uzerinde CHECK var (%); photo_submit_fee/photo_refund icin elle genisletilmeli', v_con;
  end if;

  -- 0.5 notifications.type CHECK 'system' degerine izin vermeli
  select pg_get_constraintdef(oid) into v_con
  from pg_constraint
  where conrelid='public.notifications'::regclass and contype='c'
    and pg_get_constraintdef(oid) ilike '%type%'
  limit 1;
  if v_con is not null and v_con not ilike '%''system''%' then
    raise exception 'store_v4_stage3 on kontrol: notifications.type CHECK system degerine izin vermiyor (%)', v_con;
  end if;

  raise notice 'store_v4_stage3 on kontrol BASARILI';
end $$;


-- ============================================================
-- 1) FOTOĞRAF GÖNDERİM ÜCRETİ + RET İADE POLİTİKASI
-- ============================================================
-- Varsayılan ücret 0'dır: mevcut ücretsiz yükleme akışı bozulmaz.
-- Admin panelinden (Fotoğraf Onayları) değiştirilir.

insert into public.app_config(key, value_json)
values ('store_photo_settings', '{"submit_fee_coins":0,"refund_on_reject":true}'::jsonb)
on conflict (key) do nothing;

alter table public.profile_background_photos add column if not exists fee_charged bigint not null default 0;
alter table public.profile_background_photos add column if not exists fee_refunded boolean not null default false;
alter table public.profile_background_photos add column if not exists fee_refunded_at timestamptz;

-- 1.1 Kullanıcıya ücret bilgisi (gönderimden önce gösterilir)
create or replace function public.store_photo_settings_get()
returns jsonb language plpgsql stable security definer set search_path=public as $$
declare
  v_uid uuid := auth.uid();
  v_cfg jsonb;
  v_fee bigint := 0;
  v_refund boolean := true;
  v_bal bigint := 0;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  select value_json into v_cfg from public.app_config where key = 'store_photo_settings';
  if v_cfg is not null and jsonb_typeof(v_cfg) = 'object' then
    begin v_fee := greatest(coalesce((v_cfg->>'submit_fee_coins')::bigint, 0), 0); exception when others then v_fee := 0; end;
    begin v_refund := coalesce((v_cfg->>'refund_on_reject')::boolean, true); exception when others then v_refund := true; end;
  end if;
  select coalesce(coins, 0) into v_bal from public.profiles where id = v_uid;
  return jsonb_build_object('ok', true, 'submit_fee_coins', v_fee, 'refund_on_reject', v_refund, 'my_coins', coalesce(v_bal, 0));
end $$;
revoke all on function public.store_photo_settings_get() from public, anon;
grant execute on function public.store_photo_settings_get() to authenticated;

-- 1.2 Admin: fotoğraf ayarlarını okuma / kaydetme
create or replace function public.store_admin_photo_settings_get()
returns jsonb language plpgsql stable security definer set search_path=public as $$
declare
  v_cfg jsonb;
  v_fee bigint := 0;
  v_refund boolean := true;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  select value_json into v_cfg from public.app_config where key = 'store_photo_settings';
  if v_cfg is not null and jsonb_typeof(v_cfg) = 'object' then
    begin v_fee := greatest(coalesce((v_cfg->>'submit_fee_coins')::bigint, 0), 0); exception when others then v_fee := 0; end;
    begin v_refund := coalesce((v_cfg->>'refund_on_reject')::boolean, true); exception when others then v_refund := true; end;
  end if;
  return jsonb_build_object('ok', true, 'submit_fee_coins', v_fee, 'refund_on_reject', v_refund);
end $$;
revoke all on function public.store_admin_photo_settings_get() from public, anon;
grant execute on function public.store_admin_photo_settings_get() to authenticated;

create or replace function public.store_admin_photo_settings_save(
  p_submit_fee_coins bigint default 0,
  p_refund_on_reject boolean default true
) returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_fee bigint := coalesce(p_submit_fee_coins, 0);
  v_refund boolean := coalesce(p_refund_on_reject, true);
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if v_fee < 0 or v_fee > 1000000 then raise exception 'invalid_fee'; end if;
  insert into public.app_config(key, value_json, updated_at, updated_by)
  values ('store_photo_settings', jsonb_build_object('submit_fee_coins', v_fee, 'refund_on_reject', v_refund), now(), auth.uid())
  on conflict (key) do update
    set value_json = excluded.value_json, updated_at = now(), updated_by = auth.uid();
  perform public.audit_log('store_photo_settings_save', null,
    'fee=' || v_fee::text || ' refund_on_reject=' || v_refund::text);
  return jsonb_build_object('ok', true, 'submit_fee_coins', v_fee, 'refund_on_reject', v_refund);
end $$;
revoke all on function public.store_admin_photo_settings_save(bigint, boolean) from public, anon;
grant execute on function public.store_admin_photo_settings_save(bigint, boolean) to authenticated;

-- 1.3 Fotoğraf kaydı + ücret tahsilatı (aynı imza korunur)
-- * Ücret yalnızca yeni gönderimde (yeni yol) veya daha önce iadesi yapılmış
--   kaydın yeniden gönderiminde alınır; bekleyen/onaylı aynı yolun tekrar
--   kaydında alınmaz. coin_tx_idem tekil indeksi + FOR UPDATE kilidi çift
--   tahsilatı engeller.
-- * Yetersiz bakiyede 'insufficient_coins' fırlatılır; tüm transaction geri alınır.
create or replace function public.profile_bg_photo_register(p_path text, p_mime text default null, p_size bigint default null)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_uid uuid := auth.uid();
  v_path text := trim(coalesce(p_path,''));
  v_mime text := lower(trim(coalesce(p_mime,'')));
  v_id uuid; v_status text; v_vis text;
  v_old_id uuid; v_old_status text; v_old_refunded boolean; v_old_fee bigint;
  v_cfg jsonb; v_fee bigint := 0; v_refund_policy boolean := true;
  v_charge boolean := false; v_charged bigint := 0;
  v_bal bigint; v_new bigint; v_check bigint; v_bal_after bigint;
  v_n int; v_ref text;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if v_path = '' or position('..' in v_path) > 0
     or v_path !~ ('^' || v_uid::text || '/[A-Za-z0-9][A-Za-z0-9._-]{0,119}$') then
    raise exception 'invalid_path';
  end if;
  if v_mime <> '' and v_mime not in ('image/jpeg','image/png','image/webp') then raise exception 'invalid_mime'; end if;
  if p_size is not null and (p_size <= 0 or p_size > 5242880) then raise exception 'file_too_large'; end if;
  if not exists (
    select 1 from storage.objects o
    where o.bucket_id = 'profile-backgrounds' and o.name = v_path
  ) then
    raise exception 'upload_not_found';
  end if;

  -- Aynı kullanıcı + aynı yol için eşzamanlı gönderimleri transaction sonuna
  -- kadar serileştirir (uid+path bazlı advisory kilit; farklı kullanıcılar veya
  -- aynı kullanıcının farklı yolları birbirini beklemez). İlk gönderimde satır
  -- henüz olmadığı için FOR UPDATE tek başına yeterli değildir; ikinci istek
  -- kilidi aldığında ilk işlemin commit ettiği kaydı ve fee durumunu görür.
  perform pg_advisory_xact_lock(hashtextextended(v_uid::text || ':' || v_path, 0));

  -- Güncel ücret / iade politikası (sunucu tarafı; istemci değerine güvenilmez)
  select value_json into v_cfg from public.app_config where key = 'store_photo_settings';
  if v_cfg is not null and jsonb_typeof(v_cfg) = 'object' then
    begin v_fee := greatest(coalesce((v_cfg->>'submit_fee_coins')::bigint, 0), 0); exception when others then v_fee := 0; end;
    begin v_refund_policy := coalesce((v_cfg->>'refund_on_reject')::boolean, true); exception when others then v_refund_policy := true; end;
  end if;

  -- Kilit alındıktan SONRA mevcut kayıt ve ücret/iade durumu yeniden okunur.
  -- Bekleyen/onaylı kayıtta v_charge=false olur; ikinci istek ücret kesmez.
  select id, status, fee_refunded, fee_charged
    into v_old_id, v_old_status, v_old_refunded, v_old_fee
  from public.profile_background_photos
  where storage_path = v_path and user_id = v_uid
  for update;

  v_charge := (v_fee > 0) and (v_old_id is null or coalesce(v_old_refunded, false) is true);

  if v_charge then
    select coins into v_bal from public.profiles where id = v_uid for update;
    if not found or v_bal is null then raise exception 'auth_required'; end if;
    if v_bal < v_fee then raise exception 'insufficient_coins'; end if;
    perform set_config('yks.coin_rpc','on',true);
    v_new := v_bal - v_fee;
    update public.profiles set coins = v_new where id = v_uid;
    select coins into v_check from public.profiles where id = v_uid;
    if v_check is distinct from v_new then raise exception 'coin_write_failed expected=% actual=%', v_new, v_check; end if;
  end if;

  if v_charge then
    insert into public.profile_background_photos as pbg
      (user_id, storage_path, mime_type, size_bytes, fee_charged, fee_refunded, fee_refunded_at)
    values (v_uid, v_path, nullif(v_mime,''), p_size, v_fee, false, null)
    on conflict (storage_path) do update
      set mime_type = coalesce(excluded.mime_type, pbg.mime_type),
          size_bytes = coalesce(excluded.size_bytes, pbg.size_bytes),
          status = 'pending',
          visibility = 'private',
          reject_reason = null,
          reviewed_by = null,
          reviewed_at = null,
          fee_charged = v_fee,
          fee_refunded = false,
          fee_refunded_at = null,
          updated_at = now()
      where pbg.user_id = v_uid
    returning id, status, visibility into v_id, v_status, v_vis;
  else
    insert into public.profile_background_photos as pbg (user_id, storage_path, mime_type, size_bytes)
    values (v_uid, v_path, nullif(v_mime,''), p_size)
    on conflict (storage_path) do update
      set mime_type = coalesce(excluded.mime_type, pbg.mime_type),
          size_bytes = coalesce(excluded.size_bytes, pbg.size_bytes),
          status = 'pending',
          visibility = 'private',
          reject_reason = null,
          reviewed_by = null,
          reviewed_at = null,
          updated_at = now()
      where pbg.user_id = v_uid
    returning id, status, visibility into v_id, v_status, v_vis;
  end if;
  if v_id is null then raise exception 'invalid_path'; end if;

  if v_charge then
    v_n := 1 + (select count(*) from public.coin_transactions t
                where t.user_id = v_uid and t.kind = 'photo_submit_fee'
                  and left(t.ref, length('photo_fee:' || v_id::text)) = 'photo_fee:' || v_id::text);
    v_ref := 'photo_fee:' || v_id::text || case when v_n > 1 then ':' || v_n::text else '' end;
    insert into public.coin_transactions(user_id, amount, kind, ref, reason, actor_id, balance_after)
    values (v_uid, -v_fee, 'photo_submit_fee', v_ref, 'Profil arka planı fotoğraf gönderimi', v_uid, v_new);
    v_charged := v_fee;
  end if;

  select coins into v_bal_after from public.profiles where id = v_uid;
  return jsonb_build_object(
    'ok', true, 'photo_id', v_id, 'status', v_status, 'visibility', v_vis, 'storage_path', v_path,
    'charged', v_charged,
    'fee_charged', case when v_charge then v_fee else coalesce(v_old_fee, 0) end,
    'fee_refunded', case when v_charge then false else coalesce(v_old_refunded, false) end,
    'new_balance', coalesce(v_bal_after, 0),
    'refund_on_reject', v_refund_policy
  );
end $$;
revoke all on function public.profile_bg_photo_register(text, text, bigint) from public, anon;
grant execute on function public.profile_bg_photo_register(text, text, bigint) to authenticated;

-- 1.4 Fotoğraf moderasyonu + ret iadesi (aynı imza korunur)
-- * Reddedilen fotoğrafın ücreti, politika açıksa ve daha önce iade
--   edilmemişse BİR KEZ iade edilir (satır FOR UPDATE kilitli; tekil indeks
--   coin_tx_idem(user_id,kind,ref) ikinci iadeyi ayrıca engeller).
create or replace function public.profile_bg_photo_moderate(p_photo_id uuid, p_decision text, p_reason text default null)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_row public.profile_background_photos%rowtype;
  v_owner uuid;
  v_cfg jsonb;
  v_refund_policy boolean := true;
  v_do_refund boolean := false;
  v_refund bigint := 0;
  v_bal bigint; v_new bigint; v_check bigint;
  v_fee_refunded boolean := false;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not (public.is_admin_auth() or public.is_staff_auth()) then raise exception 'staff_only'; end if;
  if p_decision is null or p_decision not in ('approved','rejected') then raise exception 'invalid_decision'; end if;
  select * into v_row from public.profile_background_photos where id = p_photo_id for update;
  if not found then raise exception 'photo_not_found'; end if;
  v_owner := v_row.user_id;
  perform set_config('yks.profile_bg_rpc','on',true);

  if p_decision = 'rejected' and coalesce(v_row.fee_charged, 0) > 0 and coalesce(v_row.fee_refunded, false) is not true then
    select value_json into v_cfg from public.app_config where key = 'store_photo_settings';
    if v_cfg is not null and jsonb_typeof(v_cfg) = 'object' and v_cfg ? 'refund_on_reject' then
      begin v_refund_policy := coalesce((v_cfg->>'refund_on_reject')::boolean, true); exception when others then v_refund_policy := true; end;
    end if;
    v_do_refund := v_refund_policy;
  end if;

  if v_do_refund then
    if exists (
      select 1 from public.coin_transactions
      where user_id = v_owner and kind = 'photo_refund' and ref = 'photo_refund:' || p_photo_id::text
    ) then
      -- Tutarsız yarım kalmış kayıt ihtimali: çift iade yazma, yalnızca işaretle.
      v_do_refund := false;
    else
      select coins into v_bal from public.profiles where id = v_owner for update;
      if not found or v_bal is null then raise exception 'no_user'; end if;
      v_refund := coalesce(v_row.fee_charged, 0);
      perform set_config('yks.coin_rpc','on',true);
      v_new := v_bal + v_refund;
      update public.profiles set coins = v_new where id = v_owner;
      select coins into v_check from public.profiles where id = v_owner;
      if v_check is distinct from v_new then raise exception 'coin_write_failed expected=% actual=%', v_new, v_check; end if;
      insert into public.coin_transactions(user_id, amount, kind, ref, reason, actor_id, balance_after)
      values (v_owner, v_refund, 'photo_refund', 'photo_refund:' || p_photo_id::text,
              'Reddedilen profil arka planı fotoğrafı ücret iadesi', auth.uid(), v_new);
    end if;
  end if;

  update public.profile_background_photos
    set status = p_decision,
        reject_reason = case when p_decision = 'rejected' then nullif(trim(coalesce(p_reason,'')),'') else null end,
        visibility = case when p_decision = 'rejected' then 'private' else visibility end,
        reviewed_by = auth.uid(),
        reviewed_at = now(),
        fee_refunded = case when v_do_refund then true else fee_refunded end,
        fee_refunded_at = case when v_do_refund then now() else fee_refunded_at end,
        updated_at = now()
    where id = p_photo_id;

  if p_decision = 'rejected' then
    update public.profiles set profile_background_photo_id = null
      where id = v_owner and profile_background_photo_id = p_photo_id;
  end if;

  select coalesce(fee_refunded, false) into v_fee_refunded from public.profile_background_photos where id = p_photo_id;

  perform public.audit_log('profile_bg_moderate', v_owner,
    'photo=' || p_photo_id::text || ' decision=' || p_decision || ' ' || coalesce(p_reason,'') ||
    case when v_refund > 0 then ' refund=' || v_refund::text else '' end);

  return jsonb_build_object(
    'ok', true, 'photo_id', p_photo_id, 'status', p_decision, 'user_id', v_owner,
    'refunded', v_refund, 'fee_refunded', v_fee_refunded
  );
end $$;
revoke all on function public.profile_bg_photo_moderate(uuid, text, text) from public, anon;
grant execute on function public.profile_bg_photo_moderate(uuid, text, text) to authenticated;


-- ============================================================
-- 2) ÜCRETSİZ ÖDÜLLER: SORU KOŞULU + OTOMATİK TESLİM + ADMIN KURALLARI
-- ============================================================

-- 2.1 Kullanıcının toplam çözdüğü soru sayısı (question_bank.data->>'solvedCount')
-- Tablo yoksa/okunamazsa 0 döner; hata fırlatmaz. İstemciye AÇILMAZ.
create or replace function public.store_user_solved_questions(p_uid uuid)
returns bigint language plpgsql stable security definer set search_path=public as $$
declare v_n bigint := 0;
begin
  if p_uid is null then return 0; end if;
  if to_regclass('public.question_bank') is null then return 0; end if;
  begin
    execute $q$
      select coalesce(sum(greatest(coalesce((data->>'solvedCount')::bigint, 0), 0)), 0)
      from public.question_bank where user_id = $1
    $q$ into v_n using p_uid;
  exception when others then
    v_n := 0;
  end;
  return coalesce(v_n, 0);
end $$;
revoke all on function public.store_user_solved_questions(uuid) from public, anon, authenticated;

-- 2.2 Ödül config normalizasyonu (bozuk tanım null döner, hata fırlatmaz)
create or replace function public.store_reward_cfg_norm(p_cfg jsonb)
returns jsonb language plpgsql immutable set search_path=public as $$
declare
  v_item uuid; v_active boolean := false;
  v_lvl int; v_xp bigint; v_streak int; v_secs bigint; v_q bigint;
begin
  if p_cfg is null or jsonb_typeof(p_cfg) <> 'object' then return null; end if;
  begin
    v_item := (p_cfg->>'item_id')::uuid;
    v_active := coalesce((p_cfg->>'active')::boolean, false);
    v_lvl := greatest(coalesce((p_cfg->>'min_level')::int, 1), 1);
    v_xp := greatest(coalesce((p_cfg->>'min_xp')::bigint, 0), 0);
    v_streak := greatest(coalesce((p_cfg->>'min_streak_days')::int, 0), 0);
    v_secs := greatest(coalesce((p_cfg->>'min_total_seconds')::bigint, 0), 0);
    v_q := greatest(coalesce((p_cfg->>'min_solved_questions')::bigint, 0), 0);
  exception when others then
    return null;
  end;
  if v_item is null then return null; end if;
  return jsonb_build_object(
    'item_id', v_item, 'active', v_active,
    'min_level', v_lvl, 'min_xp', v_xp, 'min_streak_days', v_streak,
    'min_total_seconds', v_secs, 'min_solved_questions', v_q
  );
end $$;
revoke all on function public.store_reward_cfg_norm(jsonb) from public, anon, authenticated;

-- 2.3 Ortak teslim yardımcısı: hak kaydı + envanter + bildirim + audit.
-- Yeni teslim edildiyse true, daha önce alınmışsa false döner. İç fonksiyondur.
-- user_inventory.source='admin_grant' (mevcut CHECK degeri; coin harcanmaz).
create or replace function public.store_grant_free_reward(
  p_uid uuid, p_key text, p_item uuid, p_item_row jsonb, p_auto boolean default false
) returns boolean language plpgsql security definer set search_path=public as $$
declare
  v_claim_id uuid;
  v_name text := coalesce(p_item_row->>'name', 'Ödül');
begin
  if p_uid is null or p_key is null or p_item is null then return false; end if;
  insert into public.store_free_reward_claims(user_id, reward_key, item_id)
  values (p_uid, p_key, p_item)
  on conflict (user_id, reward_key) do nothing
  returning id into v_claim_id;
  if v_claim_id is null then return false; end if;

  insert into public.user_inventory(user_id, item_id, source, item_snapshot)
  values (p_uid, p_item, 'admin_grant', coalesce(p_item_row, '{}'::jsonb))
  on conflict (user_id, item_id) do nothing;

  insert into public.notifications(user_id, type, payload, dedupe_key)
  values (
    p_uid, 'system',
    jsonb_build_object(
      'text', 'Yeni ödül kazandın: ' || v_name || ' — envanterine eklendi.',
      'kind', 'store_reward', 'reward_key', p_key, 'item_id', p_item, 'item_name', v_name
    ),
    'store_reward:' || p_key
  )
  on conflict do nothing;

  perform public.audit_log(
    case when coalesce(p_auto, false) then 'store_reward_auto' else 'store_reward_claim' end,
    p_uid,
    'reward=' || p_key || ' item=' || p_item::text || ' auto=' || coalesce(p_auto, false)::text
  );
  return true;
end $$;
revoke all on function public.store_grant_free_reward(uuid, text, uuid, jsonb, boolean) from public, anon, authenticated;

-- 2.4 Otomatik teslim motoru: kullanıcının uygun olduğu tüm aktif ödülleri verir.
-- Hata fırlatmaz (tetikleyiciler içinde güvenle çağrılır). İstemciye AÇILMAZ.
create or replace function public.store_run_free_rewards(p_uid uuid)
returns int language plpgsql security definer set search_path=public as $$
declare
  v_cfg_all jsonb; v_key text; v_cfg jsonb; v_norm jsonb;
  v_item uuid; v_item_row jsonb;
  v_lvl int; v_xp bigint; v_streak int; v_secs bigint; v_solved bigint;
  v_streak_known boolean := false; v_secs_known boolean := false; v_solved_known boolean := false;
  v_min_lvl int; v_min_xp bigint; v_min_streak int; v_min_secs bigint; v_min_q bigint;
  v_granted int := 0;
  v_ok boolean;
begin
  if p_uid is null then return 0; end if;
  select value_json into v_cfg_all from public.app_config where key = 'store_free_rewards';
  if v_cfg_all is null or jsonb_typeof(v_cfg_all) <> 'object' or v_cfg_all = '{}'::jsonb then return 0; end if;
  select level, xp into v_lvl, v_xp from public.profiles where id = p_uid;
  if not found then return 0; end if;

  for v_key, v_cfg in select e.key, e.value from jsonb_each(v_cfg_all) e order by e.key loop
    continue when jsonb_typeof(v_cfg) <> 'object';
    v_norm := public.store_reward_cfg_norm(v_cfg);
    continue when v_norm is null;
    continue when coalesce((v_norm->>'active')::boolean, false) is not true;
    v_item := (v_norm->>'item_id')::uuid;
    v_min_lvl := coalesce((v_norm->>'min_level')::int, 1);
    v_min_xp := coalesce((v_norm->>'min_xp')::bigint, 0);
    v_min_streak := coalesce((v_norm->>'min_streak_days')::int, 0);
    v_min_secs := coalesce((v_norm->>'min_total_seconds')::bigint, 0);
    v_min_q := coalesce((v_norm->>'min_solved_questions')::bigint, 0);
    if v_item is null then continue; end if;
    if exists(select 1 from public.store_free_reward_claims c where c.user_id = p_uid and c.reward_key = v_key) then continue; end if;
    if coalesce(v_lvl, 1) < v_min_lvl then continue; end if;
    if coalesce(v_xp, 0) < v_min_xp then continue; end if;
    if v_min_streak > 0 then
      if not v_streak_known then v_streak := public.store_study_streak_days(p_uid); v_streak_known := true; end if;
      if coalesce(v_streak, 0) < v_min_streak then continue; end if;
    end if;
    if v_min_secs > 0 then
      if not v_secs_known then
        select coalesce(sum(duration_seconds), 0) into v_secs from public.study_sessions where user_id = p_uid;
        v_secs_known := true;
      end if;
      if coalesce(v_secs, 0) < v_min_secs then continue; end if;
    end if;
    if v_min_q > 0 then
      if not v_solved_known then v_solved := public.store_user_solved_questions(p_uid); v_solved_known := true; end if;
      if coalesce(v_solved, 0) < v_min_q then continue; end if;
    end if;
    select to_jsonb(si) into v_item_row from public.store_items si where si.id = v_item and si.is_active is true;
    if v_item_row is null then continue; end if;
    begin
      v_ok := public.store_grant_free_reward(p_uid, v_key, v_item, v_item_row, true);
      if v_ok then v_granted := v_granted + 1; end if;
    exception when others then
      v_ok := false;
    end;
  end loop;
  return v_granted;
end $$;
revoke all on function public.store_run_free_rewards(uuid) from public, anon, authenticated;

-- 2.5 Tetikleyici fonksiyonları (SECURITY DEFINER; hatalar kullanıcı işlemini durdurmaz)
create or replace function public.trg_store_rewards_profile()
returns trigger language plpgsql security definer set search_path=public as $$
begin
  begin
    perform public.store_run_free_rewards(new.id);
  exception when others then
    null;
  end;
  return new;
end $$;
revoke all on function public.trg_store_rewards_profile() from public, anon, authenticated;

create or replace function public.trg_store_rewards_rows()
returns trigger language plpgsql security definer set search_path=public as $$
declare v_uid uuid;
begin
  begin
    for v_uid in select distinct nr.user_id from new_rows nr where nr.user_id is not null loop
      begin
        perform public.store_run_free_rewards(v_uid);
      exception when others then
        null;
      end;
    end loop;
  exception when others then
    null;
  end;
  return null;
end $$;
revoke all on function public.trg_store_rewards_rows() from public, anon, authenticated;

-- 2.6 Kullanıcı ödül talebi (aynı imza; soru koşulu + ortak teslim yardımcısı)
create or replace function public.store_claim_free_reward(p_reward_key text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_uid uuid := auth.uid();
  v_cfg_all jsonb; v_cfg jsonb;
  v_item uuid; v_item_row jsonb;
  v_lvl int; v_xp bigint; v_streak int; v_secs bigint; v_solved bigint;
  v_min_lvl int; v_min_xp bigint; v_min_streak int; v_min_secs bigint; v_min_q bigint;
  v_inserted boolean;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_reward_key is null or length(trim(p_reward_key)) = 0 then raise exception 'reward_not_found'; end if;

  select value_json into v_cfg_all from public.app_config where key = 'store_free_rewards';
  v_cfg := v_cfg_all -> p_reward_key;
  if v_cfg is null or jsonb_typeof(v_cfg) <> 'object' then raise exception 'reward_not_found'; end if;
  if coalesce((v_cfg->>'active')::boolean, false) is not true then raise exception 'reward_inactive'; end if;

  begin
    v_item := (v_cfg->>'item_id')::uuid;
  exception when others then
    raise exception 'reward_item_missing';
  end;
  select to_jsonb(si) into v_item_row from public.store_items si where si.id = v_item;
  if v_item is null or v_item_row is null then
    raise exception 'reward_item_missing';
  end if;

  if exists(select 1 from public.store_free_reward_claims where user_id = v_uid and reward_key = p_reward_key) then
    return jsonb_build_object('ok', true, 'already', true, 'reward_key', p_reward_key, 'item_id', v_item);
  end if;

  if coalesce((v_item_row->>'is_active')::boolean, false) is not true then
    raise exception 'reward_item_inactive';
  end if;

  select level, xp into v_lvl, v_xp from public.profiles where id = v_uid;
  if not found then raise exception 'auth_required'; end if;
  v_min_lvl := coalesce((v_cfg->>'min_level')::int, 1);
  v_min_xp := coalesce((v_cfg->>'min_xp')::bigint, 0);
  v_min_streak := coalesce((v_cfg->>'min_streak_days')::int, 0);
  v_min_secs := coalesce((v_cfg->>'min_total_seconds')::bigint, 0);
  v_min_q := greatest(coalesce((v_cfg->>'min_solved_questions')::bigint, 0), 0);
  if coalesce(v_lvl, 1) < v_min_lvl then raise exception 'reward_level_required'; end if;
  if coalesce(v_xp, 0) < v_min_xp then raise exception 'reward_xp_required'; end if;
  if v_min_streak > 0 then
    v_streak := public.store_study_streak_days(v_uid);
    if v_streak < v_min_streak then raise exception 'reward_streak_required'; end if;
  end if;
  if v_min_secs > 0 then
    select coalesce(sum(duration_seconds), 0) into v_secs from public.study_sessions where user_id = v_uid;
    if v_secs < v_min_secs then raise exception 'reward_study_required'; end if;
  end if;
  if v_min_q > 0 then
    v_solved := public.store_user_solved_questions(v_uid);
    if v_solved < v_min_q then raise exception 'reward_questions_required'; end if;
  end if;

  v_inserted := public.store_grant_free_reward(v_uid, p_reward_key, v_item, v_item_row, false);
  if not v_inserted then
    return jsonb_build_object('ok', true, 'already', true, 'reward_key', p_reward_key, 'item_id', v_item);
  end if;
  return jsonb_build_object('ok', true, 'already', false, 'reward_key', p_reward_key, 'item_id', v_item);
end $$;
revoke all on function public.store_claim_free_reward(text) from public, anon;
grant execute on function public.store_claim_free_reward(text) to authenticated;

-- 2.7 Kullanıcının ödül listesi (aynı imza; soru koşulu + ilerleme + just_granted)
create or replace function public.store_my_free_rewards()
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_uid uuid := auth.uid();
  v_cfg_all jsonb; v_norm jsonb;
  v_key text; v_cfg jsonb; v_item uuid; v_item_row jsonb;
  v_lvl int; v_xp bigint; v_streak int; v_secs bigint; v_solved bigint;
  v_claimed boolean; v_eligible boolean; v_block text[];
  v_active boolean; v_min_lvl int; v_min_xp bigint; v_min_streak int; v_min_secs bigint; v_min_q bigint;
  v_just boolean;
  v_arr jsonb := '[]'::jsonb;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  select level, xp into v_lvl, v_xp from public.profiles where id = v_uid;
  if not found then raise exception 'auth_required'; end if;
  select value_json into v_cfg_all from public.app_config where key = 'store_free_rewards';
  if v_cfg_all is null or jsonb_typeof(v_cfg_all) <> 'object' then
    return jsonb_build_object('ok', true, 'rewards', '[]'::jsonb);
  end if;
  v_streak := public.store_study_streak_days(v_uid);
  select coalesce(sum(duration_seconds), 0) into v_secs from public.study_sessions where user_id = v_uid;
  v_solved := public.store_user_solved_questions(v_uid);

  for v_key, v_cfg in select e.key, e.value from jsonb_each(v_cfg_all) e order by e.key loop
    continue when jsonb_typeof(v_cfg) <> 'object';
    v_block := array[]::text[];
    v_norm := public.store_reward_cfg_norm(v_cfg);
    if v_norm is null then
      v_item := null; v_item_row := null; v_active := false;
      v_min_lvl := 1; v_min_xp := 0; v_min_streak := 0; v_min_secs := 0; v_min_q := 0;
      v_block := array_append(v_block, 'item_missing');
    else
      v_item := (v_norm->>'item_id')::uuid;
      v_active := coalesce((v_norm->>'active')::boolean, false);
      v_min_lvl := coalesce((v_norm->>'min_level')::int, 1);
      v_min_xp := coalesce((v_norm->>'min_xp')::bigint, 0);
      v_min_streak := coalesce((v_norm->>'min_streak_days')::int, 0);
      v_min_secs := coalesce((v_norm->>'min_total_seconds')::bigint, 0);
      v_min_q := coalesce((v_norm->>'min_solved_questions')::bigint, 0);
      select to_jsonb(si) into v_item_row from public.store_items si where si.id = v_item;
      if v_item_row is null then
        v_block := array_append(v_block, 'item_missing');
      elsif coalesce((v_item_row->>'is_active')::boolean, false) is not true then
        v_block := array_append(v_block, 'item_inactive');
      end if;
    end if;
    if v_active is not true then v_block := array_append(v_block, 'inactive'); end if;
    if coalesce(v_lvl, 1) < v_min_lvl then v_block := array_append(v_block, 'level'); end if;
    if coalesce(v_xp, 0) < v_min_xp then v_block := array_append(v_block, 'xp'); end if;
    if v_streak < v_min_streak then v_block := array_append(v_block, 'streak'); end if;
    if v_secs < v_min_secs then v_block := array_append(v_block, 'study_time'); end if;
    if v_solved < v_min_q then v_block := array_append(v_block, 'questions'); end if;
    v_claimed := exists(select 1 from public.store_free_reward_claims where user_id = v_uid and reward_key = v_key);
    v_eligible := (cardinality(v_block) = 0);
    v_just := exists(
      select 1 from public.store_free_reward_claims
      where user_id = v_uid and reward_key = v_key and claimed_at > now() - interval '2 minutes'
    );
    v_arr := v_arr || jsonb_build_array(jsonb_build_object(
      'reward_key', v_key,
      'item_id', v_item,
      'item_name', v_item_row->>'name',
      'item_category', v_item_row->>'category',
      'item_rarity', v_item_row->>'rarity',
      'item_visual_key', v_item_row->>'visual_key',
      'item_image_url', v_item_row->>'image_url',
      'min_level', v_min_lvl,
      'min_xp', v_min_xp,
      'min_streak_days', v_min_streak,
      'min_total_seconds', v_min_secs,
      'min_solved_questions', v_min_q,
      'active', v_active,
      'eligible', v_eligible,
      'claimed', v_claimed,
      'just_granted', v_just,
      'blockers', to_jsonb(v_block),
      'can_claim', v_eligible and not v_claimed,
      'progress', jsonb_build_object(
        'level', jsonb_build_object('cur', coalesce(v_lvl, 1), 'target', v_min_lvl),
        'xp', jsonb_build_object('cur', coalesce(v_xp, 0), 'target', v_min_xp),
        'streak_days', jsonb_build_object('cur', v_streak, 'target', v_min_streak),
        'study_seconds', jsonb_build_object('cur', v_secs, 'target', v_min_secs),
        'solved_questions', jsonb_build_object('cur', v_solved, 'target', v_min_q)
      )
    ));
  end loop;
  return jsonb_build_object('ok', true, 'rewards', v_arr);
end $$;
revoke all on function public.store_my_free_rewards() from public, anon;
grant execute on function public.store_my_free_rewards() to authenticated;

-- 2.8 Admin: ödül kurallarını listeleme / kaydetme / silme
create or replace function public.store_free_reward_admin_list()
returns jsonb language plpgsql stable security definer set search_path=public as $$
declare
  v_cfg_all jsonb; v_key text; v_cfg jsonb; v_item uuid; v_item_row jsonb;
  v_arr jsonb := '[]'::jsonb;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  select value_json into v_cfg_all from public.app_config where key = 'store_free_rewards';
  if v_cfg_all is null or jsonb_typeof(v_cfg_all) <> 'object' then
    return jsonb_build_object('ok', true, 'rewards', '[]'::jsonb);
  end if;
  for v_key, v_cfg in select e.key, e.value from jsonb_each(v_cfg_all) e order by e.key loop
    continue when jsonb_typeof(v_cfg) <> 'object';
    begin
      v_item := (v_cfg->>'item_id')::uuid;
    exception when others then
      v_item := null;
    end;
    select to_jsonb(si) into v_item_row from public.store_items si where si.id = v_item;
    v_arr := v_arr || jsonb_build_array(jsonb_build_object(
      'reward_key', v_key,
      'item_id', v_item,
      'item_name', v_item_row->>'name',
      'item_category', v_item_row->>'category',
      'item_rarity', v_item_row->>'rarity',
      'item_visual_key', v_item_row->>'visual_key',
      'item_image_url', v_item_row->>'image_url',
      'item_active', coalesce((v_item_row->>'is_active')::boolean, false),
      'active', coalesce((v_cfg->>'active')::boolean, false),
      'min_level', coalesce((v_cfg->>'min_level')::int, 1),
      'min_xp', coalesce((v_cfg->>'min_xp')::bigint, 0),
      'min_streak_days', coalesce((v_cfg->>'min_streak_days')::int, 0),
      'min_total_seconds', coalesce((v_cfg->>'min_total_seconds')::bigint, 0),
      'min_solved_questions', coalesce((v_cfg->>'min_solved_questions')::bigint, 0),
      'claimed_count', (select count(*) from public.store_free_reward_claims c where c.reward_key = v_key)
    ));
  end loop;
  return jsonb_build_object('ok', true, 'rewards', v_arr);
end $$;
revoke all on function public.store_free_reward_admin_list() from public, anon;
grant execute on function public.store_free_reward_admin_list() to authenticated;

create or replace function public.store_free_reward_admin_save(
  p_reward_key text,
  p_item_id uuid,
  p_active boolean default true,
  p_min_level int default 1,
  p_min_xp bigint default 0,
  p_min_streak_days int default 0,
  p_min_total_seconds bigint default 0,
  p_min_solved_questions bigint default 0
) returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_key text := lower(trim(coalesce(p_reward_key,'')));
  v_cfg_all jsonb; v_obj jsonb; v_item jsonb;
  v_lvl int := greatest(coalesce(p_min_level, 1), 1);
  v_xp bigint := greatest(coalesce(p_min_xp, 0), 0);
  v_streak int := greatest(coalesce(p_min_streak_days, 0), 0);
  v_secs bigint := greatest(coalesce(p_min_total_seconds, 0), 0);
  v_q bigint := greatest(coalesce(p_min_solved_questions, 0), 0);
  v_active boolean := coalesce(p_active, true);
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if v_key !~ '^[a-z0-9][a-z0-9_]{1,59}$' then raise exception 'invalid_reward_key'; end if;
  select to_jsonb(si) into v_item from public.store_items si where si.id = p_item_id;
  if p_item_id is null or v_item is null then raise exception 'invalid_item'; end if;
  if v_lvl > 10000 or v_xp > 100000000 or v_streak > 100000 or v_secs > 1000000000 or v_q > 100000000 then
    raise exception 'invalid_thresholds';
  end if;
  if v_lvl <= 1 and v_xp = 0 and v_streak = 0 and v_secs = 0 and v_q = 0 then
    raise exception 'reward_condition_required';
  end if;

  select value_json into v_cfg_all from public.app_config where key = 'store_free_rewards' for update;
  if v_cfg_all is null or jsonb_typeof(v_cfg_all) <> 'object' then v_cfg_all := '{}'::jsonb; end if;
  v_obj := jsonb_build_object(
    'item_id', p_item_id, 'active', v_active,
    'min_level', v_lvl, 'min_xp', v_xp, 'min_streak_days', v_streak,
    'min_total_seconds', v_secs, 'min_solved_questions', v_q,
    'updated_at', now(), 'updated_by', auth.uid()
  );
  v_cfg_all := v_cfg_all || jsonb_build_object(v_key, v_obj);
  insert into public.app_config(key, value_json, updated_at, updated_by)
  values ('store_free_rewards', v_cfg_all, now(), auth.uid())
  on conflict (key) do update
    set value_json = excluded.value_json, updated_at = now(), updated_by = auth.uid();

  perform public.audit_log('store_reward_rule_save', null,
    'reward=' || v_key || ' item=' || p_item_id::text || ' active=' || v_active::text ||
    ' level=' || v_lvl::text || ' xp=' || v_xp::text || ' streak=' || v_streak::text ||
    ' secs=' || v_secs::text || ' questions=' || v_q::text);
  return jsonb_build_object('ok', true, 'reward_key', v_key, 'config', v_obj);
end $$;
revoke all on function public.store_free_reward_admin_save(text, uuid, boolean, int, bigint, int, bigint, bigint) from public, anon;
grant execute on function public.store_free_reward_admin_save(text, uuid, boolean, int, bigint, int, bigint, bigint) to authenticated;

create or replace function public.store_free_reward_admin_delete(p_reward_key text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_key text := trim(coalesce(p_reward_key,''));
  v_cfg_all jsonb;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if v_key = '' then raise exception 'reward_not_found'; end if;
  select value_json into v_cfg_all from public.app_config where key = 'store_free_rewards' for update;
  if v_cfg_all is null or jsonb_typeof(v_cfg_all) <> 'object' or not (v_cfg_all ? v_key) then
    raise exception 'reward_not_found';
  end if;
  update public.app_config
    set value_json = v_cfg_all - v_key, updated_at = now(), updated_by = auth.uid()
    where key = 'store_free_rewards';
  perform public.audit_log('store_reward_rule_delete', null, 'reward=' || v_key);
  return jsonb_build_object('ok', true, 'deleted', true, 'reward_key', v_key);
end $$;
revoke all on function public.store_free_reward_admin_delete(text) from public, anon;
grant execute on function public.store_free_reward_admin_delete(text) to authenticated;

-- 2.9 Admin: uygun tüm kullanıcılara ödülleri şimdi tanımla (toplu)
create or replace function public.store_rewards_admin_backfill()
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_before bigint; v_after bigint; v_processed int := 0; r record;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  select count(*) into v_before from public.store_free_reward_claims;
  for r in select id from public.profiles loop
    begin
      perform public.store_run_free_rewards(r.id);
      v_processed := v_processed + 1;
    exception when others then
      null;
    end;
  end loop;
  select count(*) into v_after from public.store_free_reward_claims;
  perform public.audit_log('store_reward_backfill', null,
    'processed=' || v_processed::text || ' granted=' || greatest(v_after - v_before, 0)::text);
  return jsonb_build_object('ok', true, 'processed', v_processed, 'granted', greatest(v_after - v_before, 0));
end $$;
revoke all on function public.store_rewards_admin_backfill() from public, anon;
grant execute on function public.store_rewards_admin_backfill() to authenticated;

-- 2.10 Tetikleyiciler
drop trigger if exists trg_store_rewards_profile on public.profiles;
create trigger trg_store_rewards_profile
  after insert or update of level, xp on public.profiles
  for each row execute function public.trg_store_rewards_profile();

-- Not: PostgreSQL gecis tablosunu (REFERENCING NEW TABLE) yalnizca TEK olayli
-- tetikleyicide kabul eder (0A000). Bu yuzden insert ve update ayri tetikleyicilerdir.
drop trigger if exists trg_store_rewards_sessions on public.study_sessions;
drop trigger if exists trg_store_rewards_sessions_ins on public.study_sessions;
drop trigger if exists trg_store_rewards_sessions_upd on public.study_sessions;
create trigger trg_store_rewards_sessions_ins
  after insert on public.study_sessions
  referencing new table as new_rows
  for each statement execute function public.trg_store_rewards_rows();
create trigger trg_store_rewards_sessions_upd
  after update on public.study_sessions
  referencing new table as new_rows
  for each statement execute function public.trg_store_rewards_rows();

-- question_bank tablosu ve gerekli kolonlar varsa tetikleyiciler eklenir.
do $$
begin
  if to_regclass('public.question_bank') is not null
     and exists (select 1 from information_schema.columns where table_schema='public' and table_name='question_bank' and column_name='user_id')
     and exists (select 1 from information_schema.columns where table_schema='public' and table_name='question_bank' and column_name='data') then
    execute 'drop trigger if exists trg_store_rewards_qbank on public.question_bank';
    execute 'drop trigger if exists trg_store_rewards_qbank_ins on public.question_bank';
    execute 'drop trigger if exists trg_store_rewards_qbank_upd on public.question_bank';
    execute 'create trigger trg_store_rewards_qbank_ins after insert on public.question_bank referencing new table as new_rows for each statement execute function public.trg_store_rewards_rows()';
    execute 'create trigger trg_store_rewards_qbank_upd after update on public.question_bank referencing new table as new_rows for each statement execute function public.trg_store_rewards_rows()';
    raise notice 'store_v4_stage3: question_bank odul tetikleyicisi eklendi';
  else
    raise notice 'store_v4_stage3: question_bank tablosu/kolonlari yok; soru hedefi tetikleyicisi atlandi (RPC kontrolu ve toplu uygulama yine calisir)';
  end if;
end $$;

-- 2.11 İlk kurulum tohumu: 4 örnek kural, eşleşen ürün varsa eklenir.
-- Yalnız bir kez çalışır (store_free_rewards_seed_v1). Admin sonradan
-- düzenleyip silebilir; silinen kural tekrar eklenmez.
do $$
declare
  v_cfg jsonb; v_seed jsonb; v_item uuid; v_key text;
begin
  select value_json into v_cfg from public.app_config where key = 'store_free_rewards';
  if v_cfg is null or jsonb_typeof(v_cfg) <> 'object' then v_cfg := '{}'::jsonb; end if;
  select value_json into v_seed from public.app_config where key = 'store_free_rewards_seed_v1';
  if v_seed is null or jsonb_typeof(v_seed) <> 'array' then v_seed := '[]'::jsonb; end if;

  -- Seviye 5 -> Buz Kristali çerçevesi
  v_key := 'level5_frost_frame';
  if not (v_cfg ? v_key) and not (v_seed ? v_key) then
    select si.id into v_item from public.store_items si
    where si.category = 'frame'
      and (lower(coalesce(si.visual_key,'')) = 'frame_frost'
           or lower(coalesce(si.visual_key,'')) like '%frost%'
           or lower(coalesce(si.name,'')) like '%buz kristal%'
           or lower(coalesce(si.name,'')) like '%frost%')
    order by (lower(coalesce(si.visual_key,'')) = 'frame_frost') desc, (si.is_active is true) desc, coalesce(si.sort_order,0) asc
    limit 1;
    if v_item is not null then
      v_cfg := v_cfg || jsonb_build_object(v_key, jsonb_build_object(
        'item_id', v_item, 'active', true, 'min_level', 5, 'min_xp', 0,
        'min_streak_days', 0, 'min_total_seconds', 0, 'min_solved_questions', 0, 'seeded', true));
      v_seed := v_seed || to_jsonb(v_key);
    end if;
  end if;

  -- Seviye 15 -> Altın Şafak rozeti
  v_key := 'level15_solar_badge';
  if not (v_cfg ? v_key) and not (v_seed ? v_key) then
    select si.id into v_item from public.store_items si
    where si.category = 'badge'
      and (lower(coalesce(si.visual_key,'')) = 'badge_solar'
           or lower(coalesce(si.visual_key,'')) like '%solar%'
           or lower(coalesce(si.name,'')) like '%alt%şafak%'
           or lower(coalesce(si.name,'')) like '%şafak%')
    order by (lower(coalesce(si.visual_key,'')) = 'badge_solar') desc, (si.is_active is true) desc, coalesce(si.sort_order,0) asc
    limit 1;
    if v_item is not null then
      v_cfg := v_cfg || jsonb_build_object(v_key, jsonb_build_object(
        'item_id', v_item, 'active', true, 'min_level', 15, 'min_xp', 0,
        'min_streak_days', 0, 'min_total_seconds', 0, 'min_solved_questions', 0, 'seeded', true));
      v_seed := v_seed || to_jsonb(v_key);
    end if;
  end if;

  -- 30 günlük seri -> Kraliyet isim efekti
  v_key := 'streak30_royal_name';
  if not (v_cfg ? v_key) and not (v_seed ? v_key) then
    select si.id into v_item from public.store_items si
    where si.category = 'name_effect'
      and (lower(coalesce(si.visual_key,'')) = 'name_effect_royal'
           or lower(coalesce(si.visual_key,'')) like '%royal%'
           or lower(coalesce(si.name,'')) like '%kraliyet%')
    order by (lower(coalesce(si.visual_key,'')) = 'name_effect_royal') desc, (si.is_active is true) desc, coalesce(si.sort_order,0) asc
    limit 1;
    if v_item is not null then
      v_cfg := v_cfg || jsonb_build_object(v_key, jsonb_build_object(
        'item_id', v_item, 'active', true, 'min_level', 1, 'min_xp', 0,
        'min_streak_days', 30, 'min_total_seconds', 0, 'min_solved_questions', 0, 'seeded', true));
      v_seed := v_seed || to_jsonb(v_key);
    end if;
  end if;

  -- 500 soru hedefi -> Zümrüt koleksiyon parçası
  v_key := 'solved500_emerald';
  if not (v_cfg ? v_key) and not (v_seed ? v_key) then
    select si.id into v_item from public.store_items si
    where si.category = 'collectible'
      and (lower(coalesce(si.visual_key,'')) = 'collectible_emerald'
           or lower(coalesce(si.visual_key,'')) like '%emerald%'
           or lower(coalesce(si.name,'')) like '%zümrüt%'
           or lower(coalesce(si.name,'')) like '%zumrut%')
    order by (lower(coalesce(si.visual_key,'')) = 'collectible_emerald') desc, (si.is_active is true) desc, coalesce(si.sort_order,0) asc
    limit 1;
    if v_item is not null then
      v_cfg := v_cfg || jsonb_build_object(v_key, jsonb_build_object(
        'item_id', v_item, 'active', true, 'min_level', 1, 'min_xp', 0,
        'min_streak_days', 0, 'min_total_seconds', 0, 'min_solved_questions', 500, 'seeded', true));
      v_seed := v_seed || to_jsonb(v_key);
    end if;
  end if;

  insert into public.app_config(key, value_json, updated_at)
  values ('store_free_rewards', v_cfg, now())
  on conflict (key) do update set value_json = excluded.value_json, updated_at = now();
  insert into public.app_config(key, value_json, updated_at)
  values ('store_free_rewards_seed_v1', v_seed, now())
  on conflict (key) do update set value_json = excluded.value_json, updated_at = now();
  raise notice 'store_v4_stage3: odul tohumu tamam (tanimli kural sayisi: %)', (select count(*) from jsonb_object_keys(v_cfg));
end $$;


-- ============================================================
-- 3) ADMIN MAĞAZA ALT BÖLÜMLERİ İÇİN RPC'LER
-- ============================================================

-- 3.1 Kullanıcı arama (kullanıcı adı / görünen ad / e-posta yoksa ad / UUID)
create or replace function public.admin_store_search_users(p_query text default null, p_limit int default 20)
returns jsonb language plpgsql stable security definer set search_path=public as $$
declare
  v_q text := lower(trim(coalesce(p_query,'')));
  v_lim int := least(greatest(coalesce(p_limit, 20), 1), 50);
  v_out jsonb;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if v_q = '' then return jsonb_build_object('ok', true, 'users', '[]'::jsonb); end if;

  select coalesce(jsonb_agg(x order by x->>'created_at' desc nulls last), '[]'::jsonb) into v_out
  from (
    select jsonb_build_object(
      'id', p.id, 'username', p.username, 'display_name', p.display_name,
      'level', p.level, 'xp', p.xp, 'coins', p.coins, 'role', p.role,
      'created_at', p.created_at,
      'inventory_count', (select count(*) from public.user_inventory ui where ui.user_id = p.id)
    ) as x
    from public.profiles p
    where lower(coalesce(p.username,'')) like '%' || v_q || '%'
       or lower(coalesce(p.display_name,'')) like '%' || v_q || '%'
       or p.id::text = v_q
    order by p.created_at desc nulls last
    limit v_lim
  ) q;
  return jsonb_build_object('ok', true, 'users', v_out);
end $$;
revoke all on function public.admin_store_search_users(text, int) from public, anon;
grant execute on function public.admin_store_search_users(text, int) to authenticated;

-- 3.2 Kullanıcı detayı: profil özeti, envanter, son satın almalar/hediyeler ve coin geçmişi
create or replace function public.admin_store_user_detail(p_user uuid)
returns jsonb language plpgsql stable security definer set search_path=public as $$
declare
  v_u jsonb; v_inv jsonb; v_pur jsonb; v_gift jsonb; v_coin jsonb;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if p_user is null then raise exception 'no_user'; end if;
  select to_jsonb(p) into v_u from (
    select id, username, display_name, level, xp, coins, role, created_at
    from public.profiles where id = p_user
  ) p;
  if v_u is null then raise exception 'no_user'; end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'item_id', ui.item_id, 'name', coalesce(si.name, ui.item_snapshot->>'name', 'Ürün'),
    'category', coalesce(si.category, ui.item_snapshot->>'category'),
    'rarity', coalesce(si.rarity, ui.item_snapshot->>'rarity', 'normal'),
    'source', ui.source
  )), '[]'::jsonb) into v_inv
  from public.user_inventory ui
  left join public.store_items si on si.id = ui.item_id
  where ui.user_id = p_user;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', sp.id, 'item_id', sp.item_id, 'item_name', coalesce(si.name, 'Ürün'),
    'payment_method', sp.payment_method, 'status', sp.status,
    'coin_paid', sp.coin_paid, 'created_at', sp.created_at
  ) order by sp.created_at desc nulls last), '[]'::jsonb) into v_pur
  from (
    select * from public.store_purchases where user_id = p_user order by created_at desc nulls last limit 15
  ) sp
  left join public.store_items si on si.id = sp.item_id;

  select coalesce(jsonb_agg(jsonb_build_object(
    'item_id', g.item_id, 'item_name', coalesce(si.name, 'Ürün'), 'reason', g.reason, 'created_at', g.created_at
  ) order by g.created_at desc nulls last), '[]'::jsonb) into v_gift
  from (
    select * from public.store_gifts where user_id = p_user order by created_at desc nulls last limit 15
  ) g
  left join public.store_items si on si.id = g.item_id;

  select coalesce(jsonb_agg(jsonb_build_object(
    'amount', t.amount, 'kind', t.kind, 'reason', t.reason, 'ref', t.ref,
    'balance_after', t.balance_after, 'created_at', t.created_at
  ) order by t.created_at desc nulls last), '[]'::jsonb) into v_coin
  from (
    select * from public.coin_transactions where user_id = p_user order by created_at desc nulls last limit 20
  ) t;

  return jsonb_build_object('ok', true, 'user', v_u, 'inventory', v_inv,
    'purchases', v_pur, 'gifts', v_gift, 'coin_history', v_coin);
end $$;
revoke all on function public.admin_store_user_detail(uuid) from public, anon;
grant execute on function public.admin_store_user_detail(uuid) to authenticated;

-- 3.3 İşlem geçmişi: admin_audit_log içinden mağaza/fotoğraf/ödül işlemleri
create or replace function public.admin_store_audit_log(p_action text default null, p_limit int default 50, p_offset int default 0)
returns jsonb language plpgsql stable security definer set search_path=public as $$
declare
  v_act text := lower(trim(coalesce(p_action,'')));
  v_lim int := least(greatest(coalesce(p_limit, 50), 1), 100);
  v_off int := greatest(coalesce(p_offset, 0), 0);
  v_actions text[] := array[
    'store_create_item','store_edit_item','store_purchase_cancel','store_gift_item',
    'store_remove_inventory','store_reward_claim','store_reward_auto','store_reward_rule_save',
    'store_reward_rule_delete','store_reward_backfill','store_photo_settings_save',
    'profile_bg_moderate','store_price_update','store_item_toggle','store_item_delete'
  ];
  v_out jsonb;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;

  with base as (
    select distinct on (l.id) l.id, l.actor_id, l.action, l.target_id, l.details, l.created_at,
           au.username as actor_username, au.display_name as actor_name,
           tp.username as target_username, tp.display_name as target_name
    from public.admin_audit_log l
    left join public.profiles au on au.id = l.actor_id
    left join public.profiles tp on tp.id = l.target_id
    where (v_act = '' or lower(l.action) = v_act)
      and (l.action = any(v_actions) or v_act <> '')
  ),
  filt as (
    select * from base
    where v_act = '' or lower(action) = v_act
    order by created_at desc
    limit v_lim offset v_off
  )
  select jsonb_build_object(
    'ok', true,
    'total', (select count(*) from base),
    'limit', v_lim, 'offset', v_off,
    'rows', coalesce((select jsonb_agg(jsonb_build_object(
      'id', f.id, 'actor_id', f.actor_id, 'actor_username', f.actor_username, 'actor_name', f.actor_name,
      'action', f.action, 'target_id', f.target_id,
      'target_username', f.target_username, 'target_name', f.target_name,
      'details', f.details, 'created_at', f.created_at
    ) order by f.created_at desc) from filt f), '[]'::jsonb)
  ) into v_out;
  return v_out;
end $$;
revoke all on function public.admin_store_audit_log(text, int, int) from public, anon;
grant execute on function public.admin_store_audit_log(text, int, int) to authenticated;


-- ============================================================
-- 4) SONUÇ
-- ============================================================
select 'store_v4_stage3 tamamlandi' as sonuc;


