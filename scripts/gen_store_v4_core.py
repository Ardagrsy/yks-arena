# -*- coding: utf-8 -*-
"""YKS ARENA Magaza v4 sanat cekirdegi: paletler, amblemler, metalik cerceveler, taclar, animasyon katmanlari."""
import math

NEW = ['imperium', 'cosmic_legend', 'dark_academy', 'ice_empire', 'golden_age', 'neon_future', 'storm_god', 'crystal_kingdom']
OLD = ['solar', 'frost', 'ember', 'storm', 'cosmic', 'neon', 'emerald', 'royal', 'scholar', 'minimal']
ALL = NEW + OLD

STYLES = {
    'imperium':       dict(c1='#fff3c4', c2='#f2c14e', c3='#7a1f2b', glow='#f5c542', deep='#17060b'),
    'cosmic_legend':  dict(c1='#f3e8ff', c2='#a78bfa', c3='#4c1d95', glow='#c084fc', deep='#0a0522'),
    'dark_academy':   dict(c1='#f5e6cf', c2='#c9a26b', c3='#3b2a3f', glow='#c9a26b', deep='#0b0910'),
    'ice_empire':     dict(c1='#ffffff', c2='#9fe8ff', c3='#1e40af', glow='#7dd3fc', deep='#031226'),
    'golden_age':     dict(c1='#fffbe0', c2='#ffd257', c3='#a05a00', glow='#ffd257', deep='#1e1104'),
    'neon_future':    dict(c1='#e0ffff', c2='#22d3ee', c3='#d946ef', glow='#22d3ee', deep='#08051a'),
    'storm_god':      dict(c1='#f5f3ff', c2='#a5b4fc', c3='#3730a3', glow='#a78bfa', deep='#0b0828'),
    'crystal_kingdom':dict(c1='#fff0fb', c2='#f0abfc', c3='#38bdf8', glow='#f0abfc', deep='#120a20'),
    'solar':          dict(c1='#fff3c4', c2='#fbbf24', c3='#92400e', glow='#fbbf24', deep='#2a1703'),
    'frost':          dict(c1='#e0f7ff', c2='#67e8f9', c3='#1d4ed8', glow='#38bdf8', deep='#06182e'),
    'ember':          dict(c1='#ffe4c4', c2='#fb923c', c3='#b91c1c', glow='#f97316', deep='#2a0a05'),
    'storm':          dict(c1='#e0e7ff', c2='#818cf8', c3='#4338ca', glow='#a78bfa', deep='#120a33'),
    'cosmic':         dict(c1='#f5d0fe', c2='#c084fc', c3='#6d28d9', glow='#d946ef', deep='#1a0633'),
    'neon':           dict(c1='#cffafe', c2='#22d3ee', c3='#db2777', glow='#22d3ee', deep='#0c0722'),
    'emerald':        dict(c1='#ecfdf5', c2='#34d399', c3='#047857', glow='#34d399', deep='#031a12'),
    'royal':          dict(c1='#fff1f2', c2='#fb7185', c3='#9f1239', glow='#fb7185', deep='#1c040a'),
    'scholar':        dict(c1='#fef3c7', c2='#d6a35c', c3='#78350f', glow='#f59e0b', deep='#1a1008'),
    'minimal':        dict(c1='#ffffff', c2='#cbd5e1', c3='#64748b', glow='#e2e8f0', deep='#0f1117'),
}
RAR = {
    'normal':    dict(c1='#f8fafc', c2='#cbd5e1', c3='#64748b', glow='#cbd5e1', deep='#0f172a'),
    'rare':      dict(c1='#dbeafe', c2='#38bdf8', c3='#1d4ed8', glow='#38bdf8', deep='#071a33'),
    'epic':      dict(c1='#f5d0fe', c2='#c084fc', c3='#7c3aed', glow='#d946ef', deep='#190733'),
    'legendary': dict(c1='#fff7d6', c2='#fbbf24', c3='#92400e', glow='#fbbf24', deep='#2a1703'),
}
TIER = {'imperium': 4, 'cosmic_legend': 4, 'dark_academy': 3, 'ice_empire': 4, 'golden_age': 4, 'neon_future': 3,
        'storm_god': 4, 'crystal_kingdom': 4, 'solar': 4, 'frost': 3, 'ember': 3, 'storm': 3, 'cosmic': 4,
        'neon': 3, 'emerald': 2, 'royal': 4, 'scholar': 2, 'minimal': 1}
