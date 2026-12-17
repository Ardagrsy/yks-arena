-- ============================================================
-- OKUMA PARÇASI (OTOMATİK ÜRETİLDİ) — ÇALIŞTIRILMAZ
-- Kaynak: supabase/migrations/20261216_store_v4_stage2.sql
-- Bu parça tek başına çalıştırılmaz; tam dosya tek transaction'da çalıştırılır.
-- ============================================================

-- ============================================================
-- 5) GÜVENLİ SATIN ALMA İPTALİ + COIN İADESİ
-- ============================================================
-- * Yalnızca admin; satır FOR UPDATE ile kilitlenir (atomik).
-- * Yalnızca tamamlanmış COIN satın alması iade edilir; IAP (Google Play /
--   App Store) iadeleri bu taslakta BLOKLANIR (not_refundable_iap). Gerçek para
--   iadesi ilgili mağaza konsolundan yapılır; RPC sahte IAP iadesi üretmez.
-- * Coin iadesi profiles.coins + coin_transactions(kind='store_refund',
--   ref='store_refund:<purchase_id>') ile yapılır; coin_tx_idem tekil indeksi
--   çift iadeyi veritabanı seviyesinde de engeller.
-- * Satın alma satırı SİLİNMEZ; status='refunded' + iptal/iade alanları yazılır.
-- * Envanter yalnızca ürünün başka bir kaynağı (başka tamamlanmış satın alma,
--   hediye, ücretsiz ödül) yoksa kaldırılır; kuşanılmışsa yuvadan çıkarılır.

