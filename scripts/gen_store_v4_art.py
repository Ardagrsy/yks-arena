# -*- coding: utf-8 -*-
"""v4 sanat 2: rozetler, isim efektleri, koleksiyon parcalari, suslemeler, hareketli arka planlar."""
import math, random
from gen_store_v4_core import *
from gen_store_v4_core2 import ring_art, ring_deco, emblem, KIND

FX = {'solar': 'metal', 'golden_age': 'metal', 'imperium': 'metal', 'royal': 'royal', 'minimal': 'silver',
      'dark_academy': 'silver', 'neon': 'neon', 'neon_future': 'neon', 'frost': 'ice', 'ice_empire': 'ice',
      'crystal_kingdom': 'ice', 'cosmic': 'cosmic', 'cosmic_legend': 'cosmic', 'storm': 'energy',
      'storm_god': 'energy', 'ember': 'energy', 'emerald': 'emerald', 'scholar': 'scholar'}
BGF = {'solar': 'sun', 'golden_age': 'sun', 'imperium': 'sun', 'royal': 'sun', 'cosmic': 'galaxy', 'cosmic_legend': 'galaxy',
       'scholar': 'galaxy', 'dark_academy': 'galaxy', 'minimal': 'galaxy', 'frost': 'ice', 'ice_empire': 'ice',
       'crystal_kingdom': 'crystal', 'neon': 'city', 'neon_future': 'city', 'storm': 'storm', 'storm_god': 'storm',
       'ember': 'ember', 'emerald': 'leaf'}


def tw(vals, dur, begin=0):
    return '<animate attributeName="opacity" values="%s" dur="%ss" begin="%ss" repeatCount="indefinite"/>' % (vals, dur, begin)