EMBLEM = {'solar': 'sun', 'frost': 'snow', 'ember': 'flame', 'storm': 'bolt', 'cosmic': 'planet', 'neon': 'tri',
          'emerald': 'leaf', 'royal': 'crown', 'scholar': 'book', 'minimal': 'diamond', 'imperium': 'star',
          'cosmic_legend': 'crescent', 'dark_academy': 'cap', 'ice_empire': 'snow', 'golden_age': 'laurel',
          'neon_future': 'tri', 'storm_god': 'bolt', 'crystal_kingdom': 'crystal'}


def rr(x, y, w, h, r=0, fill='none', stroke=None, sw=0, op=None, extra=''):
    s = '<rect x="%s" y="%s" width="%s" height="%s"%s fill="%s"' % (x, y, w, h, (' rx="%s"' % r) if r else '', fill)
    if stroke:
        s += ' stroke="%s" stroke-width="%s"' % (stroke, sw)
    if op is not None:
        s += ' opacity="%s"' % op
    return s + extra + '/>'


def cir(cx, cy, r, fill='none', stroke=None, sw=0, op=None, extra=''):
    s = '<circle cx="%s" cy="%s" r="%s" fill="%s"' % (cx, cy, r, fill)
    if stroke:
        s += ' stroke="%s" stroke-width="%s"' % (stroke, sw)
    if op is not None:
        s += ' opacity="%s"' % op
    return s + extra + '/>'


def poly(pts, fill='none', stroke=None, sw=0, op=None, extra=''):
    s = '<polygon points="%s" fill="%s"' % (' '.join('%.1f,%.1f' % (x, y) for x, y in pts), fill)
    if stroke:
        s += ' stroke="%s" stroke-width="%s" stroke-linejoin="round"' % (stroke, sw)
    if op is not None:
        s += ' opacity="%s"' % op
    return s + extra + '/>'


def star_pts(cx, cy, R, r, n=5, rot=-90):
    out = []
    for i in range(n * 2):
        a = math.radians(rot + i * 180.0 / n)
        rad = R if i % 2 == 0 else r
        out.append((cx + math.cos(a) * rad, cy + math.sin(a) * rad))
    return out


def defs_metal(uid, p):
    return ('<linearGradient id="mg%s" x1="0" y1="0" x2="1" y2="1">'
            '<stop offset="0" stop-color="%s"/><stop offset=".22" stop-color="%s"/><stop offset=".46" stop-color="%s"/>'
            '<stop offset=".62" stop-color="%s"/><stop offset=".82" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>'
            '<linearGradient id="mv%s" x1="0" y1="0" x2="0" y2="1">'
            '<stop offset="0" stop-color="%s"/><stop offset=".48" stop-color="%s"/><stop offset=".56" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>'
            '<linearGradient id="mr%s" x1="0" y1="0" x2="1" y2="0.35">'
            '<stop offset="0" stop-color="%s"/><stop offset=".5" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>'
            '<radialGradient id="gw%s" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="%s" stop-opacity=".85"/><stop offset=".55" stop-color="%s" stop-opacity=".28"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>'
            '<radialGradient id="dc%s" cx=".4" cy=".32" r=".75"><stop offset="0" stop-color="%s"/><stop offset=".55" stop-color="%s"/><stop offset="1" stop-color="%s"/></radialGradient>'
            % (uid, p['c3'], p['c1'], p['c2'], p['c1'], p['c3'], p['c2'],
               uid, p['c1'], p['c2'], p['c3'], p['c1'],
               uid, p['c3'], p['c1'], p['c2'],
               uid, p['glow'], p['c2'], p['c3'],
               uid, p['glow'], p['c3'], p['deep']))


