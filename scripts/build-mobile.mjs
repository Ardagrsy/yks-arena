import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(__dirname, '..');
const wwwDir = path.join(root, 'www');
const vendorRootDir = path.join(root, 'vendor');

function copyDirRecursive(src, dest) {
  if (!fs.existsSync(src)) return;
  fs.mkdirSync(dest, { recursive: true });
  for (const entry of fs.readdirSync(src, { withFileTypes: true })) {
    const srcPath = path.join(src, entry.name);
    const destPath = path.join(dest, entry.name);
    if (entry.isDirectory()) {
      copyDirRecursive(srcPath, destPath);
    } else {
      fs.copyFileSync(srcPath, destPath);
    }
  }
}

function main() {
  // 1. Ensure local Supabase UMD bundle exists in /vendor/supabase.js for both Web and Mobile
  const sbSrc = path.join(root, 'node_modules', '@supabase', 'supabase-js', 'dist', 'umd', 'supabase.js');
  if (!fs.existsSync(sbSrc)) {
    throw new Error('Supabase UMD bundle not found at ' + sbSrc);
  }
  fs.mkdirSync(vendorRootDir, { recursive: true });
  fs.copyFileSync(sbSrc, path.join(vendorRootDir, 'supabase.js'));

  // 2. Rebuild clean www/ directory for Capacitor
  fs.rmSync(wwwDir, { recursive: true, force: true });
  fs.mkdirSync(wwwDir, { recursive: true });

  const filesToCopy = ['index.html', 'mobile-bridge.js', 'manifest.json', 'manifest.webmanifest', 'sw.js'];
  for (const f of filesToCopy) {
    const src = path.join(root, f);
    if (!fs.existsSync(src)) throw new Error('Missing required web file: ' + src);
    fs.copyFileSync(src, path.join(wwwDir, f));
  }

  // Copy vendor/supabase.js, assets/, and public/icons/
  fs.mkdirSync(path.join(wwwDir, 'vendor'), { recursive: true });
  fs.copyFileSync(sbSrc, path.join(wwwDir, 'vendor', 'supabase.js'));

  copyDirRecursive(path.join(root, 'assets'), path.join(wwwDir, 'assets'));
  copyDirRecursive(path.join(root, 'public', 'icons'), path.join(wwwDir, 'icons'));

  console.log('Mobile web bundle built in www/ (' + fs.readdirSync(wwwDir).join(', ') + ')');
}

main();
