# -*- coding: utf-8 -*-
"""YKS ARENA Magaza v3 sanat kutuphanesi: ortak yardimcilar, cerceve ve arka plan cizimleri."""
import math, random

RAR = {
    'normal':    {'c1': '#f1f5f9', 'c2': '#94a3b8', 'c3': '#475569', 'glow': '#94a3b8', 'deep': '#101828'},
    'rare':      {'c1': '#dbeafe', 'c2': '#38bdf8', 'c3': '#1d4ed8', 'glow': '#38bdf8', 'deep': '#071a33'},
    'epic':      {'c1': '#f5d0fe', 'c2': '#c084fc', 'c3': '#6d28d9', 'glow': '#d946ef', 'deep': '#190733'},
    'legendary': {'c1': '#fff7d6', 'c2': '#fbbf24', 'c3': '#92400e', 'glow': '#fbbf24', 'deep': '#2a1703'},
}
STYLES = {
    'solar':    {'c1': '#fff3c4', 'c2': '#fbbf24', 'c3': '#92400e', 'glow': '#fbbf24', 'deep': '#2a1703'},
    'frost':    {'c1': '#e0f7ff', 'c2': '#67e8f9', 'c3': '#1d4ed8', 'glow': '#38bdf8', 'deep': '#06182e'},
    'ember':    {'c1': '#ffe4c4', 'c2': '#fb923c', 'c3': '#b91c1c', 'glow': '#f97316', 'deep': '#2a0a05'},
    'storm':    {'c1': '#e0e7ff', 'c2': '#818cf8', 'c3': '#4338ca', 'glow': '#a78bfa', 'deep': '#120a33'},
    'cosmic':   {'c1': '#f5d0fe', 'c2': '#c084fc', 'c3': '#6d28d9', 'glow': '#d946ef', 'deep': '#1a0633'},
    'neon':     {'c1': '#cffafe', 'c2': '#22d3ee', 'c3': '#db2777', 'glow': '#22d3ee', 'deep': '#06121f'},
    'emerald':  {'c1': '#d1fae5', 'c2': '#34d399', 'c3': '#047857', 'glow': '#10b981', 'deep': '#04170f'},
    'royal':    {'c1': '#ffe4e6', 'c2': '#fb7185', 'c3': '#9f1239', 'glow': '#f43f5e', 'deep': '#24060f'},
    'scholar':  {'c1': '#fef3c7', 'c2': '#d6a35c', 'c3': '#78350f', 'glow': '#f59e0b', 'deep': '#1c1208'},
    'minimal':  {'c1': '#f8fafc', 'c2': '#a1a1aa', 'c3': '#3f3f46', 'glow': '#e4e4e7', 'deep': '#0b0b0f'},
}

def stars(seed, n=48, w=800, h=600, ymax=560):
    rnd = random.Random(seed); out = []
    for _ in range(n):
        x = round(rnd.uniform(14, w - 14), 1); y = round(rnd.uniform(12, ymax), 1)
        out.append('<circle cx="%s" cy="%s" r="%s" fill="#fff" opacity="%s"/>' % (x, y, round(rnd.uniform(0.6, 2.1), 2), round(rnd.uniform(0.2, 0.9), 2)))
    return ''.join(out)

def sparkle(x, y, s, col, op=0.95):
    return ('<path d="M{x} {y1} L{x1} {y} L{x} {y2} L{x2} {y} Z" fill="{col}" opacity="{op}"/>'
            '<circle cx="{x}" cy="{y}" r="{r}" fill="#fff" opacity="0.9"/>').format(
        x=x, y=y, x1=x + s, y1=y - s, y2=y + s, x2=x - s, col=col, op=op, r=max(2, round(s * 0.2, 1)))

def poly(cx, cy, rad, n, rot=0.0):
    pts = []
    for i in range(n):
        a = math.radians(rot + i * 360.0 / n)
        pts.append('%.1f,%.1f' % (cx + rad * math.cos(a), cy + rad * math.sin(a)))
    return ' '.join(pts)