def sparkles(style, cx, cy, R, uid, seed=0, n=7):
    p = STYLES[style]
    out = ''
    for i in range(n):
        a = math.radians((i * 360.0 / n) + seed * 23 + 11)
        rad = R * (0.72 + 0.28 * ((i * 37 + seed * 11) % 10) / 10.0)
        x, y = cx + math.cos(a) * rad, cy + math.sin(a) * rad
        sz = 3 + (i + seed) % 3
        out += poly(star_pts(x, y, sz * 1.9, sz * 0.55, 4, 0), fill=p['c1'], op='.9')
    return out


def emblem(style, cx, cy, r, uid, p):
    """Metalik amblem: stil -> sekil. url(#mg{uid}) dolgulu."""
    e = EMBLEM.get(style, 'star')
    m, h, dk = 'url(#mg%s)' % uid, p['c1'], 'rgba(0,0,0,.35)'
    if e == 'star':
        return poly(star_pts(cx, cy, r, r * .44, 5), fill=m, stroke=p['c3'], sw=r * .05) + poly(star_pts(cx, cy, r * .52, r * .22, 5), fill=p['c1'], op='.55')
    if e == 'sun':
        s = cir(cx, cy, r * .52, fill=m, stroke=p['c3'], sw=r * .05)
        for i in range(12):
            a = math.radians(i * 30)
            s += poly([(cx + math.cos(a - .07) * r * .64, cy + math.sin(a - .07) * r * .64),
                       (cx + math.cos(a) * r, cy + math.sin(a) * r),
                       (cx + math.cos(a + .07) * r * .64, cy + math.sin(a + .07) * r * .64)], fill=m)
        return s + cir(cx, cy, r * .3, fill=p['c1'], op='.6')
    if e == 'snow':
        s = ''
        for i in range(6):
            a = math.radians(i * 60)
            ex, ey = cx + math.cos(a) * r, cy + math.sin(a) * r
            s += '<path d="M%.1f %.1f L%.1f %.1f" stroke="%s" stroke-width="%.1f" stroke-linecap="round"/>' % (cx, cy, ex, ey, m, r * .13)
            for t in (.55, .78):
                bx, by = cx + math.cos(a) * r * t, cy + math.sin(a) * r * t
                for sg in (-1, 1):
                    a2 = a + sg * math.radians(42)
                    s += '<path d="M%.1f %.1f L%.1f %.1f" stroke="%s" stroke-width="%.1f" stroke-linecap="round"/>' % (bx, by, bx + math.cos(a2) * r * .24, by + math.sin(a2) * r * .24, p['c1'], r * .085)
        return s + poly(star_pts(cx, cy, r * .28, r * .12, 6, 0), fill=m)
    if e == 'flame':
        return ('<path d="M%.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f Z" fill="%s" stroke="%s" stroke-width="%.1f"/>'
                '<path d="M%.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f Z" fill="%s" opacity=".8"/>'
                % (cx, cy - r, cx + r * .5, cy - r * .35, cx + r * .85, cy + r * .3, cx + r * .38, cy + r * .78,
                   cx + r * .1, cy + r * .5, cx - r * .1, cy + r * .5, cx - r * .38, cy + r * .78,
                   cx - r * .85, cy + r * .3, cx - r * .45, cy - r * .4, cx - r * .1, cy - r * .15, m, p['c3'], r * .06,
                   cx, cy - r * .05, cx + r * .3, cy + r * .25, cx + r * .28, cy + r * .55, cx, cy + r * .72,
                   cx - r * .3, cy + r * .55, cx - r * .25, cy + r * .22, cx, cy - r * .05, p['c1']))
    if e == 'bolt':
        return poly([(cx + r * .18, cy - r), (cx - r * .62, cy + r * .12), (cx - r * .08, cy + r * .12), (cx - r * .3, cy + r),
                     (cx + r * .66, cy - r * .22), (cx + r * .1, cy - r * .22)], fill=m, stroke=p['c3'], sw=r * .05) + poly(
            [(cx + r * .12, cy - r * .82), (cx - r * .34, cy + r * .02), (cx + r * .02, cy + r * .02)], fill=p['c1'], op='.5')
    if e == 'planet':
        s = '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="none" stroke="%s" stroke-width="%.1f" transform="rotate(-22 %.1f %.1f)"/>' % (cx, cy, r * 1.12, r * .34, p['c1'], r * .11, cx, cy)
        s += cir(cx, cy, r * .58, fill='url(#mg%s)' % uid, stroke=p['c3'], sw=r * .05)
        s += '<path d="M%.1f %.1f A%.1f %.1f 0 0 0 %.1f %.1f" fill="none" stroke="%s" stroke-width="%.1f" transform="rotate(-22 %.1f %.1f)"/>' % (
            cx - r * 1.12, cy, r * 1.12, r * .34, cx + r * 1.12, cy, p['c1'], r * .11, cx, cy)
        s += '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="%s" opacity=".6"/>' % (cx - r * .16, cy - r * .18, r * .26, r * .11, p['c1'])
        s += poly(star_pts(cx + r * .66, cy - r * .62, r * .24, r * .09, 4, 0), fill=p['c1'])
        return s
    if e == 'crescent':
        s = '<path d="M%.1f %.1f A%.1f %.1f 0 1 0 %.1f %.1f A%.1f %.1f 0 0 1 %.1f %.1f Z" fill="url(#mg%s)" stroke="%s" stroke-width="%.1f"/>' % (
            cx - r * .12, cy - r * .84, r * .95, r * .95, cx - r * .12, cy + r * .95, r * .74, r * .74, cx - r * .12, cy - r * .84, uid, p['c3'], r * .05)
        s += poly(star_pts(cx + r * .36, cy - r * .08, r * .42, r * .16, 5), fill=p['c1'])
        s += poly(star_pts(cx + r * .66, cy - r * .62, r * .2, r * .08, 4, 0), fill=p['c1'], op='.85')
        return s
    if e == 'tri':
        return (poly([(cx, cy - r), (cx + r * .95, cy + r * .78), (cx - r * .95, cy + r * .78)], fill='none', stroke=m, sw=r * .17)
                + poly([(cx, cy - r * .38), (cx + r * .38, cy + r * .38), (cx - r * .38, cy + r * .38)], fill=m, op='.9')
                + cir(cx, cy + r * .1, r * .14, fill=p['c1']))
    if e == 'leaf':
        s = ''
        for sg in (-1, 1):
            for i in range(3):
                a = math.radians(90 + sg * (24 + i * 24))
                x, y = cx + math.cos(a) * r * .62, cy + math.sin(a) * r * .62
                s += '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="%s" stroke="%s" stroke-width="%.1f" transform="rotate(%.0f %.1f %.1f)"/>' % (
                    x, y, r * .42, r * .2, m, p['c3'], r * .05, math.degrees(a), x, y)
        s += '<path d="M%.1f %.1f Q %.1f %.1f %.1f %.1f" fill="none" stroke="%s" stroke-width="%.1f" stroke-linecap="round"/>' % (
            cx, cy + r * .86, cx, cy + r * .1, cx, cy - r * .5, p['c2'], r * .08)
        return s + cir(cx, cy + r * .12, r * .16, fill=p['c1'])
    if e == 'crown':
        return (poly([(cx - r * .9, cy + r * .55), (cx - r * .98, cy - r * .42), (cx - r * .44, cy + r * .02), (cx, cy - r * .8),
                      (cx + r * .44, cy + r * .02), (cx + r * .98, cy - r * .42), (cx + r * .9, cy + r * .55)], fill=m, stroke=p['c3'], sw=r * .06)
                + rr(cx - r * .86, cy + r * .42, r * 1.72, r * .3, r * .1, fill=p['c1'], stroke=p['c3'], sw=r * .05, op='.9')
                + cir(cx, cy + r * .2, r * .14, fill=p['c3']) + cir(cx - r * .5, cy + r * .56, r * .08, fill=p['c3']) + cir(cx + r * .5, cy + r * .56, r * .08, fill=p['c3']))
    if e == 'book':
        return ('<path d="M%.1f %.1f Q %.1f %.1f %.1f %.1f L%.1f %.1f Q %.1f %.1f %.1f %.1f Z" fill="%s" stroke="%s" stroke-width="%.1f"/>'
                '<path d="M%.1f %.1f Q %.1f %.1f %.1f %.1f L%.1f %.1f Q %.1f %.1f %.1f %.1f Z" fill="%s" fill-opacity=".72" stroke="%s" stroke-width="%.1f"/>'
                '<path d="M%.1f %.1f V %.1f" stroke="%s" stroke-width="%.1f"/>'
                % (cx, cy - r * .5, cx - r * .5, cy - r * .72, cx - r * .92, cy - r * .46, cx - r * .92, cy + r * .62, cx - r * .46, cy + r * .42, cx, cy + r * .7, m, p['c3'], r * .05,
                   cx, cy - r * .5, cx + r * .5, cy - r * .72, cx + r * .92, cy - r * .46, cx + r * .92, cy + r * .62, cx + r * .46, cy + r * .42, cx, cy + r * .7, m, p['c3'], r * .05,
                   cx, cy - r * .46, cy + r * .66, p['c1'], r * .07))
    if e == 'cap':
        return (poly([(cx, cy - r * .72), (cx + r, cy - r * .3), (cx, cy + r * .12), (cx - r, cy - r * .3)], fill=m, stroke=p['c3'], sw=r * .05)
                + '<path d="M%.1f %.1f Q %.1f %.1f %.1f %.1f Z" fill="%s" stroke="%s" stroke-width="%.1f"/>' % (cx - r * .5, cy - r * .1, cx, cy + r * .6, cx + r * .5, cy - r * .1, p['c3'], p['c1'], r * .05)
                + '<path d="M%.1f %.1f Q %.1f %.1f %.1f %.1f" fill="none" stroke="%s" stroke-width="%.1f" stroke-linecap="round"/>' % (cx + r * .5, cy - r * .28, cx + r * .82, cy - r * .05, cx + r * .74, cy + r * .5, p['c1'], r * .08)
                + cir(cx + r * .74, cy + r * .6, r * .15, fill=m, stroke=p['c3'], sw=r * .04))
    if e == 'diamond':
        return (poly([(cx - r * .72, cy - r * .5), (cx + r * .72, cy - r * .5), (cx + r, cy - r * .08), (cx, cy + r * .85), (cx - r, cy - r * .08)], fill=m, stroke=p['c3'], sw=r * .05)
                + poly([(cx - r * .72, cy - r * .5), (cx + r * .72, cy - r * .5), (cx + r * .3, cy - r * .08), (cx - r * .3, cy - r * .08)], fill=p['c1'], op='.55')
                + '<path d="M%.1f %.1f L%.1f %.1f L%.1f %.1f M%.1f %.1f L%.1f %.1f" fill="none" stroke="%s" stroke-width="%.1f" opacity=".5"/>' % (
                    cx - r * .3, cy - r * .08, cx, cy + r * .85, cx + r * .3, cy - r * .08, cx, cy - r * .08, cx, cy + r * .85, p['c3'], r * .045))
    if e == 'laurel':
        s = ''
        for sg in (-1, 1):
            for i in range(6):
                a = math.radians(90 + sg * (26 + i * 13))
                x, y = cx + math.cos(a) * r * .74, cy + math.sin(a) * r * .74
                s += '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="%s" stroke="%s" stroke-width="%.1f" transform="rotate(%.0f %.1f %.1f)"/>' % (
                    x, y, r * .27, r * .12, m, p['c3'], r * .04, math.degrees(a) + (90 if sg > 0 else -90), x, y)
        return s + poly(star_pts(cx, cy + r * .05, r * .38, r * .16, 5), fill=p['c1'], stroke=p['c3'], sw=r * .04)
    # crystal
    s = ''
    for dx, h1, w1, col in ((-.58, .62, .26, 'url(#mg%s)' % uid), (.0, .96, .3, p['c1']), (.58, .7, .26, 'url(#mg%s)' % uid)):
        x = cx + dx * r
        s += poly([(x, cy - r * h1), (x + r * w1, cy - r * h1 + r * w1 * 1.1), (x + r * w1 * .8, cy + r * .7), (x - r * w1 * .8, cy + r * .7), (x - r * w1, cy - r * h1 + r * w1 * 1.1)], fill=col, stroke=p['c3'], sw=r * .05)
        s += poly([(x, cy - r * h1), (x + r * w1, cy - r * h1 + r * w1 * 1.1), (x, cy - r * h1 + r * w1 * .6)], fill=p['c2'], op='.6')
    return s
