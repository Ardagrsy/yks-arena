// Supabase Edge Function: iap-verify
// Yalnızca sunucu tarafında (Deno.env) saklanan Supabase Secrets kullanır.
// SUPABASE_SERVICE_ROLE_KEY, GOOGLE_PLAY_SERVICE_ACCOUNT_JSON ve APPLE_IAP_SHARED_SECRET
// hiçbir zaman istemciye, mobil pakete veya yanıta yazılmaz.

const DEFAULT_SUPABASE_URL = 'https://asmqlxnlftwshlprdfus.supabase.co';
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const PRODUCT_ID_RE = /^[a-zA-Z0-9._-]{2,140}$/;

function isAllowedOrigin(origin: string | null): boolean {
  if (!origin) return true; // Doğrudan native / sunucu istekleri
  try {
    const u = new URL(origin);
    const full = `${u.protocol}//${u.hostname}${u.port ? ':' + u.port : ''}`;
    if (
      full === 'https://localhost' ||
      full === 'http://localhost' ||
      full === 'capacitor://localhost' ||
      /^http:\/\/localhost:\d+$/.test(full)
    ) {
      return true;
    }
    const h = u.hostname.toLowerCase();
    if (
      h === 'yksarena.app' ||
      h.endsWith('.yksarena.app') ||
      h.endsWith('.run.app') ||
      h.endsWith('.googleusercontent.com') ||
      h.endsWith('.scf.usercontent.goog')
    ) {
      return true;
    }
    const extra = (Deno.env.get('ALLOWED_ORIGINS') || '')
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean);
    if (extra.includes(u.origin)) return true;
  } catch {
    return false;
  }
  return false;
}

function corsHeaders(req: Request): Record<string, string> {
  const origin = req.headers.get('origin');
  const headers: Record<string, string> = {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
    'X-Content-Type-Options': 'nosniff',
    'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Vary': 'Origin'
  };
  if (origin && isAllowedOrigin(origin)) {
    headers['Access-Control-Allow-Origin'] = origin;
  }
  return headers;
}

function jsonResponse(req: Request, status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: corsHeaders(req)
  });
}

function base64UrlEncodeBytes(bytes: Uint8Array): string {
  let bin = '';
  for (let i = 0; i < bytes.length; i++) {
    bin += String.fromCharCode(bytes[i]);
  }
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/g, '');
}

function base64UrlEncodeText(str: string): string {
  return base64UrlEncodeBytes(new TextEncoder().encode(str));
}

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const cleaned = pem
    .replace(/-----BEGIN PRIVATE KEY-----/g, '')
    .replace(/-----END PRIVATE KEY-----/g, '')
    .replace(/\s+/g, '');
  const bin = atob(cleaned);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) {
    bytes[i] = bin.charCodeAt(i);
  }
  return bytes.buffer;
}

async function sha256Hex(input: string): Promise<string> {
  const buf = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(input));
  return Array.from(new Uint8Array(buf))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

function hasGooglePlayCreds(): boolean {
  const raw = (Deno.env.get('GOOGLE_PLAY_SERVICE_ACCOUNT_JSON') || '').trim();
  if (!raw.startsWith('{')) return false;
  try {
    const sa = JSON.parse(raw);
    return Boolean(sa && typeof sa.client_email === 'string' && typeof sa.private_key === 'string');
  } catch {
    return false;
  }
}

function hasAppleSecret(): boolean {
  return Boolean((Deno.env.get('APPLE_IAP_SHARED_SECRET') || '').trim());
}

async function getGooglePlayAccessToken(saJsonRaw: string): Promise<string> {
  const sa = JSON.parse(saJsonRaw);
  const tokenUri = typeof sa.token_uri === 'string' && sa.token_uri.startsWith('https://oauth2.googleapis.com/')
    ? sa.token_uri
    : 'https://oauth2.googleapis.com/token';

  const now = Math.floor(Date.now() / 1000);
  const header = base64UrlEncodeText(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claim = base64UrlEncodeText(JSON.stringify({
    iss: sa.client_email,
    scope: 'https://www.googleapis.com/auth/androidpublisher',
    aud: tokenUri,
    iat: now,
    exp: now + 3600
  }));
  const signingInput = `${header}.${claim}`;

  const cryptoKey = await crypto.subtle.importKey(
    'pkcs8',
    pemToArrayBuffer(String(sa.private_key)),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign']
  );
  const sigBuf = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    cryptoKey,
    new TextEncoder().encode(signingInput)
  );
  const assertion = `${signingInput}.${base64UrlEncodeBytes(new Uint8Array(sigBuf))}`;

  const tokenRes = await fetch(tokenUri, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion
    })
  });
  const tokenJson = await tokenRes.json().catch(() => ({}));
  if (!tokenRes.ok || !tokenJson.access_token) {
    throw new Error('google_oauth_failed');
  }
  return String(tokenJson.access_token);
}