def badge_svg(style, tier=None, pal=None, uidk='b'):
    p = pal or STYLES[style]
    tier = tier or TIER.get(style, 2)
    uid = uidk + style
    cx, cy = 256, 214
    s = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><defs>%s<radialGradient id="bg%s" cx=".5" cy=".45" r=".72"><stop offset="0" stop-color="%s"/><stop offset=".55" stop-color="%s"/><stop offset="1" stop-color="#05040c"/></radialGradient></defs>' % (defs_metal(uid, p), uid, p['c3'], p['deep'])
    s += rr(0, 0, 512, 512, 44, fill='url(#bg%s)' % uid) + rr(10, 10, 492, 492, 38, fill='none', stroke=p['c3'], sw=2, op='.6')
    s += cir(cx, cy, 200, fill='url(#gw%s)' % uid)
    # kurdele
    s += poly([(cx - 56, 310), (cx - 18, 330), (cx - 40, 498), (cx - 92, 468), (cx - 128, 492), (cx - 92, 350)], fill='url(#mr%s)' % uid, stroke=p['c3'], sw=3)
    s += poly([(cx + 56, 310), (cx + 18, 330), (cx + 40, 498), (cx + 92, 468), (cx + 128, 492), (cx + 92, 350)], fill='url(#mr%s)' % uid, stroke=p['c3'], sw=3)
    s += poly([(cx - 18, 330), (cx - 40, 498), (cx - 92, 468), (cx - 96, 390), (cx - 60, 366)], fill=p['c3'], op='.45')
    R = 150
    if tier >= 4:
        for sg in (-1, 1):
            for i in range(5):
                a = 90 + sg * (28 + i * 13)
                x, y = cx + math.cos(math.radians(a)) * (R + 12), cy - math.sin(math.radians(a)) * (R + 12) * (-1 if False else 1)
                x = cx + sg * (R * 0.86 + i * 16)
                y = cy - 20 + i * 22
                s += '<ellipse cx="%.1f" cy="%.1f" rx="34" ry="12" fill="url(#mg%s)" stroke="%s" stroke-width="3" transform="rotate(%d %.1f %.1f)"/>' % (x, y, uid, p['c3'], -sg * (18 + i * 15), x, y)
        s += poly(star_pts(cx, cy, R + 14, R - 8, 28, -90), fill='url(#mg%s)' % uid, stroke=p['c3'], sw=3)
    elif tier == 3:
        s += poly(star_pts(cx, cy, R + 12, R - 6, 20, -90), fill='url(#mg%s)' % uid, stroke=p['c3'], sw=3)
    s += cir(cx, cy, R, fill='url(#mg%s)' % uid, stroke=p['c3'], sw=4)
    s += cir(cx, cy, R - 16, fill='url(#dc%s)' % uid, stroke=p['c2'], sw=2.4)
    if tier >= 3:
        s += cir(cx, cy, R - 28, fill='none', stroke='url(#mg%s)' % uid, sw=7)
        s += cir(cx, cy, R - 34, fill='none', stroke=p['c1'], sw=1.4, op='.6')
    if tier == 2:
        s += cir(cx, cy, R - 24, fill='none', stroke=p['c2'], sw=3, op='.7', extra=' stroke-dasharray="16 10"')
    # parlama
    s += '<path d="M%.1f %.1f A%d %d 0 0 1 %.1f %.1f" fill="none" stroke="%s" stroke-width="5" stroke-linecap="round" opacity=".45"/>' % (
        cx - R * .72, cy - R * .42, R - 10, R - 10, cx + R * .05, cy - R * .9, '#ffffff')
    if tier >= 3:
        ng = 12 if tier >= 4 else 8
        for i in range(ng):
            a = math.radians(i * 360.0 / ng + (22 if tier == 4 else 0))
            x, y = cx + math.cos(a) * (R - 12), cy + math.sin(a) * (R - 12)
            s += cir(round(x, 1), round(y, 1), 7 if tier == 4 else 5.5, fill='url(#dc%s)' % uid, stroke=p['c1'], sw=1.8)
    elif tier == 2:
        for a in (45, 135, 225, 315):
            x, y = cx + math.cos(math.radians(a)) * (R - 12), cy + math.sin(math.radians(a)) * (R - 12)
            s += cir(round(x, 1), round(y, 1), 4.6, fill=p['c1'], op='.9')
    s += emblem(style, cx, cy + 2, 78, uid, p)
    if tier >= 4:
        s += poly(star_pts(cx, cy - R - 22, 22, 8, 5), fill='url(#mg%s)' % uid, stroke=p['c3'], sw=2.4)
    s += sparkles(style, cx, cy, 196, uid, tier, 5 + tier)
    return s + '</svg>'


