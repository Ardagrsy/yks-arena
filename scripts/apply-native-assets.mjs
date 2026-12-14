import fs from 'fs';
import path from 'path';
import sharp from 'sharp';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(__dirname, '..');

const ICON_SRC = path.join(root, 'assets', 'mobile', 'icon-1024.png');
const FG_SRC = path.join(root, 'assets', 'mobile', 'ic_launcher_foreground.png');
const SPLASH_SRC = path.join(root, 'assets', 'mobile', 'splash-2732.png');
const NOTIF_SRC = path.join(root, 'assets', 'mobile', 'ic_stat_yks.png');

async function applyAndroid() {
  const resDir = path.join(root, 'android', 'app', 'src', 'main', 'res');
  if (!fs.existsSync(resDir)) return;

  const mipmapSizes = [
    ['mipmap-mdpi', 48, 108],
    ['mipmap-hdpi', 72, 162],
    ['mipmap-xhdpi', 96, 216],
    ['mipmap-xxhdpi', 144, 324],
    ['mipmap-xxxhdpi', 192, 432]
  ];

  for (const [folder, legacySize, adaptiveSize] of mipmapSizes) {
    const dir = path.join(resDir, folder);
    fs.mkdirSync(dir, { recursive: true });
    await sharp(ICON_SRC).resize(legacySize, legacySize).png().toFile(path.join(dir, 'ic_launcher.png'));

    // Round icon mask
    const rSvg = Buffer.from(`<svg width="${legacySize}" height="${legacySize}"><circle cx="${legacySize / 2}" cy="${legacySize / 2}" r="${legacySize / 2}" fill="white"/></svg>`);
    await sharp(ICON_SRC)
      .resize(legacySize, legacySize)
      .ensureAlpha()
      .composite([{ input: rSvg, blend: 'dest-in' }])
      .png()
      .toFile(path.join(dir, 'ic_launcher_round.png'));

    await sharp(FG_SRC).resize(adaptiveSize, adaptiveSize).png().toFile(path.join(dir, 'ic_launcher_foreground.png'));
  }

  // Adaptive icon XML & background color
  const anydpiDir = path.join(resDir, 'mipmap-anydpi-v26');
  fs.mkdirSync(anydpiDir, { recursive: true });
  const adaptiveXml = `<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
`;
  fs.writeFileSync(path.join(anydpiDir, 'ic_launcher.xml'), adaptiveXml);
  fs.writeFileSync(path.join(anydpiDir, 'ic_launcher_round.xml'), adaptiveXml);

  const valuesDir = path.join(resDir, 'values');
  fs.mkdirSync(valuesDir, { recursive: true });
  fs.writeFileSync(
    path.join(valuesDir, 'ic_launcher_background.xml'),
    `<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="ic_launcher_background">#0B0720</color>\n</resources>\n`
  );

  // Notification small icon
  const notifDensities = [
    ['drawable-mdpi', 24],
    ['drawable-hdpi', 36],
    ['drawable-xhdpi', 48],
    ['drawable-xxhdpi', 72],
    ['drawable-xxxhdpi', 96]
  ];
  for (const [folder, sz] of notifDensities) {
    const d = path.join(resDir, folder);
    fs.mkdirSync(d, { recursive: true });
    await sharp(NOTIF_SRC).resize(sz, sz).png().toFile(path.join(d, 'ic_stat_yks.png'));
  }
  await sharp(NOTIF_SRC).resize(48, 48).png().toFile(path.join(resDir, 'drawable', 'ic_stat_yks.png'));

  // Splash drawables (Capacitor uses drawable/splash.png + density variants)
  const splashTargets = [
    ['drawable', 1080, 1920],
    ['drawable-port-mdpi', 320, 480],
    ['drawable-port-hdpi', 480, 800],
    ['drawable-port-xhdpi', 720, 1280],
    ['drawable-port-xxhdpi', 960, 1600],
    ['drawable-port-xxxhdpi', 1280, 1920],
    ['drawable-land-mdpi', 480, 320],
    ['drawable-land-hdpi', 800, 480],
    ['drawable-land-xhdpi', 1280, 720],
    ['drawable-land-xxhdpi', 1600, 960],
    ['drawable-land-xxxhdpi', 1920, 1280]
  ];
  for (const [folder, w, h] of splashTargets) {
    const d = path.join(resDir, folder);
    fs.mkdirSync(d, { recursive: true });
    await sharp(SPLASH_SRC)
      .resize(w, h, { fit: 'cover', position: 'center' })
      .png()
      .toFile(path.join(d, 'splash.png'));
  }

  console.log('Applied Android icons, notification drawable, and splash screens.');
}

async function applyIos() {
  const assetsDir = path.join(root, 'ios', 'App', 'App', 'Assets.xcassets');
  if (!fs.existsSync(assetsDir)) return;

  const appIconDir = path.join(assetsDir, 'AppIcon.appiconset');
  fs.mkdirSync(appIconDir, { recursive: true });
  await sharp(ICON_SRC).resize(1024, 1024).png().toFile(path.join(appIconDir, 'AppIcon-512@2x.png'));
  fs.writeFileSync(
    path.join(appIconDir, 'Contents.json'),
    JSON.stringify({
      images: [
        {
          filename: 'AppIcon-512@2x.png',
          idiom: 'universal',
          platform: 'ios',
          size: '1024x1024'
        }
      ],
      info: { author: 'xcode', version: 1 }
    }, null, 2)
  );

  const splashDir = path.join(assetsDir, 'Splash.imageset');
  fs.mkdirSync(splashDir, { recursive: true });
  await sharp(SPLASH_SRC).resize(2732, 2732).png().toFile(path.join(splashDir, 'splash-2732x2732.png'));
  await sharp(SPLASH_SRC).resize(2732, 2732).png().toFile(path.join(splashDir, 'splash-2732x2732-1.png'));
  await sharp(SPLASH_SRC).resize(2732, 2732).png().toFile(path.join(splashDir, 'splash-2732x2732-2.png'));
  fs.writeFileSync(
    path.join(splashDir, 'Contents.json'),
    JSON.stringify({
      images: [
        { idiom: 'universal', filename: 'splash-2732x2732.png', scale: '1x' },
        { idiom: 'universal', filename: 'splash-2732x2732-1.png', scale: '2x' },
        { idiom: 'universal', filename: 'splash-2732x2732-2.png', scale: '3x' }
      ],
      info: { author: 'xcode', version: 1 }
    }, null, 2)
  );

  console.log('Applied iOS AppIcon and Splash assets.');
}

async function main() {
  await applyAndroid();
  await applyIos();
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
