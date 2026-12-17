# -*- coding: utf-8 -*-
"""YKS ARENA Magaza v3 urun gorselleri ureticisi.
Cikti:
  assets/store/{kategori}_{stil}.svg        (10 koleksiyon stili x 6 kategori = 60)
  assets/store/{kategori}_{nadirlik}.svg    (yedek: 24)
  assets/store/{ozel_anahtar}.svg           (5 eski efsanevi anahtar -> stil gorseli)
  assets/store/anim/anim_effect_{stil|nadirlik}.svg + aurora (15, CSS animasyonlu)
Kullanim: python3 scripts/gen_store_assets.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_store_art_base import RAR, STYLES, frame_svg
from gen_store_art_more import theme_svg, badge_svg, name_svg, anim_svg, collectible_svg

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'assets', 'store')
ANIM = os.path.join(OUT, 'anim')
os.makedirs(ANIM, exist_ok=True)

GEN = {'frame': frame_svg, 'theme': theme_svg, 'badge': badge_svg,
       'name_effect': name_svg, 'anim_effect': anim_svg, 'collectible': collectible_svg}
ALIASES = {
    'frame_solar_laurel': 'frame_solar.svg',
    'theme_imperial_eclipse': 'theme_solar.svg',
    'badge_sovereign_star': 'badge_solar.svg',
    'name_effect_solar_gold': 'name_effect_solar.svg',
    'anim_effect_aurora_wave': 'anim_effect_cosmic.svg',
}
RAR_STYLE = {'normal': 'minimal', 'rare': 'frost', 'epic': 'cosmic', 'legendary': 'solar'}

def write(path, text):
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)

if __name__ == '__main__':
    n = 0
    for style, pal in STYLES.items():
        for cat, fn in GEN.items():
            write(os.path.join(OUT, '%s_%s.svg' % (cat, style)), fn(dict(pal, key=style), style, '%s%s' % (cat[:2], style)))
            n += 1
        write(os.path.join(ANIM, 'anim_effect_%s.svg' % style), anim_svg(dict(pal, key=style), style, 'anim' + style))
        n += 1
    for rar, pal in RAR.items():
        style = RAR_STYLE[rar]
        for cat, fn in GEN.items():
            write(os.path.join(OUT, '%s_%s.svg' % (cat, rar)), fn(dict(pal, key=style), style, '%s%s' % (cat[:2], rar)))
            n += 1
        write(os.path.join(ANIM, 'anim_effect_%s.svg' % rar), anim_svg(dict(pal, key='cosmic'), 'cosmic', 'anim' + rar))
        n += 1
    # aurora dalgasi: ozel animasyonlu efsanevi
    aur = dict(STYLES['cosmic'], key='cosmic')
    write(os.path.join(ANIM, 'anim_effect_aurora_wave.svg'), anim_svg(aur, 'cosmic', 'aurora', aurora=True))
    n += 1
    for alias, src in ALIASES.items():
        data = open(os.path.join(OUT, src), encoding='utf-8').read()
        write(os.path.join(OUT, alias + '.svg'), data)
        n += 1
    root_svg = len([f for f in os.listdir(OUT) if f.endswith('.svg')])
    anim_svg_n = len([f for f in os.listdir(ANIM) if f.endswith('.svg')])
    size = sum(os.path.getsize(os.path.join(dp, f)) for dp, _, fs in os.walk(OUT) for f in fs)
    print('uretilen SVG:', n, '| kok:', root_svg, '| anim:', anim_svg_n, '| toplam KB:', round(size / 1024, 1))
