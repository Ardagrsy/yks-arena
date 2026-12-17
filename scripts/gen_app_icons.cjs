#!/usr/bin/env node
/* YKS ARENA — marka görselleri (PWA + Android) üretici.
 *
 * Kullanım:
 *   node scripts/gen_app_icons.cjs pwa       -> assets/icons/*.png
 *   node scripts/gen_app_icons.cjs android   -> android/app/src/main/res altındaki mipmap/drawable PNG'leri
 *
 * Kaynak tasarımlar: assets/icons/*.svg (metin Montserrat ister; yazı tipi assets/fonts içinden gömülür).
 * Gereksinim: Playwright + Chromium (yalnız yeniden üretim için; üretilmiş PNG'ler repoda durur).
 *   NODE_PATH=/opt/freecode-cli/node_modules node scripts/gen_app_icons.cjs pwa
 */
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const ICONS = path.join(ROOT, 'assets', 'icons');
const RES = path.join(ROOT, 'android', 'app', 'src', 'main', 'res');

function loadPlaywright() {
  try { return require('playwright'); } catch (_) {
    try { return require('/opt/freecode-cli/node_modules/playwright'); } catch (_) {
      console.error('Playwright bulunamadi. NODE_PATH=/opt/freecode-cli/node_modules ile calistirin.');
      process.exit(1);
    }
  }
}

function fontCss() {
  const b64 = (f) => fs.readFileSync(path.join(ROOT, 'assets', 'fonts', f)).toString('base64');
  return [
    "@font-face{font-family:'Montserrat';font-style:normal;font-weight:400 900;src:url(data:font/woff2;base64," + b64('montserrat-latin-ext.woff2') + ") format('woff2');}",
    "@font-face{font-family:'Montserrat';font-style:normal;font-weight:400 900;src:url(data:font/woff2;base64," + b64('montserrat-latin.woff2') + ") format('woff2');}"
  ].join('\n');
}

function splashSvg(w, h, logo) {
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}" width="${w}" height="${h}">
  <defs>
    <linearGradient id="bg" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#160E33"/><stop offset=".55" stop-color="#0B0720"/><stop offset="1" stop-color="#050B14"/>
    </linearGradient>
    <radialGradient id="glow" cx=".5" cy=".46" r=".5">
      <stop offset="0" stop-color="#A855F7" stop-opacity=".40"/><stop offset="1" stop-color="#A855F7" stop-opacity="0"/>
    </radialGradient>
  </defs>
  <rect width="${w}" height="${h}" fill="url(#bg)"/>
  <rect width="${w}" height="${h}" fill="url(#glow)"/>
  ${logo}
</svg>`;
}

(async () => {
  const mode = process.argv[2] || 'pwa';
  const { chromium } = loadPlaywright();
  const exe = process.env.CHROMIUM_PATH || '/usr/lib/chromium/chromium-headless-shell';
  const browser = await chromium.launch({ executablePath: fs.existsSync(exe) ? exe : undefined, args: ['--no-sandbox'] });
  const page = await browser.newPage();
  const css = fontCss();

  async function render(svgText, size, outFile, transparent, w, h) {
    const W = w || size, H = h || size;
    await page.setViewportSize({ width: W, height: H });
    await page.setContent(`<!DOCTYPE html><html><head><style>${css}
      html,body{margin:0;padding:0;background:transparent}svg{display:block;width:${W}px;height:${H}px}</style></head><body>${svgText}</body></html>`, { waitUntil: 'load' });
    await page.evaluate(() => document.fonts.ready);
    fs.mkdirSync(path.dirname(outFile), { recursive: true });
    await page.screenshot({ path: outFile, omitBackground: !!transparent, clip: { x: 0, y: 0, width: W, height: H } });
    console.log('  ' + path.relative(ROOT, outFile) + '  ' + W + 'x' + H);
  }

  const svg = (name) => fs.readFileSync(path.join(ICONS, name), 'utf8');
  const master = svg('icon.svg');

  if (mode === 'pwa') {
    console.log('PWA simgeleri:');
    await render(master, 512, path.join(ICONS, 'icon-512.png'), false);
    await render(master, 192, path.join(ICONS, 'icon-192.png'), false);
    await render(svg('icon-maskable.svg'), 512, path.join(ICONS, 'icon-512-maskable.png'), false);
    await render(master, 180, path.join(ICONS, 'apple-touch-icon.png'), false);
    await render(master, 32, path.join(ICONS, 'favicon-32.png'), false);
  } else if (mode === 'android') {
    // @capacitor/assets kullanilmaz; tüm yogunluklar burada üretilir.
    const dens = { mdpi: 1, hdpi: 1.5, xhdpi: 2, xxhdpi: 3, xxxhdpi: 4 };
    console.log('Android mipmap + splash:');
    for (const [d, k] of Object.entries(dens)) {
      const dir = path.join(RES, 'mipmap-' + d);
      await render(master, Math.round(48 * k), path.join(dir, 'ic_launcher.png'), false);
      await render(svg('icon-round.svg'), Math.round(48 * k), path.join(dir, 'ic_launcher_round.png'), true);
      await render(svg('icon-foreground.svg'), Math.round(108 * k), path.join(dir, 'ic_launcher_foreground.png'), true);
      await render(svg('icon-background.svg'), Math.round(108 * k), path.join(dir, 'ic_launcher_background.png'), false);
    }
    // Splash: Capacitor şablonundaki dosya adları ve boyutları korunur; içerik logo + koyu zemin.
    const logoGroup = (W, H) => {
      const s = Math.min(W, H) * 0.40;
      const x = (W - s) / 2, y = (H - s) / 2;
      const inner = master.replace(/^[\s\S]*?<svg[^>]*>/, '').replace(/<\/svg>\s*$/, '');
      return `<g transform="translate(${x} ${y}) scale(${s / 1024})">${inner}</g>`;
    };
    const splashPng = async (W, H, out) => {
      await render(splashSvg(W, H, logoGroup(W, H)), 0, out, false, W, H);
    };
    await splashPng(480, 320, path.join(RES, 'drawable', 'splash.png'));
    const port = { mdpi: [320, 480], hdpi: [480, 800], xhdpi: [720, 1280], xxhdpi: [960, 1600], xxxhdpi: [1280, 1920] };
    for (const [d, [W, H]] of Object.entries(port)) {
      await splashPng(W, H, path.join(RES, 'drawable-port-' + d, 'splash.png'));
      await splashPng(H, W, path.join(RES, 'drawable-land-' + d, 'splash.png'));
    }
  } else {
    console.error('Bilinmeyen mod: ' + mode + ' (pwa | android)');
    process.exitCode = 1;
  }
  await browser.close();
})().catch((e) => { console.error(e); process.exit(1); });
