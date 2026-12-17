# -*- coding: utf-8 -*-
"""v4 cekirdek 2: metalik cerceve halkalari, taclar, animasyon katmanlari."""
import math
from gen_store_v4_core import *

KIND = {'solar': 'gold', 'golden_age': 'gold', 'imperium': 'crimson', 'royal': 'crimson', 'ember': 'fire',
        'frost': 'ice', 'ice_empire': 'crystal', 'crystal_kingdom': 'crystal', 'storm': 'storm', 'storm_god': 'storm',
        'cosmic': 'space', 'cosmic_legend': 'space', 'neon': 'neon', 'neon_future': 'neon', 'emerald': 'forest',
        'scholar': 'ink', 'dark_academy': 'ink', 'minimal': 'silver'}


def rot_ellipse(style, cx, cy, rad, size, ang, p, uid, op='.95'):
    """Halka uzerinde yaprak/dis gibi dondurulmus elips."""
    x, y = cx + math.cos(math.radians(ang)) * rad, cy + math.sin(math.radians(ang)) * rad
    return '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="url(#mg%s)" stroke="%s" stroke-width="%.1f" opacity="%s" transform="rotate(%.0f %.1f %.1f)"/>' % (
        x, y, size * 1.8, size * .62, uid, p['c3'], max(1.0, size * .14), op, ang + 90, x, y)


