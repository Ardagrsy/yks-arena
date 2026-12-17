/* YKS ARENA — Service Worker (PWA kabuğu).
 *
 * Amaç: uygulamanın kabuğunu (index.html, yazı tipleri, simgeler, mağaza görselleri, supabase istemcisi)
 * önbelleğe alıp yavaş/kesintili bağlantıda açılışı hızlandırmak. Uygulama çevrimdışı çalışmaz;
 * veriler her zaman Supabase'den gelir.
 *
 * Kurallar:
 *  - Yalnızca aynı kaynaklı GET istekleri ele alınır. Supabase (REST/Realtime/Auth) ve diğer dış
 *    kaynaklara hiç dokunulmaz.
 *  - Sayfa gezinmeleri (index.html) DAİMA ağ öncelikli: çevrimiçiyken eski sürüm asla gösterilmez;
 *    ağ yoksa son başarılı kopya açılır.
 *  - /assets/ ve /vendor/ altındaki statik dosyalar önbellek öncelikli, arka planda tazelenir.
 *  - Sürüm değişince (VERSION) eski önbellekler silinir.
 */
const VERSION = 'yks-arena-v1';
const CACHE = VERSION;
const SHELL = [
  'index.html',
  'manifest.webmanifest',
  'assets/fonts/montserrat.css',
  'assets/fonts/montserrat-latin.woff2',
  'assets/fonts/montserrat-latin-ext.woff2',
  'assets/icons/icon-192.png',
  'assets/icons/icon-512.png',
  'assets/icons/icon-512-maskable.png',
  'assets/icons/favicon-32.png',
  'vendor/supabase.js'
];

const scopeUrl = (rel) => new URL(rel, self.registration.scope).href;
const isStaticAsset = (pathname) => /\/assets\//.test(pathname) || /\/vendor\//.test(pathname);

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE)
      .then((cache) => Promise.all(SHELL.map((rel) =>
        cache.add(new Request(scopeUrl(rel), { cache: 'reload' })).catch(() => null)
      )))
      .catch(() => null)
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((k) => k !== CACHE).map((k) => caches.delete(k))))
      .catch(() => null)
      .then(() => self.clients.claim())
  );
});

async function networkFirstPage(request) {
  const cache = await caches.open(CACHE);
  try {
    const res = await fetch(request);
    if (res && res.ok && res.type === 'basic') cache.put(scopeUrl('index.html'), res.clone()).catch(() => null);
    return res;
  } catch (_) {
    const hit = await cache.match(scopeUrl('index.html'));
    if (hit) return hit;
    return new Response('<!DOCTYPE html><meta charset="utf-8"><title>YKS ARENA</title><body style="background:#050B14;color:#fff;font-family:sans-serif;text-align:center;padding:48px 20px">İnternet bağlantısı yok. Bağlandığınızda tekrar deneyin.</body>', {
      status: 503, headers: { 'Content-Type': 'text/html; charset=utf-8' }
    });
  }
}

async function staleWhileRevalidate(request) {
  const cache = await caches.open(CACHE);
  const hit = await cache.match(request);
  const fresh = fetch(request).then((res) => {
    if (res && res.ok && res.type === 'basic') cache.put(request, res.clone()).catch(() => null);
    return res;
  }).catch(() => null);
  return hit || (await fresh) || Response.error();
}

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') return;
  let url;
  try { url = new URL(request.url); } catch (_) { return; }
  if (url.origin !== self.location.origin) return; /* Supabase ve diğer dış kaynaklar: dokunma */
  if (request.headers.has('range')) return;        /* parçalı medya istekleri: dokunma */

  if (request.mode === 'navigate') {
    event.respondWith(networkFirstPage(request));
    return;
  }
  if (isStaticAsset(url.pathname)) {
    event.respondWith(staleWhileRevalidate(request));
    return;
  }
  /* diğer aynı kaynaklı dosyalar (manifest, sw.js vb.): ağ öncelikli, yoksa önbellek */
  event.respondWith(
    fetch(request)
      .then((res) => {
        if (res && res.ok && res.type === 'basic') {
          const copy = res.clone();
          caches.open(CACHE).then((c) => c.put(request, copy)).catch(() => null);
        }
        return res;
      })
      .catch(() => caches.match(request).then((hit) => hit || Response.error()))
  );
});
