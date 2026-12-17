#!/usr/bin/env node
/* YKS ARENA — Capacitor web kökü (www/) üretimi.
 * index.html + assets/ + vendor/supabase.js + manifest.webmanifest + sw.js kopyalanır.
 * Kullanım: node scripts/build-www.mjs   (npm run build:www)
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const OUT = path.join(ROOT, 'www');

const ITEMS = [
  'index.html',
  'manifest.webmanifest',
  'sw.js',
  'assets',
  'vendor/supabase.js'
];

fs.rmSync(OUT, { recursive: true, force: true });
fs.mkdirSync(OUT, { recursive: true });

let count = 0;
let bytes = 0;
for (const rel of ITEMS) {
  const src = path.join(ROOT, rel);
  if (!fs.existsSync(src)) {
    console.error('build-www: eksik kaynak: ' + rel);
    process.exit(1);
  }
  const dst = path.join(OUT, rel);
  fs.mkdirSync(path.dirname(dst), { recursive: true });
  fs.cpSync(src, dst, { recursive: true });
  const walk = (p) => {
    const st = fs.statSync(p);
    if (st.isDirectory()) for (const f of fs.readdirSync(p)) walk(path.join(p, f));
    else { count++; bytes += st.size; }
  };
  walk(dst);
}

/* Fazladan güvenlik: www icinde yedek (index.html.bak-*) veya kaynak dosyasi olmamali. */
const stray = fs.readdirSync(OUT).filter((f) => /\.bak-/.test(f));
if (stray.length) {
  console.error('build-www: beklenmeyen dosya: ' + stray.join(', '));
  process.exit(1);
}

console.log(`build-www: ${count} dosya, ${(bytes / 1024 / 1024).toFixed(2)} MB -> www/`);