def ring_deco(style, cx, cy, r, w, uid, p, big=True):
    k = KIND.get(style, 'silver')
    c3, c2, c1, deep = p['c3'], p['c2'], p['c1'], p['deep']
    s = ''
    if k == 'gold':
        for sg in (-1, 1):
            for i in range(6):
                ang = -90 + sg * (16 + i * 12.5)
                s += rot_ellipse(style, cx, cy, r + (w * .2 if sg > 0 else w * .2), w * .95, ang, p, uid)
        s += poly(star_pts(cx, cy - r, w * 2.1, w * .9, 8, -90), fill='url(#mg%s)' % uid, stroke=c3, sw=max(1, w * .16))
        s += cir(cx, cy - r, w * .72, fill='url(#dc%s)' % uid, stroke=c1, sw=max(1, w * .18))
        s += cir(cx, cy + r, w * .95, fill='url(#dc%s)' % uid, stroke=c1, sw=max(1, w * .2))
        for a in (-30, 30, 150, 210):
            x, y = cx + math.cos(math.radians(a)) * r, cy + math.sin(math.radians(a)) * r
            s += cir(round(x, 1), round(y, 1), w * .34, fill=c1, op='.95')
    elif k == 'crimson':
        # kraliyet armasi: ust tac + taslar
        ty = cy - r - w * 1.1
        s += poly([(cx - w * 2.5, ty), (cx - w * 2.9, ty - w * 2.3), (cx - w * 1.2, ty - w * 1.1), (cx, ty - w * 3.1),
                   (cx + w * 1.2, ty - w * 1.1), (cx + w * 2.9, ty - w * 2.3), (cx + w * 2.5, ty)], fill='url(#mg%s)' % uid, stroke=c3, sw=max(1, w * .18))
        s += rr(cx - w * 2.45, ty - w * .55, w * 4.9, w * .6, w * .2, fill=c1, op='.85')
        for a in range(-75, 76, 30):
            x, y = cx + math.sin(math.radians(a)) * r, cy - math.cos(math.radians(a)) * r
            s += cir(round(x, 1), round(y, 1), w * .42, fill='url(#dc%s)' % uid, stroke=c1, sw=max(.8, w * .12))
        s += cir(cx, cy + r, w * .95, fill='url(#dc%s)' % uid, stroke=c1, sw=max(1, w * .2))
    elif k == 'fire':
        for a, sc in ((-90, 1.5), (-60, 1.05), (-120, 1.05), (-28, .8), (-152, .8)):
            x = cx + math.cos(math.radians(a)) * r
            y = cy + math.sin(math.radians(a)) * r
            tx, ty = cx + math.cos(math.radians(a)) * (r + w * 1.9 * sc), cy + math.sin(math.radians(a)) * (r + w * 1.9 * sc)
            s += '<path d="M%.1f %.1f Q %.1f %.1f %.1f %.1f Q %.1f %.1f %.1f %.1f Z" fill="url(#mv%s)" stroke="%s" stroke-width="%.1f"/>' % (
                x - w * .9, y, x - w * .6, ty + w * .4, tx, ty, x + w * .9, y - w * .2, x + w * .7, y + w * .4, uid, c3, max(1, w * .12))
        for a in (20, 58, 122, 160, 200, 240, 300, 340):
            x, y = cx + math.cos(math.radians(a)) * r, cy + math.sin(math.radians(a)) * r
            s += cir(round(x, 1), round(y, 1), w * .3, fill=c2, op='.95')
    elif k in ('ice', 'crystal'):
        angles = (-90, -30, 30, 90, 150, 210) if k == 'crystal' else (-90, 0, 90, 180, -45, 45, 135, 225)
        for i, a in enumerate(angles):
            x = cx + math.cos(math.radians(a)) * r
            y = cy + math.sin(math.radians(a)) * r
            L = w * (2.7 if (k == 'crystal' and i in (0, 3)) or (k == 'ice' and a in (-90, 90)) else 1.9)
            Wd = w * .95
            ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
            tipx, tipy = x + ca * L, y + sa * L
            nx, ny = -sa * Wd, ca * Wd
            s += poly([(x - nx, y - ny), (x + nx, y + ny), (tipx + nx * .25, tipy - sa * 0), (tipx - nx * .25, tipy)], fill='url(#mg%s)' % uid, stroke=c3, sw=max(1, w * .14))
            s += poly([(x, y), (x + nx, y + ny), (tipx, tipy)], fill=c1, op='.6')
            s += cir(round(x, 1), round(y, 1), Wd * .52, fill='url(#dc%s)' % uid, stroke=c1, sw=max(.8, w * .12))
    elif k == 'storm':
        for a in (-90, -18, 198):
            g = ['<g transform="rotate(%.0f %.1f %.1f)">' % (a + 90, cx, cy)]
            g.append(poly([(cx + w * .9, cy - r - w * 2.5), (cx - w * 1.4, cy - r + w * .1), (cx - w * .15, cy - r + w * .1),
                           (cx - w * .9, cy - r + w * 2.1), (cx + w * 1.6, cy - r - w * .5), (cx + w * .35, cy - r - w * .5)],
                          fill='url(#mg%s)' % uid, stroke=c3, sw=max(1, w * .14)))
            g.append('</g>')
            s += ''.join(g)
        s += cir(cx, cy + r, w * .95, fill='url(#dc%s)' % uid, stroke=c1, sw=max(1, w * .2))
        s += cir(cx, cy - r, w * .62, fill='url(#dc%s)' % uid, stroke=c1, sw=max(1, w * .18))
    elif k == 'space':
        s += '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="none" stroke="%s" stroke-width="%.1f" opacity=".85" transform="rotate(-24 %.1f %.1f)"/>' % (
            cx, cy, r + w * 1.25, w * 1.75, c1, max(1.2, w * .3), cx, cy)
        for a in (-24 - 180, -24):
            pass
        for dx, dy, rr_ in ((cx + math.cos(math.radians(-24)) * (r + w * 1.25), cy + math.sin(math.radians(-24)) * (r + w * 1.25), w * .85),
                            (cx - math.cos(math.radians(-24)) * (r + w * 1.25), cy - math.sin(math.radians(-24)) * (r + w * 1.25), w * .62)):
            s += cir(round(dx, 1), round(dy, 1), rr_, fill='url(#mg%s)' % uid, stroke=c3, sw=max(1, w * .14))
        s += '<path d="M%.1f %.1f A%.1f %.1f 0 1 0 %.1f %.1f A%.1f %.1f 0 0 1 %.1f %.1f Z" fill="url(#mg%s)" stroke="%s" stroke-width="%.1f"/>' % (
            cx - w * 1.9, cy - r - w * 3.2, w * 1.9, w * 1.9, cx - w * 1.9, cy - r + w * .6, w * 1.45, w * 1.45, cx - w * 1.9, cy - r - w * 3.2, uid, c3, max(1, w * .14))
        for a in (35, 145, 215, 325):
            x, y = cx + math.cos(math.radians(a)) * r, cy + math.sin(math.radians(a)) * r
            s += poly(star_pts(round(x, 1), round(y, 1), w * .9, w * .3, 4, 0), fill=c1)
    elif k == 'neon':
        s += cir(cx, cy, r + w * 1.45, fill='none', stroke=c2, sw=max(1, w * .3), op='.9', extra=' stroke-dasharray="%d %d"' % (int(w * 2.2), int(w * 1.4)))
        s += cir(cx, cy, r - w * .35, fill='none', stroke=c1, sw=max(1, w * .22), op='.8', extra=' stroke-dasharray="%d %d"' % (int(w * 5), int(w * 2)))
        for a in (45, 135, 225, 315):
            x = cx + math.cos(math.radians(a)) * (r + w * .4)
            y = cy + math.sin(math.radians(a)) * (r + w * .4)
            d = w * .7
            s += '<path d="M%.1f %.1f l %.1f %.1f l %.1f %.1f" fill="none" stroke="%s" stroke-width="%.1f" stroke-linecap="round" stroke-linejoin="round"/>' % (
                x + d, y - d, -d, d, d, d, c1, max(1.2, w * .34))
        s += poly([(cx, cy - r - w * 1.7), (cx + w * 1.1, cy - r - w * .2), (cx - w * 1.1, cy - r - w * .2)], fill='none', stroke=c2, sw=max(1.2, w * .34))
    elif k == 'forest':
        for sg in (-1, 1):
            for i in range(5):
                ang = 90 - sg * (28 + i * 13)
                s += rot_ellipse(style, cx, cy, r, w * .85, ang, p, uid)
        s += poly(star_pts(cx, cy + r, w * 1.5, w * .7, 6, 0), fill='url(#mg%s)' % uid, stroke=c3, sw=max(1, w * .14))
        for a in (-90, -45, 0, 45, 180, 225, 270, 315):
            x, y = cx + math.cos(math.radians(a)) * r, cy + math.sin(math.radians(a)) * r
            s += cir(round(x, 1), round(y, 1), w * .28, fill=c1, op='.9')
    elif k == 'ink':
        for a in (45, 135, 225, 315):
            x = cx + math.cos(math.radians(a)) * (r + w * .1)
            y2 = cy + math.sin(math.radians(a)) * (r + w * .1)
            d = w * 1.15
            sx, sy = (1 if x > cx else -1), (1 if y2 > cy else -1)
            s += '<path d="M%.1f %.1f h %.1f M%.1f %.1f v %.1f" fill="none" stroke="url(#mg%s)" stroke-width="%.1f" stroke-linecap="round"/>' % (
                x, y2 + sy * d, -sx * d, x, y2 + sy * d, -sy * d, uid, max(1.4, w * .42))
            s += cir(round(x + sx * d * .3, 1), round(y2 - sy * d * .3, 1), w * .34, fill=c1, op='.85')
        if style == 'dark_academy':
            for i in range(16):
                a = math.radians(i * 22.5 + 11)
                x1, y1 = cx + math.cos(a) * (r + w * .8), cy + math.sin(a) * (r + w * .8)
                x2, y2 = cx + math.cos(a) * (r + w * 1.7), cy + math.sin(a) * (r + w * 1.7)
                nx, ny = -math.sin(a) * w * .35, math.cos(a) * w * .35
                s += poly([(x1 - nx, y1 - ny), (x1 + nx, y1 + ny), (x2, y2)], fill=c2, op='.8')
        s += cir(cx, cy - r, w * .8, fill='url(#dc%s)' % uid, stroke=c1, sw=max(1, w * .16))
    else:  # silver / minimal
        s += cir(cx, cy, r + w * 1.15, fill='none', stroke=c1, sw=max(1, w * .2), op='.55')
        ty = cy - r
        s += poly([(cx, ty - w * 1.7), (cx + w * 1.0, ty), (cx, ty + w * 1.0), (cx - w * 1.0, ty)], fill='url(#mg%s)' % uid, stroke=c3, sw=max(1, w * .14))
        s += poly([(cx, ty - w * 1.7), (cx + w * 1.0, ty), (cx, ty + w * 1.0)], fill=c1, op='.55')
        for a in (0, 90, 180):
            x, y = cx + math.cos(math.radians(a)) * r, cy + math.sin(math.radians(a)) * r
            s += cir(round(x, 1), round(y, 1), w * .36, fill=c1, op='.95')
    return s