def snow(cx, cy, rad, col, op=0.9):
    out = ''
    for i in range(6):
        a = math.radians(i * 60)
        x2, y2 = cx + math.cos(a) * rad, cy + math.sin(a) * rad
        out += '<line x1="%s" y1="%s" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%.1f" stroke-linecap="round" opacity="%s"/>' % (cx, cy, x2, y2, col, max(2, rad * 0.12), op)
        for k in (-1, 1):
            b = math.radians(i * 60 + k * 55)
            bx, by = cx + math.cos(a) * rad * 0.62, cy + math.sin(a) * rad * 0.62
            out += '<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="2" stroke-linecap="round" opacity="%s"/>' % (bx, by, bx + math.cos(b) * rad * 0.3, by + math.sin(b) * rad * 0.3, col, op * 0.85)
    return out

def flame(x, y, s, c2, c3, op=0.95):
    return ('<path d="M{x} {y} C{x1} {y1} {x2} {y2} {x3} {y3} C{x4} {y4} {x5} {y5} {x} {y0} '
            'C{x6} {y5} {x7} {y4} {x8} {y3} C{x9} {y2} {x10} {y1} {x} {y}Z" fill="url(#fl)" opacity="{op}"/>').format(
        x=x, y=y, y0=y - 96 * s, y1=y - 34 * s, y2=y - 62 * s, y3=y - 88 * s, y4=y - 58 * s, y5=y - 30 * s,
        x1=x - 16 * s, x2=x - 30 * s, x3=x - 4 * s, x4=x - 22 * s, x5=x - 26 * s,
        x6=x + 26 * s, x7=x + 22 * s, x8=x + 4 * s, x9=x + 30 * s, x10=x + 16 * s, op=op)

def bolt(x, y, s, flip=False, op=0.95):
    sx = -1 if flip else 1
    pts = [(0, 0), (14, 0), (4, 22), (17, 22), (-6, 56), (2, 32), (-10, 32)]
    return '<polygon points="%s" fill="url(#bol)" filter="url(#gl)" opacity="%s"/>' % (
        ' '.join('%.1f,%.1f' % (x + sx * px * s, y + py * s) for px, py in pts), op)

def defs(r, uid):
    return '''<defs>
 <radialGradient id="bg{uid}" cx="50%" cy="42%" r="80%"><stop offset="0%" stop-color="{glow}" stop-opacity="0.28"/><stop offset="44%" stop-color="#181038"/><stop offset="100%" stop-color="#07030f"/></radialGradient>
 <radialGradient id="vig{uid}" cx="50%" cy="50%" r="72%"><stop offset="56%" stop-color="#000" stop-opacity="0"/><stop offset="100%" stop-color="#000" stop-opacity="0.6"/></radialGradient>
 <linearGradient id="met{uid}" x1="0%" y1="0%" x2="100%" y2="100%"><stop offset="0%" stop-color="{c1}"/><stop offset="28%" stop-color="{c2}"/><stop offset="50%" stop-color="#ffffff"/><stop offset="72%" stop-color="{c2}"/><stop offset="100%" stop-color="{c3}"/></linearGradient>
 <linearGradient id="deep{uid}" x1="0%" y1="0%" x2="0%" y2="100%"><stop offset="0%" stop-color="{deep}"/><stop offset="100%" stop-color="#04020b"/></linearGradient>
 <linearGradient id="ink{uid}" x1="0%" y1="0%" x2="100%" y2="0%"><stop offset="0%" stop-color="{c2}"/><stop offset="34%" stop-color="#ffffff"/><stop offset="62%" stop-color="{c1}"/><stop offset="100%" stop-color="{c2}"/></linearGradient>
 <linearGradient id="gls{uid}" x1="0%" y1="0%" x2="100%" y2="100%"><stop offset="0%" stop-color="{c1}" stop-opacity="0.95"/><stop offset="55%" stop-color="{c2}" stop-opacity="0.75"/><stop offset="100%" stop-color="{c3}" stop-opacity="0.9"/></linearGradient>
 <linearGradient id="fl" x1="0%" y1="100%" x2="0%" y2="0%"><stop offset="0%" stop-color="#dc2626"/><stop offset="55%" stop-color="#fb923c"/><stop offset="100%" stop-color="#fef08a"/></linearGradient>
 <linearGradient id="bol" x1="0%" y1="0%" x2="0%" y2="100%"><stop offset="0%" stop-color="#ffffff"/><stop offset="50%" stop-color="#a5b4fc"/><stop offset="100%" stop-color="#6366f1"/></linearGradient>
 <filter id="glow{uid}" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="15" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
 <filter id="soft{uid}" x="-45%" y="-45%" width="190%" height="190%"><feGaussianBlur stdDeviation="8"/></filter>
 <filter id="ds{uid}" x="-30%" y="-30%" width="160%" height="160%"><feDropShadow dx="0" dy="10" stdDeviation="12" flood-color="#000" flood-opacity="0.5"/></filter>
 <filter id="gl" x="-80%" y="-80%" width="260%" height="260%"><feGaussianBlur stdDeviation="4" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
</defs>'''.format(uid=uid, **r)