def name_fx_svg(style):
    p = STYLES[style]
    uid = 'n' + style
    fx = FX.get(style, 'metal')
    meta = {'metal': ((p['c1'], p['c2'], p['c3'], p['c1']), p['c3']), 'silver': ((p['c1'], p['c2'], p['c3'], p['c1']), p['c3']),
            'neon': ((p['deep'], p['c2'], p['c1'], p['c2']), p['c1']), 'ice': ((p['c1'], p['c2'], p['c3'], p['c1']), p['c1']),
            'cosmic': ((p['c1'], p['c2'], p['c3'], p['c2']), p['c3']), 'energy': ((p['c1'], p['c2'], p['c3'], p['c2']), p['c3']),
            'emerald': ((p['c1'], p['c2'], p['c3'], p['c1']), p['c3']), 'scholar': ((p['c1'], p['c2'], p['c3'], p['c1']), p['c3']),
            'royal': ((p['c1'], p['c2'], p['c3'], p['c2']), p['c3'])}
    stops, stroke = meta[fx]
    s = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 640 220"><defs>%s' % defs_metal(uid, p)
    s += ('<linearGradient id="tx%s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset=".32" stop-color="%s"/>'
          '<stop offset=".55" stop-color="%s"/><stop offset=".72" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>'
          '<linearGradient id="bg%s" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="#05040c"/></linearGradient></defs>'
          % (uid, stops[0], stops[1], stops[2], stops[1] if fx != 'neon' else stops[0], stops[0], uid, p['deep']))
    s += rr(0, 0, 640, 220, 34, fill='url(#bg%s)' % uid) + rr(8, 8, 624, 204, 28, fill='none', stroke=p['c3'], sw=2, op='.65')
    for i in range(10):
        a = (i * 97 + 13) % 600 + 20
        b = (i * 53 + 21) % 160 + 24
        s += poly(star_pts(a, b, 4 + i % 3, 1.4, 4, 0), fill=p['c1'], op='.55')
    T = 'YKS ARENA'
    base = 'x="320" y="134" text-anchor="middle" font-family="Segoe UI, Arial, Helvetica, sans-serif" font-weight="900" font-size="78" letter-spacing="1"'
    if fx in ('neon',):
        s += '<text %s fill="none" stroke="%s" stroke-width="16" opacity=".28" stroke-linejoin="round">%s</text>' % (base, p['c2'], T)
        s += '<text %s fill="none" stroke="%s" stroke-width="6" stroke-linejoin="round">%s</text>' % (base, p['c1'], T)
        s += '<text %s fill="url(#tx%s)" stroke="%s" stroke-width="1.4">%s</text>' % (base, uid, p['c1'], T)
    elif fx == 'ice':
        s += '<text %s fill="none" stroke="%s" stroke-width="10" opacity=".3" stroke-linejoin="round">%s</text>' % (base, p['glow'], T)
        s += '<text %s fill="url(#tx%s)" stroke="%s" stroke-width="2.2" stroke-linejoin="round">%s</text>' % (base, uid, p['c3'], T)
        s += '<text %s fill="none" stroke="#fff" stroke-width=".9" opacity=".85">%s</text>' % (base, T)
        for x, y, r in ((56, 54, 13), (586, 60, 11), (70, 172, 9), (572, 174, 12)):
            s += poly(star_pts(x, y, r, r * .32, 6, 0), fill=p['c1'], op='.9')
    elif fx == 'cosmic':
        s += '<ellipse cx="320" cy="104" rx="250" ry="64" fill="none" stroke="%s" stroke-width="2" opacity=".45" transform="rotate(-6 320 104)"/>' % p['c2']
        s += '<text %s fill="none" stroke="%s" stroke-width="8" opacity=".35" stroke-linejoin="round">%s</text>' % (base, p['c2'], T)
        s += '<text %s fill="url(#tx%s)" stroke="%s" stroke-width="1.8">%s</text>' % (base, uid, p['c3'], T)
        s += poly(star_pts(560, 52, 14, 5, 4, 0), fill=p['c1']) + poly(star_pts(84, 168, 11, 4, 4, 0), fill=p['c1']) + cir(566, 168, 5, fill=p['c2'])
    elif fx == 'energy':
        s += '<text %s fill="none" stroke="%s" stroke-width="9" opacity=".4" stroke-linejoin="round">%s</text>' % (base, p['c2'], T)
        s += poly([(26, 108), (42, 132), (32, 132), (48, 164), (28, 138), (38, 138)], fill=p['c2'])
        s += poly([(614, 108), (598, 132), (608, 132), (592, 164), (612, 138), (602, 138)], fill=p['c2'])
        s += '<text %s fill="url(#tx%s)" stroke="%s" stroke-width="2">%s</text>' % (base, uid, p['c3'], T)
        s += '<text %s fill="none" stroke="%s" stroke-width="1" opacity=".8">%s</text>' % (base, p['c1'], T)
    elif fx == 'royal':
        s += '<text %s fill="none" stroke="%s" stroke-width="10" opacity=".3" stroke-linejoin="round">%s</text>' % (base, p['c2'], T)
        s += '<text %s fill="url(#tx%s)" stroke="%s" stroke-width="2">%s</text>' % (base, uid, p['c3'], T)
        s += poly(star_pts(320, 40, 16, 6, 5), fill=p['c2'])
    else:
        s += '<text %s fill="%s" opacity=".7" transform="translate(2 5)">%s</text>' % (base, '#000', T)
        s += '<text %s fill="none" stroke="%s" stroke-width="7" opacity=".28" stroke-linejoin="round">%s</text>' % (base, p['glow'], T)
        s += '<text %s fill="url(#tx%s)" stroke="%s" stroke-width="2.2">%s</text>' % (base, uid, stroke, T)
        s += '<text %s fill="none" stroke="#fff" stroke-width=".9" opacity=".5">%s</text>' % (base, T)
        s += '<path d="M118 164 H522" stroke="%s" stroke-width="2" opacity=".55"/>' % p['c2']
        s += poly(star_pts(118, 164, 8, 3, 4, 0), fill=p['c1']) + poly(star_pts(522, 164, 8, 3, 4, 0), fill=p['c1'])
    return s + '</svg>'