def ring_art(style, cx, cy, r, w, uid, p, glow=True, big=True):
    s = ''
    if glow:
        s += cir(cx, cy, r + w * 2.6, fill='url(#gw%s)' % uid)
    s += cir(cx, cy, r, fill='none', stroke=p['deep'], sw=w + max(3, w * .38), op='.85')
    s += cir(cx, cy, r, fill='none', stroke='url(#mg%s)' % uid, sw=w)
    s += cir(cx, cy, r + w * .46, fill='none', stroke=p['c2'], sw=max(1.2, w * .16), op='.85')
    s += cir(cx, cy, r - w * .3, fill='none', stroke=p['c1'], sw=max(1.0, w * .17), op='.8')
    s += ring_deco(style, cx, cy, r, w, uid, p, big)
    return s


def frame_svg(style):
    p = STYLES[style]
    uid = style
    bg = defs_metal(uid, p)
    cx, cy, r0, ringr, w = 256, 268, 138, 170, 21
    s = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><defs>%s<radialGradient id="bg%s" cx=".5" cy=".42" r=".75"><stop offset="0" stop-color="%s"/><stop offset=".55" stop-color="%s"/><stop offset="1" stop-color="%s"/></radialGradient></defs>' % (bg, uid, p['c3'], p['deep'], '#05040c')
    s += rr(0, 0, 512, 512, 44, fill='url(#bg%s)' % uid)
    s += rr(10, 10, 492, 492, 38, fill='none', stroke=p['c3'], sw=2, op='.6')
    for i in range(18):
        a = math.radians(i * 20)
        s += poly([(cx + math.cos(a - .05) * 200, cy + math.sin(a - .05) * 200), (cx + math.cos(a) * 250, cy + math.sin(a) * 250),
                   (cx + math.cos(a + .05) * 200, cy + math.sin(a + .05) * 200)], fill=p['c2'], op='.08')
    # avatar silueti
    s += cir(cx, cy, r0 + 6, fill='#0d0a1c', stroke=p['deep'], sw=4)
    s += cir(cx, cy, r0, fill='url(#bg%s)' % uid)
    s += cir(cx, cy - 24, 44, fill='url(#mg%s)' % uid, op='.9')
    s += '<path d="M%.1f %.1f Q %.1f %.1f %.1f %.1f L%.1f %.1f L%.1f %.1f Z" fill="url(#mg%s)" opacity=".82"/>' % (
        cx - 92, cy + 138, cx, cy + 8, cx + 92, cy + 138, cx + 88, cy + 150, cx - 88, cy + 150, uid)
    s += ring_art(style, cx, cy, ringr, w, uid, p)
    s += sparkles(style, cx, cy, 226, uid, 2, 8)
    return s + '</svg>'