async function verifyGooglePlayReceipt(opts: {
  packageName: string;
  productId: string;
  purchaseToken: string;
}) {
  const saRaw = Deno.env.get('GOOGLE_PLAY_SERVICE_ACCOUNT_JSON') || '';
  const accessToken = await getGooglePlayAccessToken(saRaw);
  const url =
    `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${encodeURIComponent(opts.packageName)}` +
    `/purchases/products/${encodeURIComponent(opts.productId)}/tokens/${encodeURIComponent(opts.purchaseToken)}`;

  const res = await fetch(url, {
    headers: { Authorization: `Bearer ${accessToken}` }
  });
  const data = await res.json().catch(() => ({}));

  // purchaseState: 0 = Purchased, 1 = Canceled, 2 = Pending
  if (!res.ok || Number(data.purchaseState) !== 0) {
    return {
      verified: false,
      reason: 'google_purchase_not_valid',
      txId: '',
      receiptHash: '',
      raw: {}
    };
  }

  const txId = String(data.orderId || opts.purchaseToken).slice(0, 180);
  const receiptHash = await sha256Hex(`android:${opts.productId}:${opts.purchaseToken}`);

  return {
    verified: true,
    reason: '',
    txId,
    receiptHash,
    raw: {
      orderId: data.orderId || null,
      purchaseTimeMillis: data.purchaseTimeMillis || null,
      purchaseState: data.purchaseState,
      acknowledgementState: data.acknowledgementState ?? null
    }
  };
}