def open_svg(r, uid, seed, stars_on=True):
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 800 600" width="800" height="600">'
            + defs(r, uid) + '<rect width="800" height="600" fill="url(#bg%s)"/>' % uid
            + (stars(seed) if stars_on else '')
            + '<rect width="800" height="600" fill="url(#vig%s)"/>' % uid)

def close_svg(extra=''):
    return extra + '</svg>\n'

def silh(uid, cx, cy, rad, r):
    """Cerceve urun gorselindeki avatar silueti."""
    return ('''<clipPath id="av{uid}"><circle cx="{cx}" cy="{cy}" r="{rad}"/></clipPath>
 <g clip-path="url(#av{uid})">
  <rect x="{x0}" y="{y0}" width="{d}" height="{d}" fill="#110926"/>
  <circle cx="{cx}" cy="{cy}" r="{r2}" fill="#2a1b63" opacity="0.85"/>
  <circle cx="{cx}" cy="{hy}" r="{hr}" fill="url(#met{uid})" opacity="0.95"/>
  <path d="M{a} {sy} Q{cx} {qy} {b} {sy} L{b} {by} L{a} {by} Z" fill="url(#met{uid})" opacity="0.9"/>
 </g>''').format(uid=uid, cx=cx, cy=cy, rad=rad, x0=cx - rad - 2, y0=cy - rad - 2, d=2 * rad + 4,
                 r2=round(rad * 0.8), hy=round(cy - rad * 0.18), hr=round(rad * 0.3),
                 a=cx - round(rad * 0.84), b=cx + round(rad * 0.84), sy=round(cy + rad * 0.36),
                 qy=round(cy - rad * 0.02), by=cy + rad + 4)

def leaves(cx, cy, R, r, uid):
    out = ''
    for sx in (-1, 1):
        for k in range(9):
            deg = 90 + sx * (14 + k * 8.6)
            a = math.radians(deg)
            x, y = cx + math.cos(a) * R, cy + math.sin(a) * R
            rot = math.degrees(a) + (90 if sx > 0 else -90)
            out += '<ellipse cx="%.1f" cy="%.1f" rx="24" ry="8.5" fill="url(#met{uid})" stroke="{c3}" stroke-width="1.2" transform="rotate(%.0f %.1f %.1f)" opacity="0.96"/>'.format(x, y, rot, x, y, uid=uid, c3=r['c3'])
    return out