def ov_frame_svg(style):
    p = STYLES[style]
    uid = style
    s = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256"><defs>%s</defs>' % defs_metal(uid, p)
    s += ring_art(style, 128, 128, 100, 9.5, uid, p, glow=True, big=False)
    s += sparkles(style, 128, 128, 118, uid, 5, 5)
    return s + '</svg>'


# ---------------- TACLAR (256x200, seffaf zemin; taban y=150 civari) ----------------
CROWN_T = {'solar': 'sun', 'golden_age': 'laurel', 'scholar': 'laurel_book', 'imperium': 'imperial', 'royal': 'royal',
           'frost': 'tiara', 'ice_empire': 'crystal_peak', 'crystal_kingdom': 'crystal_peak', 'ember': 'flame',
           'storm': 'horns', 'storm_god': 'horns', 'cosmic': 'halo', 'cosmic_legend': 'halo', 'neon': 'neon',
           'neon_future': 'neon', 'emerald': 'leafdiadem', 'dark_academy': 'mortar', 'minimal': 'band'}


def crown_svg(style, pal=None, uidk='c'):
    p = pal or STYLES[style]
    uid = uidk + style
    t = CROWN_T.get(style, 'royal')
    cen = 128
    s = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 200"><defs>%s<linearGradient id="cap%s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs>' % (defs_metal(uid, p), uid, p['c3'], p['deep'])
    s += '<ellipse cx="128" cy="164" rx="92" ry="16" fill="url(#gw%s)" opacity=".9"/>' % uid
    M, C1, C2, C3 = 'url(#mg%s)' % uid, p['c1'], p['c2'], p['c3']

    def gem(x, y, r):
        return cir(x, y, r, fill='url(#dc%s)' % uid, stroke=C1, sw=1.6) + cir(x - r * .28, y - r * .3, r * .3, fill='#fff', op='.8')

    if t in ('royal', 'imperial'):
        s += '<path d="M62 132 Q128 58 194 132 Z" fill="url(#cap%s)" stroke="%s" stroke-width="2"/>' % (uid, C2)
        if t == 'imperial':
            s += '<path d="M70 128 Q128 36 186 128" fill="none" stroke="%s" stroke-width="7" stroke-linecap="round"/>' % M
            s += '<path d="M70 128 Q128 36 186 128" fill="none" stroke="%s" stroke-width="1.5" opacity=".7"/>' % C1
            s += cir(cen, 44, 11, fill=M, stroke=C3, sw=2) + poly([(cen, 26), (cen + 4, 36), (cen, 40), (cen - 4, 36)], fill=C1)
        pk = [(48, 126, 42, 74), (88, 120, 74, 50), (128, 116, 100, 30 if t == 'imperial' else 40), (168, 120, 182, 50), (208, 126, 214, 74)]
        for (x1, yb, xt, yt) in pk:
            s += poly([(x1 - 11, yb), (xt, yt), (x1 + 11, yb)], fill=M, stroke=C3, sw=1.8)
            s += cir(xt, yt - 6, 6.5, fill=M, stroke=C3, sw=1.6) + cir(xt - 2, yt - 8, 2, fill='#fff', op='.85')
        s += rr(42, 122, 172, 34, 9, fill=M, stroke=C3, sw=2.4)
        s += rr(47, 126, 162, 7, 3, fill=C1, op='.55')
        for x in (64, 96, 160, 192):
            s += gem(x, 140, 5)
        s += gem(cen, 139, 9.5)
        s += rr(42, 150, 172, 5, 2, fill=C3, op='.6')
    elif t == 'sun':
        for i in range(9):
            a = math.radians(-160 + i * 17.5)
            x1, y1 = cen + math.cos(a) * 44, 140 + math.sin(a) * 44
            x2, y2 = cen + math.cos(a) * (68 + (16 if i == 4 else 0)), 140 + math.sin(a) * (68 + (16 if i == 4 else 0))
            nx, ny = -math.sin(a) * 9, math.cos(a) * 9
            s += poly([(x1 - nx, y1 - ny), (x2, y2), (x1 + nx, y1 + ny)], fill=M, stroke=C3, sw=1.5)
        s += gem(cen, 112, 15)
        for k in range(8):
            a = math.radians(k * 45)
            s += poly([(cen + math.cos(a) * 19, 112 + math.sin(a) * 19), (cen + math.cos(a + .2) * 27, 112 + math.sin(a + .2) * 27),
                       (cen + math.cos(a - .2) * 27, 112 + math.sin(a - .2) * 27)], fill=M)
        s += rr(46, 134, 164, 30, 9, fill=M, stroke=C3, sw=2.4) + rr(51, 138, 154, 6, 3, fill=C1, op='.55')
        for x in (72, 104, 152, 184):
            s += gem(x, 151, 4.6)
    elif t in ('laurel', 'laurel_book'):
        for sg in (-1, 1):
            s += '<path d="M128 162 Q %.1f 152 %.1f 132 Q %.1f 104 128 86" fill="none" stroke="%s" stroke-width="5" stroke-linecap="round"/>' % (128 + sg * 80, 128 + sg * 70, 128 + sg * 34, C3)
            for i in range(8):
                ang = 180 + (i * 18) if sg < 0 else 360 - (i * 18)
                ang = 90 + sg * (18 + i * 15)
                x = cen + math.cos(math.radians(ang)) * (62 - i * 3.4)
                y = 126 + math.sin(math.radians(ang)) * 44
                s += '<ellipse cx="%.1f" cy="%.1f" rx="13" ry="5.6" fill="%s" stroke="%s" stroke-width="1.4" transform="rotate(%.0f %.1f %.1f)"/>' % (x, y, M, C3, ang + (90 if sg > 0 else -90), x, y)
        if t == 'laurel_book':
            s += '<path d="M104 142 Q116 134 128 142 Q140 134 152 142 L152 164 Q140 156 128 164 Q116 156 104 164 Z" fill="%s" stroke="%s" stroke-width="2"/>' % (M, C3)
            s += '<path d="M128 142 V164" stroke="%s" stroke-width="2.2"/>' % C3
        else:
            s += gem(cen, 136, 12) + poly(star_pts(cen, 136, 8, 3.4, 5), fill=C1, op='.7')
    elif t in ('tiara', 'crystal_peak'):
        shape = [(-66, 92), (-36, 62), (-12, 44), (0, 22), (12, 46), (36, 66), (66, 96)] if t == 'crystal_peak' else [(-64, 86), (-38, 70), (-22, 48), (0, 36), (22, 52), (38, 72), (64, 90)]
        for i, (dx, ty) in enumerate(shape):
            x = cen + dx
            hw = 13 if i == len(shape) // 2 else 10
            s += poly([(x - hw, 146), (x, ty), (x + hw, 146)], fill=M, stroke=C3, sw=1.6)
            s += poly([(x, ty), (x + hw, 146), (x, 146)], fill=C1, op='.5')
        s += rr(48, 136, 160, 24, 8, fill=M, stroke=C3, sw=2.2) + rr(53, 140, 150, 5, 2.5, fill=C1, op='.55')
        for x in (72, 100, 156, 184):
            s += gem(x, 149, 4)
        s += gem(cen, 149, 6.5)
        if t == 'crystal_peak':
            s += poly(star_pts(cen, 26, 11, 4, 6, 0), fill=C1, op='.95')
    elif t == 'flame':
        s += rr(58, 134, 140, 30, 10, fill=M, stroke=C3, sw=2.2) + rr(63, 138, 130, 6, 3, fill=C1, op='.5')
        for dx, h, w in ((-42, 34, 14), (-18, 52, 16), (8, 30, 13), (32, 46, 15), (52, 26, 11)):
            x = cen + dx
            s += '<path d="M%.1f 134 C%.1f %.1f %.1f %.1f %.1f %.1f C%.1f %.1f %.1f %.1f %.1f 134 Z" fill="%s" stroke="%s" stroke-width="1.6"/>' % (
                x - w, x - w * 1.1, 134 - h * .5, x - w * .2, 134 - h * .72, x, 134 - h, x + w * .8, 134 - h * .6, x + w * 1.1, 134 - h * .25, x + w, M, C3)
            s += '<path d="M%.1f 134 C%.1f %.1f %.1f %.1f %.1f %.1f C%.1f %.1f %.1f 134 Z" fill="%s" opacity=".85"/>' % (
                x - w * .4, x - w * .2, 134 - h * .35, x, 134 - h * .55, x + w * .1, 134 - h * .72, x + w * .5, 134 - h * .45, x + w * .45, C1)
        s += gem(cen, 149, 6)
    elif t == 'horns':
        for sg in (-1, 1):
            g = '<g transform="translate(%d 0) scale(%d 1)">' % (cen, sg)
            g += poly([(18, 140), (22, 92), (36, 106), (48, 50), (62, 84), (76, 78), (62, 140)], fill=M, stroke=C3, sw=1.8)
            g += poly([(36, 106), (48, 50), (54, 100)], fill=C1, op='.5')
            g += '</g>'
            s += g
        s += rr(56, 134, 144, 28, 10, fill=M, stroke=C3, sw=2.2) + rr(61, 138, 134, 5, 2.5, fill=C1, op='.55')
        s += gem(cen, 148, 7.5)
        s += poly([(72, 86), (80, 96), (72, 96), (78, 110), (66, 96), (73, 96)], fill=C1) + poly([(184, 86), (176, 96), (184, 96), (178, 110), (190, 96), (183, 96)], fill=C1)
    elif t == 'halo':
        s += '<ellipse cx="128" cy="92" rx="74" ry="22" fill="none" stroke="%s" stroke-width="7" transform="rotate(-10 128 92)"/>' % M
        s += '<ellipse cx="128" cy="92" rx="74" ry="22" fill="none" stroke="%s" stroke-width="1.6" opacity=".7" transform="rotate(-10 128 92)"/>' % C1
        s += gem(cen, 70, 11)
        s += poly(star_pts(188, 70, 11, 4.2, 4, 0), fill=C1) + poly(star_pts(68, 74, 7, 2.8, 4, 0), fill=C2)
        s += '<path d="M86 138 Q128 112 170 138" fill="none" stroke="%s" stroke-width="3" stroke-linecap="round" opacity=".85"/>' % M
        s += rr(92, 134, 72, 14, 7, fill=M, stroke=C3, sw=1.8)
        s += cir(128, 141, 4.5, fill=C1)
    elif t == 'neon':
        s += poly([(50, 144), (62, 76), (92, 116), (128, 56), (164, 116), (194, 76), (206, 144)], fill='none', stroke=C2, sw=9, op='.28')
        s += poly([(50, 144), (62, 76), (92, 116), (128, 56), (164, 116), (194, 76), (206, 144)], fill='none', stroke='%s' % M, sw=4.6)
        s += poly([(50, 144), (62, 76), (92, 116), (128, 56), (164, 116), (194, 76), (206, 144)], fill='none', stroke=C1, sw=1.2, op='.85')
        s += rr(48, 138, 160, 16, 8, fill='url(#cap%s)' % uid, stroke=C2, sw=2.2)
        s += gem(cen, 120, 7)
        s += cir(62, 78, 4, fill=C1) + cir(194, 78, 4, fill=C1) + cir(128, 58, 4.5, fill=C1)
    elif t == 'leafdiadem':
        for sg in (-1, 1):
            for i in range(5):
                ang = 90 + sg * (24 + i * 16)
                x = cen + math.cos(math.radians(ang)) * 64
                y = 130 + math.sin(math.radians(ang)) * 44
                s += '<ellipse cx="%.1f" cy="%.1f" rx="15" ry="6.5" fill="%s" stroke="%s" stroke-width="1.5" transform="rotate(%.0f %.1f %.1f)"/>' % (x, y, M, C3, ang + (90 if sg > 0 else -90), x, y)
        s += rr(64, 134, 128, 24, 10, fill=M, stroke=C3, sw=2.2) + rr(69, 138, 118, 5, 2.5, fill=C1, op='.5')
        s += gem(cen, 146, 8.5) + gem(94, 146, 4.2) + gem(162, 146, 4.2)
    elif t == 'mortar':
        s += '<path d="M84 124 Q128 104 172 124 L166 156 Q128 168 90 156 Z" fill="url(#cap%s)" stroke="%s" stroke-width="2.2"/>' % (uid, C3)
        s += poly([(128, 58), (222, 96), (128, 136), (34, 96)], fill=M, stroke=C3, sw=2.6)
        s += poly([(128, 72), (192, 96), (128, 122), (64, 96)], fill=C1, op='.22')
        s += cir(cen, 96, 6.5, fill=M, stroke=C3, sw=1.8)
        s += '<path d="M192 98 Q214 118 208 156" fill="none" stroke="%s" stroke-width="4.2" stroke-linecap="round"/>' % M
        s += cir(208, 162, 7.5, fill='url(#mg%s)' % uid, stroke=C3, sw=1.8) + poly([(208, 166), (202, 184), (208, 180), (214, 184)], fill=C2)
        s += '<path d="M104 140 H152" stroke="%s" stroke-width="2" opacity=".7"/>' % C1
    else:  # band (minimal)
        s += rr(44, 136, 168, 24, 12, fill=M, stroke=C3, sw=2.2)
        s += rr(49, 140, 158, 5, 2.5, fill=C1, op='.65')
        for x in (72, 100, 156, 184):
            s += cir(x, 150, 3.2, fill=C1, op='.95')
        s += poly([(128, 108), (144, 138), (128, 168), (112, 138)], fill=M, stroke=C3, sw=2.2)
        s += poly([(128, 114), (137, 138), (128, 158)], fill=C1, op='.55')
    s += sparkles(style, 128, 112, 104, uid, 3, 5)
    return s + '</svg>'