async function verifyAppleReceipt(opts: {
  bundleId: string;
  productId: string;
  receiptData: string;
  transactionId?: string;
}) {
  const sharedSecret = (Deno.env.get('APPLE_IAP_SHARED_SECRET') || '').trim();
  const postApple = async (endpoint: string) => {
    const res = await fetch(endpoint, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        'receipt-data': opts.receiptData,
        password: sharedSecret,
        'exclude-old-transactions': true
      })
    });
    return res.json().catch(() => ({}));
  };

  let data = await postApple('https://buy.itunes.apple.com/verifyReceipt');
  // Apple 21007: Sandbox makbuzu production endpoint'ine geldiyse sandbox'ta doğrula
  if (Number(data.status) === 21007) {
    data = await postApple('https://sandbox.itunes.apple.com/verifyReceipt');
  }

  if (Number(data.status) !== 0 || !data.receipt || data.receipt.bundle_id !== opts.bundleId) {
    return {
      verified: false,
      reason: 'apple_receipt_invalid',
      txId: '',
      receiptHash: '',
      raw: {}
    };
  }

  const inApps = Array.isArray(data.receipt.in_app) ? data.receipt.in_app : [];
  const matched = inApps.find((x: Record<string, unknown>) =>
    x &&
    x.product_id === opts.productId &&
    !x.cancellation_date_ms &&
    (!opts.transactionId ||
      x.transaction_id === opts.transactionId ||
      x.original_transaction_id === opts.transactionId)
  );

  if (!matched) {
    return {
      verified: false,
      reason: 'apple_product_mismatch',
      txId: '',
      receiptHash: '',
      raw: {}
    };
  }

  const txId = String(matched.transaction_id || matched.original_transaction_id || opts.transactionId || '').slice(0, 180);
  if (!txId) {
    return {
      verified: false,
      reason: 'apple_missing_transaction_id',
      txId: '',
      receiptHash: '',
      raw: {}
    };
  }
  const receiptHash = await sha256Hex(`ios:${opts.productId}:${txId}`);

  return {
    verified: true,
    reason: '',
    txId,
    receiptHash,
    raw: {
      product_id: matched.product_id,
      transaction_id: matched.transaction_id,
      original_transaction_id: matched.original_transaction_id || null,
      purchase_date_ms: matched.purchase_date_ms || null
    }
  };
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get('origin');
  if (origin && !isAllowedOrigin(origin)) {
    return new Response(JSON.stringify({ ok: false, error: 'origin_not_allowed' }), {
      status: 403,
      headers: { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' }
    });
  }

  if (req.method === 'OPTIONS') {
    return new Response(null, { status: 204, headers: corsHeaders(req) });
  }

  const serviceKey = (Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') || '').trim();
  const supabaseUrl = (Deno.env.get('SUPABASE_URL') || DEFAULT_SUPABASE_URL).replace(/\/+$/, '');
  const anonKey = (Deno.env.get('SUPABASE_ANON_KEY') || '').trim();
  const playPackage = (Deno.env.get('GOOGLE_PLAY_PACKAGE_NAME') || 'com.yksarena.app').trim();
  const appleBundleId = (Deno.env.get('APPLE_BUNDLE_ID') || playPackage).trim();

  if (req.method === 'GET') {
    return jsonResponse(req, 200, {
      ok: true,
      mode: 'supabase_edge_function',
      serviceRoleConfigured: Boolean(serviceKey),
      googleConfigured: hasGooglePlayCreds(),
      appleConfigured: hasAppleSecret()
    });
  }

  if (req.method !== 'POST') {
    return jsonResponse(req, 405, { ok: false, error: 'method_not_allowed' });
  }

  try {
    const body = await req.json().catch(() => null);
    if (!body || typeof body !== 'object') {
      return jsonResponse(req, 400, { ok: false, error: 'invalid_json', message: 'Geçersiz istek gövdesi.' });
    }

    if (body.action === 'status') {
      return jsonResponse(req, 200, {
        ok: true,
        mode: 'supabase_edge_function',
        serviceRoleConfigured: Boolean(serviceKey),
        googleConfigured: hasGooglePlayCreds(),
        appleConfigured: hasAppleSecret()
      });
    }

    // Fail-closed: SUPABASE_SERVICE_ROLE_KEY olmadan işlem yapılmaz
    if (!serviceKey) {
      return jsonResponse(req, 503, {
        ok: false,
        error: 'billing_server_not_configured',
        message: 'Sunucu ödeme doğrulama anahtarı (SUPABASE_SERVICE_ROLE_KEY) henüz yapılandırılmadı; ürün tanımlanmadı.'
      });
    }

    // 1. Kullanıcı JWT doğrulaması (istemcinin gönderdiği hiçbir user_id alanına güvenilmez)
    const authHeader = String(req.headers.get('authorization') || '');
    const jwt = authHeader.startsWith('Bearer ') ? authHeader.slice(7).trim() : '';
    if (!jwt) {
      return jsonResponse(req, 401, { ok: false, error: 'auth_required', message: 'Oturum doğrulaması gerekli.' });
    }

    const userRes = await fetch(`${supabaseUrl}/auth/v1/user`, {
      headers: {
        apikey: anonKey || serviceKey,
        Authorization: `Bearer ${jwt}`
      }
    });
    if (!userRes.ok) {
      return jsonResponse(req, 401, { ok: false, error: 'invalid_session', message: 'Kullanıcı oturumu doğrulanamadı.' });
    }
    const userObj = await userRes.json().catch(() => null);
    const userId = userObj && typeof userObj.id === 'string' ? userObj.id : '';
    if (!UUID_RE.test(userId)) {
      return jsonResponse(req, 401, { ok: false, error: 'invalid_user', message: 'Kullanıcı kimliği doğrulanamadı.' });
    }

    // 2. İstek alanlarını doğrula
    const purchaseId = body.purchaseId ? String(body.purchaseId).trim() : '';
    const itemId = String(body.itemId || '').trim();
    const platform = String(body.platform || '').trim();
    const productId = String(body.productId || '').trim();
    const transactionId = body.transactionId ? String(body.transactionId).trim() : '';
    const receiptData = body.receiptData ? String(body.receiptData).trim() : '';
    const purchaseToken = body.purchaseToken ? String(body.purchaseToken).trim() : '';

    if (!UUID_RE.test(itemId) || (purchaseId && !UUID_RE.test(purchaseId))) {
      return jsonResponse(req, 400, { ok: false, error: 'invalid_item_id', message: 'Geçersiz ürün veya işlem kimliği.' });
    }
    if (platform !== 'android' && platform !== 'ios') {
      return jsonResponse(req, 400, { ok: false, error: 'invalid_platform', message: 'Geçersiz ödeme platformu.' });
    }
    if (!PRODUCT_ID_RE.test(productId)) {
      return jsonResponse(req, 400, { ok: false, error: 'invalid_product_id', message: 'Geçersiz mağaza ürün kodu.' });
    }

    const srHeaders = {
      'Content-Type': 'application/json',
      apikey: serviceKey,
      Authorization: `Bearer ${serviceKey}`
    };

    // 3. Ürünü, SKU eşleşmesini ve bekleyen ödeme niyetini veritabanından doğrula
    const itemRes = await fetch(
      `${supabaseUrl}/rest/v1/store_items?id=eq.${itemId}&select=id,slug,name,price_try,iap_enabled,iap_product_id_android,iap_product_id_ios,is_active,archived`,
      { headers: srHeaders }
    );
    const itemRows = await itemRes.json().catch(() => []);
    const dbItem = Array.isArray(itemRows) ? itemRows[0] : null;
    if (!itemRes.ok || !dbItem || dbItem.archived || !dbItem.is_active || !dbItem.iap_enabled || Number(dbItem.price_try) <= 0) {
      return jsonResponse(req, 400, { ok: false, error: 'item_unavailable', message: 'Ürün gerçek para ile satışa açık değil.' });
    }

    const expectedSku = platform === 'ios'
      ? String(dbItem.iap_product_id_ios || '').trim()
      : String(dbItem.iap_product_id_android || '').trim();
    if (!expectedSku) {
      return jsonResponse(req, 400, {
        ok: false,
        error: 'iap_sku_not_configured',
        message: 'Bu ürün için bu platformda mağaza SKU kimliği tanımlanmamış; satın alma kapalı.'
      });
    }
    if (productId !== expectedSku) {
      return jsonResponse(req, 400, {
        ok: false,
        error: 'product_sku_mismatch',
        message: 'Mağaza ürün kodu seçilen ürünle eşleşmiyor.'
      });
    }

    const invRes = await fetch(
      `${supabaseUrl}/rest/v1/user_inventory?user_id=eq.${userId}&item_id=eq.${itemId}&select=id&limit=1`,
      { headers: srHeaders }
    );
    const invRows = await invRes.json().catch(() => []);
    if (invRes.ok && Array.isArray(invRows) && invRows.length > 0) {
      return jsonResponse(req, 409, { ok: false, error: 'already_owned', message: 'Bu ürüne zaten sahipsin.' });
    }

    const expectedMethod = platform === 'ios' ? 'apple_iap' : 'google_play';
    let lockedSku = expectedSku;
    let expectedTry = Number(dbItem.price_try);
    if (purchaseId) {
      const purRes = await fetch(
        `${supabaseUrl}/rest/v1/store_purchases?id=eq.${purchaseId}&select=id,user_id,item_id,payment_method,status,try_paid,expected_sku&limit=1`,
        { headers: srHeaders }
      );
      const purRows = await purRes.json().catch(() => []);
      const pur = Array.isArray(purRows) ? purRows[0] : null;
      if (
        !purRes.ok ||
        !pur ||
        pur.user_id !== userId ||
        pur.item_id !== itemId ||
        pur.payment_method !== expectedMethod ||
        pur.status !== 'pending'
      ) {
        return jsonResponse(req, 400, {
          ok: false,
          error: 'invalid_purchase_intent',
          message: 'Bekleyen ödeme kaydı geçersiz veya daha önce sonuçlandırılmış.'
        });
      }
      if (pur.expected_sku && String(pur.expected_sku).trim()) {
        lockedSku = String(pur.expected_sku).trim();
      }
      if (productId !== lockedSku) {
        return jsonResponse(req, 400, {
          ok: false,
          error: 'product_sku_mismatch',
          message: 'Mağaza ürün kodu başlatılan ödeme kaydıyla eşleşmiyor.'
        });
      }
      if (pur.try_paid !== null && pur.try_paid !== undefined && Number(pur.try_paid) > 0) {
        expectedTry = Number(pur.try_paid);
      }
    }

    // 4. Gerçek Mağaza Sunucusundan Makbuz Doğrulama (Asla istemci beyanına güvenme)
    let verification: { verified: boolean; reason: string; txId: string; receiptHash: string; raw: Record<string, unknown> };
    if (platform === 'android') {
      if (!hasGooglePlayCreds()) {
        return jsonResponse(req, 503, {
          ok: false,
          error: 'google_billing_not_configured',
          message: 'Google Play sunucu doğrulaması yapılandırılmamış; ödeme onaylanmadı.'
        });
      }
      if (!purchaseToken || purchaseToken.length > 2048) {
        return jsonResponse(req, 400, { ok: false, error: 'missing_purchase_token', message: 'Google Play satın alma jetonu eksik veya geçersiz.' });
      }
      verification = await verifyGooglePlayReceipt({
        packageName: playPackage,
        productId,
        purchaseToken
      });
    } else {
      if (!hasAppleSecret()) {
        return jsonResponse(req, 503, {
          ok: false,
          error: 'apple_billing_not_configured',
          message: 'Apple App Store sunucu doğrulaması yapılandırılmamış; ödeme onaylanmadı.'
        });
      }
      if (!receiptData || receiptData.length > 250000) {
        return jsonResponse(req, 400, { ok: false, error: 'missing_receipt_data', message: 'App Store ödeme makbuzu eksik veya geçersiz.' });
      }
      verification = await verifyAppleReceipt({
        bundleId: appleBundleId,
        productId,
        receiptData,
        transactionId
      });
    }

    if (!verification || !verification.verified) {
      return jsonResponse(req, 402, {
        ok: false,
        error: (verification && verification.reason) || 'receipt_verification_failed',
        message: 'Ödeme makbuzu mağaza tarafından doğrulanamadı; ürün tanımlanmadı.'
      });
    }

    // 5. Yalnızca doğrulanmış makbuz sonrası service_role ile envantere işle
    const rpcRes = await fetch(`${supabaseUrl}/rest/v1/rpc/store_complete_verified_iap`, {
      method: 'POST',
      headers: srHeaders,
      body: JSON.stringify({
        p_user_id: userId,
        p_item_id: itemId,
        p_payment_method: expectedMethod,
        p_platform_tx_id: verification.txId,
        p_try_paid: expectedTry,
        p_receipt: verification.raw || {},
        p_purchase_id: purchaseId || null,
        p_receipt_hash: verification.receiptHash || null,
        p_expected_sku: lockedSku
      })
    });
    const rpcBody = await rpcRes.json().catch(() => ({}));
    if (!rpcRes.ok) {
      const errMsg = String((rpcBody && rpcBody.message) || 'store_grant_failed');
      if (/receipt_already_used|duplicate key/i.test(errMsg)) {
        return jsonResponse(req, 409, {
          ok: false,
          error: 'receipt_already_used',
          message: 'Bu ödeme makbuzu daha önce kullanılmış; tekrar tanımlanamaz.'
        });
      }
      if (/already_owned/i.test(errMsg)) {
        return jsonResponse(req, 409, {
          ok: false,
          error: 'already_owned',
          message: 'Bu ürüne zaten sahipsin.'
        });
      }
      if (/iap_price_mismatch/i.test(errMsg)) {
        return jsonResponse(req, 409, {
          ok: false,
          error: 'iap_price_mismatch',
          message: 'Ürün fiyatı değiştiği için ödeme kaydı doğrulanamadı; ürün tanımlanmadı.'
        });
      }
      if (/product_sku_mismatch/i.test(errMsg)) {
        return jsonResponse(req, 400, {
          ok: false,
          error: 'product_sku_mismatch',
          message: 'Mağaza ürün kodu başlatılan ödeme kaydıyla eşleşmiyor.'
        });
      }
      if (/iap_sku_not_configured/i.test(errMsg)) {
        return jsonResponse(req, 400, {
          ok: false,
          error: 'iap_sku_not_configured',
          message: 'Bu ürün için mağaza SKU kimliği tanımlı değil.'
        });
      }
      if (/pending_purchase_mismatch/i.test(errMsg)) {
        return jsonResponse(req, 400, {
          ok: false,
          error: 'pending_purchase_mismatch',
          message: 'Bekleyen ödeme niyeti ile doğrulanmak istenen işlem eşleşmedi.'
        });
      }
      return jsonResponse(req, 400, {
        ok: false,
        error: errMsg,
        message: 'Doğrulanmış ürün hesaba işlenemedi.'
      });
    }

    return jsonResponse(req, 200, { ok: true, result: rpcBody });
  } catch (err) {
    console.error('[iap-verify] error:', err instanceof Error ? err.message : String(err));
    return jsonResponse(req, 500, {
      ok: false,
      error: 'iap_verify_error',
      message: 'Ödeme doğrulama sırasında sunucu hatası oluştu.'
    });
  }
});
