import express from 'express';
import path from 'path';
import { fileURLToPath } from 'url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const app = express();
const PORT = Number(process.env.PORT) || 3000;
app.disable('x-powered-by');

const appHost = (() => {
  try {
    return process.env.APP_URL ? new URL(process.env.APP_URL).hostname.toLowerCase() : '';
  } catch {
    return '';
  }
})();
const isAiStudioRuntime =
  /^ais-(dev|pre)-/.test(appHost) ||
  appHost.endsWith('.scf.usercontent.goog') ||
  appHost.endsWith('.googleusercontent.com');
const isPreviewEnv =
  process.env.NODE_ENV !== 'production' ||
  process.env.ALLOW_PREVIEW_FRAME === 'true' ||
  isAiStudioRuntime;

const CSP_BASE =
  "default-src 'self'; " +
  "script-src 'self' 'unsafe-inline' https://cdn.jsdelivr.net https://fastly.jsdelivr.net https://unpkg.com; " +
  "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com; " +
  "img-src 'self' data: blob: https:; " +
  "font-src 'self' data: https://fonts.gstatic.com; " +
  "connect-src 'self' https://asmqlxnlftwshlprdfus.supabase.co wss://asmqlxnlftwshlprdfus.supabase.co; " +
  "manifest-src 'self'; worker-src 'self'; object-src 'none'; base-uri 'self'; form-action 'self'; ";

const CSP_VALUE = CSP_BASE + (
  isPreviewEnv
    ? "frame-ancestors 'self' https://aistudio.google.com https://*.googleusercontent.com https://*.scf.usercontent.goog"
    : "frame-ancestors 'self'"
);

app.use((req, res, next) => {
  const isCacheableStatic = !isPreviewEnv && (req.path.startsWith('/icons/') || req.path === '/vendor/supabase.js');
  if (isCacheableStatic) {
    res.setHeader('Cache-Control', 'public, max-age=86400');
  } else {
    res.setHeader('Cache-Control', 'no-store, no-cache, must-revalidate');
    res.setHeader('Pragma', 'no-cache');
  }
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Referrer-Policy', 'strict-origin-when-cross-origin');
  res.setHeader('Permissions-Policy', 'camera=(self), microphone=(), geolocation=()');
  res.setHeader('Content-Security-Policy', CSP_VALUE);
  if (!isPreviewEnv) {
    res.setHeader('X-Frame-Options', 'SAMEORIGIN');
    if (req.secure || req.headers['x-forwarded-proto'] === 'https') {
      res.setHeader('Strict-Transport-Security', 'max-age=31536000; includeSubDomains');
    }
  }
  next();
});

app.use('/icons', express.static(path.join(__dirname, 'public', 'icons'), {
  etag: !isPreviewEnv,
  lastModified: !isPreviewEnv,
  index: false,
  dotfiles: 'deny'
}));

app.get('/vendor/supabase.js', (req, res) => {
  res.sendFile(path.join(__dirname, 'vendor', 'supabase.js'));
});

const publicRootFiles = {
  '/manifest.json': 'manifest.json',
  '/mobile-bridge.js': 'mobile-bridge.js',
  '/sw.js': 'sw.js'
};
app.get(['/manifest.json', '/mobile-bridge.js', '/sw.js'], (req, res) => {
  const fileName = publicRootFiles[req.path];
  if (!fileName) return res.status(404).end();
  res.sendFile(path.join(__dirname, fileName));
});

const STATIC_EXT_RE = /\.(?:js|mjs|cjs|json|css|map|sql|md|txt|xml|png|jpg|jpeg|webp|gif|svg|ico|woff2?|ttf|eot|gradle|properties|plist|java|swift|sh)$/i;
app.use((req, res) => {
  if (
    req.path.startsWith('/vendor/') ||
    req.path.startsWith('/icons/') ||
    req.path.startsWith('/assets/') ||
    req.path.startsWith('/.') ||
    STATIC_EXT_RE.test(req.path)
  ) {
    return res.status(404).end();
  }
  res.sendFile(path.join(__dirname, 'index.html'));
});

app.listen(PORT, '0.0.0.0', () => {
  console.log(`YKS ARENA listening on http://0.0.0.0:${PORT}`);
});