drop function if exists public.admin_store_cancel_purchase(uuid, text);
create function public.admin_store_cancel_purchase(p_purchase_id uuid, p_reason text default null)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_row public.store_purchases%rowtype;
  v_src text; v_status text; v_reason text;
  v_uid uuid; v_item uuid;
  v_amt bigint; v_bal bigint; v_new bigint; v_check bigint;
  v_ref text;
  v_other_src boolean := false;
  v_removed boolean := false;
  v_eq jsonb; v_keys text[]; v_key text; v_val jsonb; v_uneq text := null;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if p_purchase_id is null then raise exception 'purchase_not_found'; end if;

  -- Guard'lar yalnız yetki doğrulandıktan sonra, transaction-local açılır.
  perform set_config('yks.coin_rpc','on',true);
  perform set_config('yks.cosmetic_rpc','on',true);

  select * into v_row from public.store_purchases where id = p_purchase_id for update;
  if not found then raise exception 'purchase_not_found'; end if;
  v_uid := v_row.user_id;
  v_item := v_row.item_id;
  v_status := lower(coalesce(v_row.status,'completed'));
  -- Canlıda payment_method NOT NULL'dır (coin / google_play / apple_iap).
  v_src := lower(coalesce(v_row.payment_method,''));
  v_reason := coalesce(nullif(trim(coalesce(p_reason,'')),''), 'admin_cancel');
  v_ref := 'store_refund:' || p_purchase_id::text;

  -- Idempotent: daha önce iade edilmişse çift iade etmez
  if v_status in ('cancelled','canceled','refunded') then
    if exists(select 1 from public.coin_transactions where user_id = v_uid and kind = 'store_refund' and ref = v_ref) then
      select coins into v_bal from public.profiles where id = v_uid;
      return jsonb_build_object('ok', true, 'already', true, 'purchase_id', p_purchase_id,
        'refunded', 0, 'new_balance', v_bal, 'removed_inventory', false);
    end if;
    raise exception 'already_cancelled';
  end if;

  -- Gerçek para (IAP) satırları ASLA coin iadesine dönüşmez; yalnızca
  -- payment_method='coin' satırı iade edilir.
  if v_src in ('google_play','apple_iap','app_store','apple') or v_src like 'iap%' then
    raise exception 'not_refundable_iap';
  end if;
  if v_src <> 'coin' then raise exception 'not_refundable'; end if;
  if v_status <> 'completed' then raise exception 'not_refundable'; end if;

  -- Yalnızca coin_paid (coin cinsinden, bigint) iade edilir.
  -- try_paid TL tutarıdır; iade hesabına asla girmez.
  v_amt := coalesce(v_row.coin_paid, 0);
  if v_amt <= 0 then raise exception 'not_refundable'; end if;

  -- Coin iadesi (kilit + yaz + doğrula). Profil satırı burada kilitlenir;
  -- envanter/equipped işlemleri de aynı kilit altında yapılır.
  select coins into v_bal from public.profiles where id = v_uid for update;
  if not found or v_bal is null then raise exception 'no_user'; end if;
  v_new := v_bal + v_amt;
  update public.profiles set coins = v_new where id = v_uid;
  select coins into v_check from public.profiles where id = v_uid;
  if v_check is distinct from v_new then raise exception 'coin_write_failed expected=% actual=%', v_new, v_check; end if;
  insert into public.coin_transactions(user_id, amount, kind, ref, reason, actor_id, balance_after)
  values (v_uid, v_amt, 'store_refund', v_ref, left(v_reason, 200), auth.uid(), v_new);

  -- Envanter: ürün başka bir kaynaktan da sahipleniliyor mu?
  if v_item is not null then
    select
      exists(
        select 1 from public.store_purchases sp
        where sp.user_id = v_uid and sp.item_id = v_item and sp.id <> p_purchase_id
          and lower(coalesce(to_jsonb(sp)->>'status','completed')) not in ('cancelled','canceled','refunded','failed')
      )
      or exists(select 1 from public.store_gifts g where g.user_id = v_uid and g.item_id = v_item)
      or exists(select 1 from public.store_free_reward_claims c where c.user_id = v_uid and c.item_id = v_item)
    into v_other_src;

    if not v_other_src then
      delete from public.user_inventory where user_id = v_uid and item_id = v_item;
      if found then v_removed := true; end if;

      select equipped_cosmetics into v_eq from public.profiles where id = v_uid for update;
      if v_eq is not null and jsonb_typeof(v_eq) = 'object' then
        v_keys := array(select jsonb_object_keys(v_eq));
        foreach v_key in array v_keys loop
          v_val := v_eq -> v_key;
          -- Canlı biçim: {"item_id": "<uuid>", ...} nesnesi.
          -- Geriye dönük uyum: eski düz string/sayı değerler de eşleştirilir.
          if (jsonb_typeof(v_val) = 'object' and (v_val ->> 'item_id') = v_item::text)
             or (jsonb_typeof(v_val) in ('string','number') and (v_val #>> '{}') = v_item::text) then
            v_eq := v_eq - v_key;
            v_uneq := v_key;
          end if;
        end loop;
        if v_uneq is not null then
          update public.profiles set equipped_cosmetics = v_eq where id = v_uid;
        end if;
      end if;
    end if;
  end if;

  update public.store_purchases
    set status = 'refunded',
        cancelled_at = now(),
        cancelled_by = auth.uid(),
        cancel_reason = left(v_reason, 200),
        refunded_at = now(),
        refund_amount = v_amt
    where id = p_purchase_id;

  perform public.audit_log('store_purchase_cancel', v_uid,
    'purchase=' || p_purchase_id::text || ' item=' || coalesce(v_item::text,'-') ||
    ' refund=' || v_amt::text || ' removed_inventory=' || v_removed::text ||
    ' kept_other_source=' || v_other_src::text || ' unequipped=' || coalesce(v_uneq,'-') ||
    ' reason=' || v_reason);

  return jsonb_build_object(
    'ok', true, 'already', false, 'purchase_id', p_purchase_id,
    'user_id', v_uid, 'item_id', v_item,
    'refunded', v_amt, 'new_balance', v_new,
    'removed_inventory', v_removed, 'kept_other_source', v_other_src,
    'unequipped_slot', v_uneq
  );
end $$;
revoke all on function public.admin_store_cancel_purchase(uuid, text) from public, anon;
grant execute on function public.admin_store_cancel_purchase(uuid, text) to authenticated;