def ov_anim_svg(style, anim=True):
    p = STYLES[style]
    uid = 'a' + style
    s = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256"><defs>%s</defs>' % defs_metal(uid, p)
    a1 = '<animateTransform attributeName="transform" type="rotate" from="0 128 128" to="360 128 128" dur="7s" repeatCount="indefinite"/>' if anim else ''
    a2 = '<animateTransform attributeName="transform" type="rotate" from="360 128 128" to="0 128 128" dur="11s" repeatCount="indefinite"/>' if anim else ''
    s += '<g>%s' % a1
    s += cir(128, 128, 110, fill='none', stroke=p['c2'], sw=2.6, op='.9', extra=' stroke-dasharray="46 30 12 30"')
    for a in (0, 120, 240):
        x, y = 128 + math.cos(math.radians(a + 15)) * 110, 128 + math.sin(math.radians(a + 15)) * 110
        s += poly(star_pts(round(x, 1), round(y, 1), 8.5, 3.2, 4, a), fill=p['c1'])
    s += '</g>'
    s += '<g>%s' % a2
    for a in (40, 160, 280):
        x, y = 128 + math.cos(math.radians(a)) * 119, 128 + math.sin(math.radians(a)) * 119
        s += cir(round(x, 1), round(y, 1), 3.6, fill=p['glow'], op='.95')
    s += '<path d="M%.1f %.1f A119 119 0 0 1 %.1f %.1f" fill="none" stroke="%s" stroke-width="2.2" opacity=".7"/>' % (
        128 + math.cos(math.radians(70)) * 119, 128 + math.sin(math.radians(70)) * 119,
        128 + math.cos(math.radians(150)) * 119, 128 + math.sin(math.radians(150)) * 119, p['c1'])
    s += '</g></svg>'
    return s