def collectible_svg(style):
    p = STYLES[style]
    uid = 'k' + style
    s = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><defs>%s<radialGradient id="bg%s" cx=".5" cy=".42" r=".72"><stop offset="0" stop-color="%s"/><stop offset=".55" stop-color="%s"/><stop offset="1" stop-color="#05040c"/></radialGradient></defs>' % (defs_metal(uid, p), uid, p['c3'], p['deep'])
    s += rr(0, 0, 512, 512, 44, fill='url(#bg%s)' % uid) + rr(10, 10, 492, 492, 38, fill='none', stroke=p['c3'], sw=2, op='.6')
    s += cir(256, 226, 186, fill='url(#gw%s)' % uid)
    s += cir(256, 226, 148, fill='none', stroke=p['c2'], sw=2.4, op='.55', extra=' stroke-dasharray="8 12"')
    s += poly([(156, 366), (356, 366), (326, 432), (186, 432)], fill='url(#mg%s)' % uid, stroke=p['c3'], sw=3)
    s += rr(138, 352, 236, 22, 8, fill='url(#mv%s)' % uid, stroke=p['c3'], sw=3)
    s += rr(172, 376, 168, 10, 4, fill=p['c1'], op='.35')
    s += cir(256, 224, 120, fill='none', stroke='url(#mg%s)' % uid, sw=12)
    s += cir(256, 224, 106, fill='url(#dc%s)' % uid)
    s += emblem(style, 256, 224, 82, uid, p)
    s += sparkles(style, 256, 220, 190, uid, 6, 8)
    return s + '</svg>'


def ornament_svg(style, pal=None, uidk='o'):
    p = pal or STYLES[style]
    uid = uidk + style
    s = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256"><defs>%s</defs>' % defs_metal(uid, p)
    s += '<path d="M128 226 A98 98 0 0 1 30 128" fill="none" stroke="url(#mg%s)" stroke-width="8" stroke-linecap="round"/>' % uid
    s += '<path d="M166 212 A76 76 0 0 1 96 60" fill="none" stroke="%s" stroke-width="3" opacity=".7" stroke-dasharray="10 8"/>' % p['c2']
    s += poly(star_pts(196, 190, 30, 12, 4, 45), fill='url(#mg%s)' % uid, stroke=p['c3'], sw=2.4)
    s += cir(196, 190, 13, fill='url(#dc%s)' % uid, stroke=p['c1'], sw=2.2)
    s += sparkles(style, 196, 190, 58, uid, 7, 4)
    return s + '</svg>'


