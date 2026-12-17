# -*- coding: utf-8 -*-
"""YKS ARENA Magaza v4 gorsel uretici. Kullanim: python3 scripts/gen_store_v4_assets.py
Uretir: 18 stil x (cerceve, cerceve overlay, tac, arka plan animasyonlu + poster, rozet, isim efekti,
koleksiyon parcasi, susleme, animasyon urunu + overlay), 4 nadirlik yedegi + eski anahtar kopyalari."""
import os, sys, shutil, xml.etree.ElementTree as ET
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_store_v4_core import ALL, NEW, OLD, STYLES, RAR, TIER
from gen_store_v4_core2 import frame_svg, ov_frame_svg, crown_svg, ov_anim_svg, anim_product_svg
from gen_store_v4_art import badge_svg, name_fx_svg, collectible_svg, ornament_svg, bg_svg

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(ROOT, 'assets', 'store')
for sub in ('bg', 'ov', 'anim'):
    os.makedirs(os.path.join(OUT, sub), exist_ok=True)

written = []
def put(rel, text):
    path = os.path.join(OUT, rel)
    ET.fromstring(text.encode('utf-8'))
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)
    written.append((rel, os.path.getsize(path)))

for st in ALL:
    put('frame_%s.svg' % st, frame_svg(st))
    put('ov/frame_%s.svg' % st, ov_frame_svg(st))
    put('crown_%s.svg' % st, crown_svg(st))
    put('badge_%s.svg' % st, badge_svg(st))
    put('name_effect_%s.svg' % st, name_fx_svg(st))
    put('collectible_%s.svg' % st, collectible_svg(st))
    put('ornament_%s.svg' % st, ornament_svg(st))
    put('bg/bg_%s.svg' % st, bg_svg(st, True))
    put('theme_%s.svg' % st, bg_svg(st, False))
    put('anim/anim_effect_%s.svg' % st, anim_product_svg(st))
    put('ov/anim_%s.svg' % st, ov_anim_svg(st, True))

RAR_STYLE = {'normal': 'minimal', 'rare': 'storm', 'epic': 'cosmic_legend', 'legendary': 'golden_age'}
RAR_TIER = {'normal': 1, 'rare': 2, 'epic': 3, 'legendary': 4}
for r, st in RAR_STYLE.items():
    put('badge_%s.svg' % r, badge_svg(st, pal=RAR[r], uidk='br'))
    put('ornament_%s.svg' % r, ornament_svg(st, pal=RAR[r], uidk='or'))
    put('frame_%s.svg' % r, frame_svg(st))
    put('theme_%s.svg' % r, bg_svg(st, False))
    put('name_effect_%s.svg' % r, name_fx_svg(st))
    put('collectible_%s.svg' % r, collectible_svg(st))
    put('ov/frame_%s.svg' % r, ov_frame_svg(st))
    put('ov/anim_%s.svg' % r, ov_anim_svg(st, True))
    put('crown_%s.svg' % r, crown_svg(st, pal=RAR[r], uidk='cr'))

# eski anahtar kopyalari (store_ozel_anahtar -> yeni stil dosyasi)
ALIAS = {
    'frame_solar_laurel.svg': 'frame_solar.svg',
    'theme_imperial_eclipse.svg': 'theme_imperium.svg',
    'badge_sovereign_star.svg': 'badge_solar.svg',
    'name_effect_solar_gold.svg': 'name_effect_solar.svg',
    'name_solar_gold.svg': 'name_effect_solar.svg',
    'anim_effect_aurora_wave.svg': 'anim/anim_effect_frost.svg',
}
for dst, src in ALIAS.items():
    shutil.copyfile(os.path.join(OUT, src), os.path.join(OUT, dst))
    written.append((dst, os.path.getsize(os.path.join(OUT, dst))))

tot = sum(sz for _, sz in written)
print('OK %d dosya, toplam %.0f KB' % (len(written), tot / 1024.0))
for key in ('crown_imperium.svg', 'bg/bg_cosmic_legend.svg', 'ov/frame_golden_age.svg', 'anim/anim_effect_neon_future.svg', 'badge_legendary.svg', 'name_effect_ice_empire.svg'):
    print('  %-34s %6.1f KB' % (key, os.path.getsize(os.path.join(OUT, key)) / 1024.0))
big = sorted(written, key=lambda x: -x[1])[:5]
print('En buyuk:', ', '.join('%s %.0fKB' % (r, s / 1024.0) for r, s in big))