def anim_product_svg(style):
    p = STYLES[style]
    uid = 'p' + style
    s = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><defs>%s<radialGradient id="bg%s" cx=".5" cy=".48" r=".7"><stop offset="0" stop-color="%s"/><stop offset=".6" stop-color="%s"/><stop offset="1" stop-color="#05040c"/></radialGradient></defs>' % (defs_metal(uid, p), uid, p['c3'], p['deep'])
    s += rr(0, 0, 512, 512, 44, fill='url(#bg%s)' % uid) + rr(10, 10, 492, 492, 38, fill='none', stroke=p['c3'], sw=2, op='.6')
    s += cir(256, 256, 190, fill='url(#gw%s)' % uid)
    s += cir(256, 256, 120, fill='none', stroke=p['c2'], sw=3, op='.85')
    s += '<g><animateTransform attributeName="transform" type="rotate" from="0 256 256" to="360 256 256" dur="6s" repeatCount="indefinite"/>'
    s += cir(256, 256, 168, fill='none', stroke=p['c2'], sw=6, op='.95', extra=' stroke-dasharray="86 44 22 44"')
    for a in (0, 120, 240):
        x, y = 256 + math.cos(math.radians(a + 10)) * 168, 256 + math.sin(math.radians(a + 10)) * 168
        s += poly(star_pts(round(x, 1), round(y, 1), 17, 6.5, 4, a), fill=p['c1'])
    s += '</g>'
    s += '<g><animateTransform attributeName="transform" type="rotate" from="360 256 256" to="0 256 256" dur="9s" repeatCount="indefinite"/>'
    s += cir(256, 256, 198, fill='none', stroke=p['c1'], sw=2.2, op='.6', extra=' stroke-dasharray="10 26"')
    for a in (30, 150, 270):
        x, y = 256 + math.cos(math.radians(a)) * 194, 256 + math.sin(math.radians(a)) * 194
        s += cir(round(x, 1), round(y, 1), 7, fill=p['glow'], op='.95')
    s += '</g>'
    s += cir(256, 256, 104, fill='none', stroke=p['c1'], sw=2, op='.35')
    s += emblem(style, 256, 252, 72, uid, p)
    s += sparkles(style, 256, 256, 216, uid, 4, 7)
    return s + '</svg>'
