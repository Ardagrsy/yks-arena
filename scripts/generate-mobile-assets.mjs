import fs from 'fs';
import path from 'path';
import sharp from 'sharp';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(__dirname, '..');

const ICON_SRC = path.join(root, 'src', 'assets', 'images', 'yks_arena_icon_1797251737190.jpg');
const SPLASH_SRC = path.join(root, 'src', 'assets', 'images', 'yks_arena_splash_1797251738051.jpg');

const pubIconsDir = path.join(root, 'public', 'icons');
const mobileAssetsDir = path.join(root, 'assets', 'mobile');
fs.mkdirSync(pubIconsDir, { recursive: true });
fs.mkdirSync(mobileAssetsDir, { recursive: true });

const BG = { r: 11, g: 7, b: 32, alpha: 1 }; // #0B0720

async function main() {
  if (!fs.existsSync(ICON_SRC)) throw new Error('Icon source not found: ' + ICON_SRC);
  if (!fs.existsSync(SPLASH_SRC)) throw new Error('Splash source not found: ' + SPLASH_SRC);

  // 1. Standard 1024, 512, 192, 180 (Apple touch icon)
  await sharp(ICON_SRC).resize(1024, 1024).png().toFile(path.join(mobileAssetsDir, 'icon-1024.png'));
  await sharp(ICON_SRC).resize(512, 512).png().toFile(path.join(pubIconsDir, 'icon-512.png'));
  await sharp(ICON_SRC).resize(192, 192).png().toFile(path.join(pubIconsDir, 'icon-192.png'));
  await sharp(ICON_SRC).resize(180, 180).png().toFile(path.join(pubIconsDir, 'apple-touch-icon.png'));

  // 2. Maskable 512x512 & Android Adaptive foreground (safe zone padding ~16%)
  const inner512 = await sharp(ICON_SRC).resize(376, 376).png().toBuffer();
  await sharp({
    create: { width: 512, height: 512, channels: 4, background: BG }
  })
    .composite([{ input: inner512, gravity: 'center' }])
    .png()
    .toFile(path.join(pubIconsDir, 'icon-maskable-512.png'));

  // Transparent-padded foreground for Android Adaptive Icon (circle radial fade)
  const fgSize = 432;
  const emblemSize = 310;
  const fgIcon = await sharp(ICON_SRC).resize(emblemSize, emblemSize).png().toBuffer();
  const circleMask = Buffer.from(
    `<svg width="${emblemSize}" height="${emblemSize}" viewBox="0 0 ${emblemSize} ${emblemSize}">
      <defs>
        <radialGradient id="g" cx="50%" cy="50%" r="50%">
          <stop offset="72%" stop-color="white" stop-opacity="1"/>
          <stop offset="100%" stop-color="white" stop-opacity="0"/>
        </radialGradient>
      </defs>
      <circle cx="${emblemSize / 2}" cy="${emblemSize / 2}" r="${emblemSize / 2}" fill="url(#g)"/>
    </svg>`
  );
  const maskedEmblem = await sharp(fgIcon)
    .ensureAlpha()
    .composite([{ input: circleMask, blend: 'dest-in' }])
    .png()
    .toBuffer();

  await sharp({
    create: { width: fgSize, height: fgSize, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } }
  })
    .composite([{ input: maskedEmblem, gravity: 'center' }])
    .png()
    .toFile(path.join(mobileAssetsDir, 'ic_launcher_foreground.png'));

  // 3. Monochrome white notification icon (96x96 -> scaled for mdpi..xxxhdpi)
  const notifSvg = Buffer.from(`
    <svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96">
      <path fill="#FFFFFF" d="M48 8L16 20v24c0 21.2 13.6 40.8 32 46 18.4-5.2 32-24.8 32-46V20L48 8zm0 16l16 6v14c0 13.6-7.6 26.8-16 31.2C39.6 70.8 32 57.6 32 44V30l16-6zm0 9l-5 10.5L32 45l8 7.8L38 64l10-5.4L58 64l-2-11.2 8-7.8-11-1.5L48 33z"/>
    </svg>
  `);
  await sharp(notifSvg).resize(96, 96).png().toFile(path.join(mobileAssetsDir, 'ic_stat_yks.png'));

  // 4. Composite Splash 2732x2732 (bg + centered glowing crest + YKS ARENA wordmark)
  const bgSplash = await sharp(SPLASH_SRC)
    .resize(2732, 2732, { fit: 'cover', position: 'center' })
    .modulate({ brightness: 0.72 })
    .png()
    .toBuffer();

  const splashCrestSize = 520;
  const crestRaw = await sharp(ICON_SRC).resize(splashCrestSize, splashCrestSize).png().toBuffer();
  const crestMask = Buffer.from(
    `<svg width="${splashCrestSize}" height="${splashCrestSize}" viewBox="0 0 ${splashCrestSize} ${splashCrestSize}">
      <rect x="0" y="0" width="${splashCrestSize}" height="${splashCrestSize}" rx="120" fill="white"/>
    </svg>`
  );
  const crestRounded = await sharp(crestRaw)
    .ensureAlpha()
    .composite([{ input: crestMask, blend: 'dest-in' }])
    .png()
    .toBuffer();

  const titleSvg = Buffer.from(`
    <svg xmlns="http://www.w3.org/2000/svg" width="1200" height="320" viewBox="0 0 1200 320">
      <text x="600" y="135" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-weight="900" font-style="italic" font-size="112" letter-spacing="4" fill="#FFFFFF">
        <tspan fill="#A855F7">YKS</tspan> ARENA
      </text>
      <text x="600" y="210" text-anchor="middle" font-family="Arial, Helvetica, sans-serif" font-weight="700" font-size="38" letter-spacing="6" fill="#C4B5FD">
        REKABET · ÇALIŞMA · LİG
      </text>
    </svg>
  `);

  await sharp(bgSplash)
    .composite([
      { input: crestRounded, top: 940, left: Math.round((2732 - splashCrestSize) / 2) },
      { input: titleSvg, top: 1510, left: Math.round((2732 - 1200) / 2) }
    ])
    .png()
    .toFile(path.join(mobileAssetsDir, 'splash-2732.png'));

  console.log('Generated all mobile icons and splash screen assets.');
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