def bg_svg(style, anim=True):
    p = STYLES[style]
    uid = style
    fam = BGF.get(style, 'galaxy')
    rnd = random.Random(sum(ord(c) for c in style) * 7)
    c1, c2, c3, glow, deep = p['c1'], p['c2'], p['c3'], p['glow'], p['deep']
    s = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 960 420" preserveAspectRatio="xMidYMid slice"><defs>'
    s += ('<linearGradient id="sk" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset=".55" stop-color="%s"/><stop offset="1" stop-color="#05040c"/></linearGradient>'
          '<radialGradient id="g1" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="%s" stop-opacity=".75"/><stop offset=".5" stop-color="%s" stop-opacity=".3"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>'
          '<linearGradient id="rg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s" stop-opacity="0"/></linearGradient>'
          '<linearGradient id="mt" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="%s"/><stop offset=".5" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs>'
          % (c3, deep, glow, c2, c3, c2, c2, c3, c2, c1))
    s += rr(0, 0, 960, 420, fill='url(#sk)')
    s += '<ellipse cx="%d" cy="%d" rx="%d" ry="%d" fill="url(#g1)"/>' % (260 + rnd.randint(-60, 60), 130 + rnd.randint(-30, 40), 280, 180)
    s += '<ellipse cx="%d" cy="%d" rx="%d" ry="%d" fill="url(#g1)" opacity=".8"/>' % (700 + rnd.randint(-60, 60), 280 + rnd.randint(-40, 30), 300, 190)
    # yildizlar
    stars = ''
    for i in range(24):
        x, y = rnd.randint(12, 948), rnd.randint(10, 300)
        r = round(rnd.uniform(.9, 2.4), 1)
        o = round(rnd.uniform(.45, .95), 2)
        d = tw('0.25;%s;0.25' % o, round(rnd.uniform(2.8, 5.6), 1), round(rnd.uniform(0, 3), 1)) if anim else ''
        stars += '<circle cx="%d" cy="%d" r="%s" fill="%s" opacity="%s">%s</circle>' % (x, y, r, c1, o, d)
    if anim:
        stars = '<g><animateTransform attributeName="transform" type="translate" values="0 0;-26 8;0 0" dur="34s" repeatCount="indefinite"/>' + stars + '</g>'
    s += stars
    if fam == 'sun':
        rays = ''
        for i in range(16):
            a = math.radians(i * 22.5)
            rays += poly([(480 + math.cos(a - .045) * 118, 208 + math.sin(a - .045) * 118), (480 + math.cos(a) * 330, 208 + math.sin(a) * 330),
                          (480 + math.cos(a + .045) * 118, 208 + math.sin(a + .045) * 118)], fill=c2, op='.1')
        if anim:
            s += '<g><animateTransform attributeName="transform" type="rotate" from="0 480 208" to="360 480 208" dur="60s" repeatCount="indefinite"/>' + rays + '</g>'
        else:
            s += rays
        s += cir(480, 208, 104, fill=c2, op='.28') + cir(480, 208, 74, fill=c2, op='.42') + cir(480, 208, 46, fill=c1, op='.75')
        if anim:
            s += '<circle cx="480" cy="208" r="104" fill="%s" opacity=".2"><animate attributeName="r" values="98;112;98" dur="6s" repeatCount="indefinite"/></circle>' % glow
        for k in range(4):
            s += '<path d="M0 %d Q 240 %d 480 %d T 960 %d" fill="none" stroke="%s" stroke-width="2" opacity=".3">%s</path>' % (
                292 + k * 26, 260 + k * 26, 292 + k * 26, 292 + k * 26, c1, '<animate attributeName="d" values="M0 %d Q 240 %d 480 %d T 960 %d;M0 %d Q 240 %d 480 %d T 960 %d;M0 %d Q 240 %d 480 %d T 960 %d" dur="%ss" repeatCount="indefinite"/>' % (
                    292 + k * 26, 260 + k * 26, 292 + k * 26, 292 + k * 26, 292 + k * 26, 276 + k * 26, 292 + k * 26, 292 + k * 26, 292 + k * 26, 260 + k * 26, 292 + k * 26, 292 + k * 26, 10 + k * 3) if anim else '')
    elif fam == 'galaxy':
        g = '<ellipse cx="480" cy="196" rx="340" ry="86" fill="%s" opacity=".16" transform="rotate(-12 480 196)"/>' % c2
        g += '<ellipse cx="480" cy="196" rx="230" ry="52" fill="none" stroke="%s" stroke-width="18" opacity=".22" transform="rotate(-12 480 196)"/>' % glow
        g += '<ellipse cx="480" cy="196" rx="130" ry="28" fill="%s" opacity=".35" transform="rotate(-12 480 196)"/>' % c1
        if anim:
            s += '<g><animateTransform attributeName="transform" type="rotate" from="0 480 196" to="360 480 196" dur="80s" repeatCount="indefinite"/>' + g + '</g>'
            s += '<g><animateTransform attributeName="transform" type="translate" values="0 0;-70 26;-140 52" dur="9s" repeatCount="indefinite"/><path d="M120 60 l70 22" stroke="%s" stroke-width="2.4" stroke-linecap="round" opacity=".8"/></g>' % c1
        else:
            s += g
        if style == 'scholar':
            s += rr(40, 28, 300, 210, 14, fill='none', stroke=c2, sw=3, op='.35') + '<path d="M190 28 V238 M40 133 H340" stroke="%s" stroke-width="2.4" opacity=".28"/>' % c2
            s += cir(768, 108, 64, fill='url(#g1)') + rr(742, 150, 12, 60, 4, fill=c2, op='.6')
        if style == 'dark_academy':
            s += '<path d="M0 420 L120 300 L260 420 Z" fill="#000" opacity=".5"/><path d="M700 420 L840 286 L960 420 Z" fill="#000" opacity=".5"/>'
            s += cir(480, 300, 40, fill='url(#g1)') + poly([(480, 206), (490, 236), (480, 256), (470, 236)], fill=c1, op='.85')
    elif fam == 'ice':
        for k in range(3):
            y0 = 70 + k * 54
            ribbon = '<path d="M-120 %d Q 60 %d 240 %d T 600 %d T 960 %d T 1200 %d" fill="none" stroke="%s" stroke-width="%d" opacity=".26" stroke-linecap="round"/>' % (
                y0, y0 - 40, y0 + 10, y0 - 10, y0 + 24, y0 - 10, c2 if k % 2 else glow, 34 - k * 6)
            if anim:
                s += '<g><animateTransform attributeName="transform" type="translate" values="0 0;160 0;320 0" dur="%ds" repeatCount="indefinite"/>%s%s</g>' % (26 - k * 5, ribbon, ribbon.replace('M-120', 'M-240', 1).replace('T 1200', 'T 1040'))
            else:
                s += ribbon
        for i in range(7):
            x, y = rnd.randint(60, 900), rnd.randint(-80, 200)
            r = rnd.randint(6, 12)
            fl = poly(star_pts(x, y, r, r * .32, 6, 0), fill=c1, op='.7')
            if anim:
                fl = '<g transform="translate(%d %d)"><g><animateTransform attributeName="transform" type="translate" values="0 0;%d 380;0 0" dur="%ds" begin="-%ds" repeatCount="indefinite"/><animateTransform attributeName="transform" type="rotate" from="0" to="360" dur="14s" repeatCount="indefinite" additive="sum"/>%s</g></g>' % (x, -30, rnd.randint(-50, 50), rnd.randint(14, 24), rnd.randint(0, 18), poly(star_pts(0, 0, r, r * .32, 6, 0), fill=c1, op='.7'))
            s += fl
        s += '<path d="M0 420 L140 350 L280 420 Z" fill="%s" opacity=".28"/><path d="M610 420 L800 320 L960 420 Z" fill="%s" opacity=".24"/><path d="M360 420 L470 368 L590 420 Z" fill="%s" opacity=".22"/>' % (c2, c2, c1)
    elif fam == 'crystal':
        for i in range(6):
            x = 100 + i * 150 + rnd.randint(-20, 20)
            h = rnd.randint(120, 250)
            s += poly([(x, 420 - h), (x + 42, 420 - h + 50), (x + 56, 420), (x - 56, 420), (x - 42, 420 - h + 50)], fill=c2, op='.24', stroke=c1, sw=0) if False else ''
            s += poly([(x, 420 - h), (x + 42, 420 - h + 50), (x + 56, 420), (x - 56, 420), (x - 42, 420 - h + 50)], fill=c2, op='.26')
            s += poly([(x, 420 - h), (x + 42, 420 - h + 50), (x, 420 - h + 86)], fill=c1, op='.32')
        for i in range(5):
            x, y = rnd.randint(80, 880), rnd.randint(40, 220)
            g = poly(star_pts(x, y, 12, 4, 4, 0), fill=c1, op='.8') + poly(star_pts(x + 22, y + 26, 7, 2.4, 4, 0), fill=glow, op='.8')
            if anim:
                g = '<g><animateTransform attributeName="transform" type="translate" values="0 0;%d %d;0 0" dur="%ds" repeatCount="indefinite"/>%s</g>' % (rnd.randint(-16, 16), rnd.randint(-26, -8), rnd.randint(7, 12), g)
            s += g
    elif fam == 'city':
        s += cir(660, 190, 86, fill=c2, op='.5') + cir(660, 190, 58, fill=c1, op='.55')
        for k in range(5):
            yy = 146 + k * 20
            if anim:
                s += '<rect x="566" y="%d" width="188" height="7" fill="%s" opacity=".8"><animate attributeName="opacity" values=".55;.95;.55" dur="%ss" repeatCount="indefinite"/></rect>' % (yy, deep, 3 + k)
            else:
                s += rr(566, yy, 188, 7, fill=deep, op='.8')
        for i in range(16):
            x = i * 62 - 8 + rnd.randint(-8, 8)
            h = rnd.randint(70, 210)
            col = deep if i % 2 else '#12082a'
            s += rr(x, 420 - h, rnd.randint(44, 64), h, 3, fill=col, stroke=c2, sw=1.2, extra=' stroke-opacity=".45"')
            for k in range(3):
                wy = 420 - h + 16 + k * 26
                if wy < 400:
                    ch = '<rect x="%d" y="%d" width="8" height="10" fill="%s" opacity=".75">%s</rect>' % (x + 10, wy, c1 if (i + k) % 3 else glow, tw('.25;1;.25', 2 + (i + k) % 4, (i * .4) % 3) if anim else '')
                    s += ch + '<rect x="%d" y="%d" width="8" height="10" fill="%s" opacity=".6">%s</rect>' % (x + 28, wy, glow, tw('.2;.9;.2', 3 + (i + k) % 3, (i * .3) % 2) if anim else '')
        for k in range(5):
            s += '<path d="M0 %d H960" stroke="%s" stroke-width="1.5" opacity=".3"/>' % (300 + k * 30, c2)
        for k in range(7):
            x0 = 480 + (k - 3) * 70
            s += '<path d="M%d 420 L%d 300" stroke="%s" stroke-width="1.5" opacity=".28"/>' % (x0, 480 + (k - 3) * 26, c2)
        if anim:
            s += '<rect x="0" y="0" width="960" height="420" fill="url(#g1)" opacity=".3"><animate attributeName="opacity" values=".18;.36;.18" dur="4s" repeatCount="indefinite"/></rect>'
    elif fam == 'storm':
        for i in range(6):
            x = i * 180 - 40
            y = 40 + (i % 3) * 22
            g = '<ellipse cx="%d" cy="%d" rx="150" ry="44" fill="%s" opacity=".5"/>' % (x, y, deep)
            if anim:
                s += '<g><animateTransform attributeName="transform" type="translate" values="0 0;60 0;0 0" dur="%ds" repeatCount="indefinite"/>%s</g>' % (22 + i * 4, g)
            else:
                s += g
        for i, (bx, by, sc) in enumerate(((300, 70, 1.0), (650, 54, .8))):
            bolt = poly([(bx, by), (bx - 46 * sc, by + 130 * sc), (bx - 4 * sc, by + 130 * sc), (bx - 40 * sc, by + 250 * sc), (bx + 58 * sc, by + 100 * sc), (bx + 10 * sc, by + 100 * sc), (bx + 44 * sc, by)], fill=c1)
            if anim:
                s += '<g opacity="0">%s<animate attributeName="opacity" values="0;0;1;0;.55;0;0" dur="%ss" begin="%ss" repeatCount="indefinite"/></g>' % (bolt, 5 + i * 2, i * 1.7)
            else:
                s += '<g opacity=".5">%s</g>' % bolt
        for i in range(12):
            x, y = rnd.randint(20, 940), rnd.randint(40, 360)
            ln = '<path d="M%d %d l-10 34" stroke="%s" stroke-width="1.6" opacity=".4">%s</path>' % (x, y, c2, '<animateTransform attributeName="transform" type="translate" values="0 -40;0 90" dur="1.1s" repeatCount="indefinite"/>' if anim else '')
            s += ln
        s += '<polygon points="0,420 0,330 180,360 330,420" fill="#000" opacity=".45"/><polygon points="960,420 960,310 760,350 620,420" fill="#000" opacity=".45"/>'
    elif fam == 'ember':
        s += '<ellipse cx="480" cy="470" rx="560" ry="170" fill="%s" opacity=".35"/>' % c2
        for k in range(4):
            s += '<path d="M0 %d Q 240 %d 480 %d T 960 %d" fill="none" stroke="%s" stroke-width="3" opacity=".28">%s</path>' % (
                350 + k * 18, 330 + k * 18, 350 + k * 18, 350 + k * 18, c2 if k % 2 else glow, '<animate attributeName="d" values="M0 %d Q 240 %d 480 %d T 960 %d;M0 %d Q 240 %d 480 %d T 960 %d;M0 %d Q 240 %d 480 %d T 960 %d" dur="%ss" repeatCount="indefinite"/>' % (
                    350 + k * 18, 330 + k * 18, 350 + k * 18, 350 + k * 18, 350 + k * 18, 346 + k * 18, 350 + k * 18, 350 + k * 18, 350 + k * 18, 330 + k * 18, 350 + k * 18, 350 + k * 18, 8 + k * 2) if anim else '')
        for i in range(14):
            x, y, r = rnd.randint(30, 930), rnd.randint(180, 410), round(rnd.uniform(2, 5), 1)
            if anim:
                s += '<circle cx="%d" cy="%d" r="%s" fill="%s"><animateTransform attributeName="transform" type="translate" values="0 0;%d -%d;0 0" dur="%ss" begin="-%ss" repeatCount="indefinite"/><animate attributeName="opacity" values=".9;.1;.9" dur="%ss" begin="-%ss" repeatCount="indefinite"/></circle>' % (
                    x, y, r, c1 if i % 2 else c2, rnd.randint(-30, 30), rnd.randint(150, 300), round(rnd.uniform(5, 9), 1), round(rnd.uniform(0, 8), 1), round(rnd.uniform(5, 9), 1), round(rnd.uniform(0, 8), 1))
            else:
                s += cir(x, y, r, fill=c1 if i % 2 else c2, op='.7')
        s += '<ellipse cx="480" cy="420" rx="300" ry="40" fill="url(#g1)"/>'
    else:  # leaf (emerald)
        s += '<path d="M0 420 Q 200 300 420 420 Z" fill="#000" opacity=".35"/><path d="M520 420 Q 760 280 960 420 Z" fill="#000" opacity=".35"/>'
        for i in range(9):
            x, y, r = rnd.randint(40, 900), rnd.randint(50, 330), rnd.randint(9, 18)
            leaf = '<ellipse cx="0" cy="0" rx="%d" ry="%d" fill="%s" opacity=".55" transform="rotate(%d)"/>' % (r, r * .42, c2 if i % 2 else c1, rnd.randint(0, 180))
            if anim:
                s += '<g transform="translate(%d %d)"><g><animateTransform attributeName="transform" type="translate" values="0 0;%d %d;0 0" dur="%ds" repeatCount="indefinite"/>%s</g></g>' % (x, y, rnd.randint(-30, 30), rnd.randint(16, 40), rnd.randint(8, 14), leaf)
            else:
                s += '<g transform="translate(%d %d)">%s</g>' % (x, y, leaf)
        for i in range(6):
            x, y = rnd.randint(80, 880), rnd.randint(60, 300)
            s += cir(x, y, 3.4, fill=c1, op='.85', extra='')
    s += '<rect x="0" y="0" width="960" height="420" fill="none" stroke="%s" stroke-width="2" opacity=".35"/>' % c3
    return s + '</svg>'