# ------------------------------------------------------------------ CERCEVELER
def frame_svg(r, style, uid):
    cx, cy, R = 400, 300, 132
    s = open_svg(r, uid, 'fr' + style + uid)
    s += '<circle cx="400" cy="300" r="236" fill="none" stroke="%s" stroke-opacity="0.14" stroke-width="2"/>' % r['glow']
    s += '<circle cx="400" cy="300" r="214" fill="%s" opacity="0.2" filter="url(#soft%s)"/>' % (r['glow'], uid)
    # ---- arka suslemeler
    if style == 'solar':
        for i in range(18):
            a = math.radians(i * 20)
            r1, r2 = 168, 196 if i % 2 else 218
            s += '<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="4" stroke-linecap="round" opacity="0.8"/>' % (400 + math.cos(a) * r1, 300 + math.sin(a) * r1, 400 + math.cos(a) * r2, 300 + math.sin(a) * r2, r['c1'])
        s += leaves(400, 300, 182, r, uid)
        s += '<path d="M400 72 L438 112 L400 150 L362 112 Z" fill="url(#met%s)" stroke="%s" stroke-width="2"/>' % (uid, r['c3'])
        s += '<path d="M400 92 L419 112 L400 132 L381 112 Z" fill="%s"/>' % r['c1']
    elif style == 'frost':
        for k in range(6):
            a = math.radians(k * 60 + 30)
            x, y = 400 + math.cos(a) * 186, 300 + math.sin(a) * 186
            s += '<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="url(#gls%s)" stroke="%s" stroke-width="1.5" transform="rotate(%.0f %.1f %.1f)"/>' % (x, y - 18, x + 13, y, x, y + 22, x - 13, y, uid, r['c1'], k * 60 + 30, x, y)
        s += snow(142, 146, 34, r['c1']) + snow(660, 460, 26, r['c2'])
        s += '<circle cx="400" cy="300" r="196" fill="none" stroke="%s" stroke-width="2.5" stroke-dasharray="4 14" opacity="0.7"/>' % r['c1']
    elif style == 'ember':
        s += '<circle cx="400" cy="300" r="190" fill="%s" opacity="0.28" filter="url(#glow%s)"/>' % (r['c3'], uid)
        s += flame(300, 520, 1.25, r['c2'], r['c3']) + flame(500, 520, 1.25, r['c2'], r['c3']) + flame(400, 548, 1.45, r['c2'], r['c3'])
        rnd = random.Random(77)
        for _ in range(26):
            s += '<circle cx="%d" cy="%d" r="%s" fill="%s" opacity="%s"/>' % (rnd.randint(150, 650), rnd.randint(90, 520), round(rnd.uniform(1.5, 4), 1), rnd.choice(['#fb923c', '#fde68a', '#f87171']), round(rnd.uniform(0.4, 0.95), 2))
    elif style == 'storm':
        s += bolt(118, 92, 1.7) + bolt(690, 110, 1.5, True) + bolt(96, 430, 1.3) + bolt(716, 420, 1.4, True)
        s += '<path d="M170 300 L230 262 L196 300 L250 330 L210 334 L200 392 L176 322 Z" fill="url(#bol)" opacity="0.85" filter="url(#gl)"/>'
        s += '<circle cx="400" cy="300" r="190" fill="none" stroke="%s" stroke-width="3" stroke-dasharray="130 46 60 46" opacity="0.85"/>' % r['c1']
    elif style == 'cosmic':
        s += '<ellipse cx="400" cy="300" rx="244" ry="72" fill="none" stroke="%s" stroke-width="3" opacity="0.6" transform="rotate(-18 400 300)"/>' % r['c2']
        s += '<ellipse cx="400" cy="300" rx="214" ry="52" fill="none" stroke="%s" stroke-width="2" opacity="0.45" stroke-dasharray="3 11" transform="rotate(20 400 300)"/>' % r['c1']
        s += '<circle cx="612" cy="222" r="22" fill="url(#gls%s)"/><ellipse cx="612" cy="222" rx="36" ry="9" fill="none" stroke="%s" stroke-width="3" transform="rotate(-24 612 222)"/>' % (uid, r['c1'])
        s += '<circle cx="204" cy="388" r="12" fill="url(#met%s)"/>' % uid
        s += '<path d="M360 118 A62 62 0 1 0 360 226 A48 48 0 1 1 360 118 Z" fill="url(#met%s)"/>' % uid
    elif style == 'neon':
        s += '<polygon points="%s" fill="none" stroke="#22d3ee" stroke-width="5" opacity="0.85" filter="url(#glow%s)"/>' % (poly(400, 300, 226, 6, 30), uid)
        s += '<polygon points="%s" fill="none" stroke="#f0abfc" stroke-width="2.5" opacity="0.9" transform="rotate(30 400 300)"/>' % poly(400, 300, 198, 3, 30)
        for x in (120, 160, 600, 640, 680):
            s += '<line x1="%d" y1="70" x2="%d" y2="530" stroke="#22d3ee" stroke-width="2" opacity="0.25"/>' % (x, x)
    elif style == 'emerald':
        s += leaves(400, 300, 190, r, uid)
        for k in (-1, 0, 1):
            x = 400 + k * 52
            s += '<path d="M%d 500 l14 18 l-14 20 l-14 -20 Z" fill="url(#gls%s)" stroke="%s" stroke-width="1.5"/>' % (x, uid, r['c1'])
        s += '<circle cx="400" cy="300" r="206" fill="none" stroke="%s" stroke-width="1.5" stroke-opacity="0.5"/>' % r['c1']
    elif style == 'royal':
        s += '<path d="M318 112 L332 62 L366 94 L400 44 L434 94 L468 62 L482 112 Z" fill="url(#met%s)" stroke="%s" stroke-width="2.5" filter="url(#ds%s)"/>' % (uid, r['c3'], uid)
        s += '<circle cx="400" cy="60" r="8" fill="#f43f5e" stroke="%s" stroke-width="2"/><circle cx="332" cy="78" r="5" fill="%s"/><circle cx="468" cy="78" r="5" fill="%s"/>' % (r['c1'], r['c1'], r['c1'])
        for sx in (-1, 1):
            x = 400 + sx * 218
            s += '<path d="M%d 250 C%d 200 %d 180 %d 214 C%d 236 %d 268 %d 316 C%d 350 %d 344 %d 326 C%d 306 %d 322 %d 300" fill="none" stroke="url(#met%s)" stroke-width="7" stroke-linecap="round"/>' % (x, x + sx * 40, x + sx * 10, x + sx * 30, x + sx * 46, x + sx * 26, x + sx * 14, x - sx * 6, x + sx * 2, x + sx * 16, x + sx * 6, x - sx * 8, x - sx * 2, uid)
        s += '<circle cx="400" cy="300" r="192" fill="none" stroke="%s" stroke-width="2" stroke-dasharray="2 10" opacity="0.7"/>' % r['c1']
    elif style == 'scholar':
        for i in range(36):
            a = math.radians(i * 10)
            r1, r2 = 192, 206 if i % 3 else 214
            s += '<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="2" opacity="0.55"/>' % (400 + math.cos(a) * r1, 300 + math.sin(a) * r1, 400 + math.cos(a) * r2, 300 + math.sin(a) * r2, r['c1'])
        s += '<polygon points="%s" fill="url(#met%s)" filter="url(#ds%s)"/>' % (poly(400, 92, 34, 4, 0), uid, uid)
        s += '<path d="M286 520 Q343 494 400 520 Q457 494 514 520 L514 544 Q457 520 400 546 Q343 520 286 544 Z" fill="url(#gls%s)" stroke="%s" stroke-width="2"/>' % (uid, r['c1'])
    else:  # minimal
        for sx, sy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
            s += '<path d="M%d %d L%d %d" stroke="%s" stroke-width="4" stroke-linecap="round" opacity="0.9"/>' % (400 + sx * 208, 300 + sy * 172, 400 + sx * 196, 300 + sy * 172, r['c1'])
            s += '<path d="M%d %d L%d %d" stroke="%s" stroke-width="4" stroke-linecap="round" opacity="0.9"/>' % (400 + sx * 208, 300 + sy * 172, 400 + sx * 208, 300 + sy * 160, r['c1'])
    # ---- avatar + ana halka
    s += silh(uid, cx, cy, R - 16, r)
    w = {'minimal': 8, 'neon': 12, 'frost': 16}.get(style, 20)
    s += '<circle cx="400" cy="300" r="%d" fill="none" stroke="url(#met%s)" stroke-width="%d" filter="url(#ds%s)"/>' % (R, uid, w, uid)
    s += '<circle cx="400" cy="300" r="%d" fill="none" stroke="%s" stroke-width="2" opacity="0.85"/>' % (R - w // 2 - 2, r['c1'])
    s += '<circle cx="400" cy="300" r="%d" fill="none" stroke="%s" stroke-width="2.5" opacity="0.7"/>' % (R + w // 2 + 3, r['c2'])
    for i in range(12):
        a = math.radians(i * 30 + 15)
        s += '<circle cx="%.1f" cy="%.1f" r="%s" fill="#fff" opacity="%s"/>' % (400 + math.cos(a) * R, 300 + math.sin(a) * R, 3 if i % 2 else 2, 0.9 if i % 2 else 0.55)
    # ---- one cikan suslemeler
    if style == 'solar':
        s += '<path d="M352 468 L400 492 L448 468 L436 508 L400 524 L364 508 Z" fill="url(#met%s)"/><circle cx="400" cy="497" r="10" fill="%s" stroke="%s" stroke-width="2"/>' % (uid, r['c1'], r['c3'])
    elif style == 'frost':
        s += '<polygon points="400,68 424,104 400,140 376,104" fill="url(#gls%s)" stroke="#fff" stroke-width="2"/>' % uid
    elif style == 'ember':
        s += flame(400, 174, 0.62, r['c2'], r['c3'])
        s += '<path d="M338 470 Q370 500 400 470 Q430 500 462 470 L456 502 Q428 520 400 496 Q372 520 344 502 Z" fill="url(#met%s)"/>' % uid
    elif style == 'storm':
        s += '<polygon points="400,60 430,100 400,128 370,100" fill="url(#met%s)" stroke="#fff" stroke-width="2" filter="url(#glow%s)"/>' % (uid, uid)
    elif style == 'cosmic':
        s += '<polygon points="%s" fill="url(#met%s)" filter="url(#glow%s)"/>' % (poly(400, 112, 30, 4, 0), uid, uid)
    elif style == 'neon':
        s += '<polygon points="400,46 436,84 400,122 364,84" fill="none" stroke="#22d3ee" stroke-width="5" filter="url(#glow%s)"/>' % uid
        s += '<polygon points="400,66 418,84 400,102 382,84" fill="#f0abfc"/>'
    elif style == 'emerald':
        s += '<path d="M400 84 C430 112 428 144 400 162 C372 144 370 112 400 84 Z" fill="url(#gls%s)" stroke="%s" stroke-width="2"/>' % (uid, r['c1'])
    elif style == 'royal':
        s += '<circle cx="400" cy="492" r="17" fill="#f43f5e" stroke="url(#met%s)" stroke-width="4"/><circle cx="400" cy="492" r="6" fill="#fff" opacity="0.8"/>' % uid
    elif style == 'scholar':
        s += '<polygon points="%s" fill="url(#met%s)"/>' % (poly(400, 128, 18, 4, 0), uid)
    else:
        s += '<circle cx="400" cy="146" r="4" fill="%s"/>' % r['c1']
    s += sparkle(222, 170, 15, r['c1']) + sparkle(596, 196, 11, '#fff') + sparkle(610, 420, 14, r['c2']) + sparkle(186, 408, 10, '#fff')
    return close_svg(s)
