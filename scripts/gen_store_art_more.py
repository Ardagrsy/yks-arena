# -*- coding: utf-8 -*-
"""YKS ARENA Magaza v3: tema sahneleri, rozet, isim efekti, animasyon ve koleksiyon cizimleri."""
import math, random
from gen_store_art_base import RAR, STYLES, stars, sparkle, poly, snow, flame, bolt, defs, open_svg, close_svg, silh, leaves

def head(r, uid, seed):
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 800 600" width="800" height="600">' + defs(r, uid)
            + '<rect width="800" height="600" fill="#07030f"/>')

def grad(uid, x1, y1, x2, y2, stops, gid=None):
    gid = gid or ('g' + uid)
    st = ''.join('<stop offset="%s%%" stop-color="%s" stop-opacity="%s"/>' % (o, c, op) for o, c, op in stops)
    return '<linearGradient id="%s" x1="%s" y1="%s" x2="%s" y2="%s">%s</linearGradient>' % (gid, x1, y1, x2, y2, st)

# ------------------------------------------------------------------ TEMA SAHNELERI (profil arka planlari)
def theme_svg(r, style, uid):
    s = head(r, uid, 'th' + style)
    c1, c2, c3 = r['c1'], r['c2'], r['c3']
    G = ''
    if style == 'cosmic':
        s += '<rect width="800" height="600" fill="#080316"/>' + stars('cosmic-bg', 110)
        s += '<ellipse cx="290" cy="230" rx="330" ry="170" fill="#7c3aed" opacity="0.5" filter="url(#soft%s)" transform="rotate(-18 290 230)"/>' % uid
        s += '<ellipse cx="520" cy="300" rx="260" ry="130" fill="#db2777" opacity="0.34" filter="url(#soft%s)" transform="rotate(14 520 300)"/>' % uid
        s += '<ellipse cx="430" cy="280" rx="180" ry="90" fill="#38bdf8" opacity="0.28" filter="url(#glow%s)" transform="rotate(-8 430 280)"/>' % uid
        s += '<circle cx="640" cy="430" r="104" fill="url(#gls%s)"/><ellipse cx="640" cy="430" rx="170" ry="34" fill="none" stroke="#f5d0fe" stroke-width="9" opacity="0.75" transform="rotate(-18 640 430)"/>' % uid
        s += '<circle cx="624" cy="408" r="26" fill="#fff" opacity="0.25"/><circle cx="190" cy="140" r="34" fill="url(#met%s)" opacity="0.85"/>' % uid
        s += sparkle(170, 120, 20, '#fff') + sparkle(700, 130, 16, '#f5d0fe') + sparkle(520, 90, 12, '#fff') + sparkle(340, 470, 14, '#c4b5fd')
    elif style == 'neon':
        s += '<rect width="800" height="600" fill="#060316"/>'
        s += '<circle cx="400" cy="300" r="190" fill="#db2777" opacity="0.55" filter="url(#glow%s)"/>' % uid
        s += '<circle cx="400" cy="300" r="150" fill="url(#fl)"/><circle cx="400" cy="300" r="120" fill="#fdf2f8" opacity="0.85"/>'
        for i in range(6):
            y = 330 + i * 6
            s += '<rect x="230" y="%d" width="340" height="3" fill="#060316" opacity="0.85"/>' % y
        b = [(60, 230, 90, 250), (150, 170, 80, 310), (230, 250, 70, 230), (300, 130, 86, 350), (400, 220, 76, 260), (480, 100, 96, 380), (580, 190, 84, 290), (670, 150, 90, 330)]
        for x, y, w, h in b:
            s += '<rect x="%d" y="%d" width="%d" height="%d" fill="#0b0724" stroke="#22d3ee" stroke-opacity="0.35" stroke-width="1.5"/>' % (x, y, w, h)
            for k in range(6, h - 10, 22):
                for j in range(8, w - 10, 18):
                    if (k * 7 + j * 3 + x) % 5:
                        s += '<rect x="%d" y="%d" width="8" height="10" fill="%s" opacity="0.8"/>' % (x + j, y + k, '#f0abfc' if (j + k) % 3 else '#22d3ee')
        s += '<rect x="0" y="545" width="800" height="55" fill="url(#neonf)"/><defs><linearGradient id="neonf" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stop-color="#db2777" stop-opacity="0.5"/><stop offset="100%" stop-color="#060316"/></linearGradient></defs>'
        for i in range(-8, 9):
            s += '<line x1="%d" y1="600" x2="%d" y2="520" stroke="#22d3ee" stroke-width="2" opacity="0.55"/>' % (400 + i * 60, 400 + i * 12)
        s += '<line x1="0" y1="520" x2="800" y2="520" stroke="#f0abfc" stroke-width="4" filter="url(#glow%s)"/>' % uid
    elif style == 'scholar':
        s += '<rect width="800" height="600" fill="#160f0a"/>' + stars('scholar', 30, 800, 300, 240)
        s += '<rect x="480" y="48" width="250" height="190" rx="6" fill="#0b1230" stroke="url(#met%s)" stroke-width="6"/>' % uid
        s += '<circle cx="660" cy="100" r="24" fill="#fef3c7"/><circle cx="652" cy="94" r="22" fill="#0b1230" opacity="0.75"/>'
        s += '<line x1="605" y1="48" x2="605" y2="238" stroke="url(#met%s)" stroke-width="5"/><line x1="480" y1="142" x2="730" y2="142" stroke="url(#met%s)" stroke-width="5"/>' % (uid, uid)
        s += '<polygon points="150,90 470,330 180,470" fill="%s" opacity="0.16" filter="url(#soft%s)"/>' % (c1, uid)
        s += '<rect x="0" y="470" width="800" height="130" fill="url(#met%s)" opacity="0.35"/><rect x="0" y="470" width="800" height="10" fill="%s" opacity="0.5"/>' % (uid, c2)
        s += '<rect x="70" y="388" width="14" height="84" fill="url(#met%s)"/><path d="M30 388 L150 350 L170 398 L44 432 Z" fill="url(#met%s)" filter="url(#ds%s)"/>' % (uid, uid, uid)
        s += '<polygon points="52,428 168,394 300,560 0,540" fill="#fde68a" opacity="0.14" filter="url(#soft%s)"/>' % uid
        for k, (bx, bw, bh) in enumerate([(220, 190, 34), (236, 160, 30), (214, 204, 38)]):
            s += '<rect x="%d" y="%d" width="%d" height="%d" rx="5" fill="%s" stroke="%s" stroke-width="2"/>' % (bx, 452 - k * 30, bw, bh, ['#7c2d12', '#1e3a8a', '#3f6212'][k], c1)
            s += '<rect x="%d" y="%d" width="12" height="%d" fill="%s" opacity="0.8"/>' % (bx + 12, 452 - k * 30, bh, c1)
        s += '<path d="M470 420 Q540 394 606 420 Q672 394 736 420 L736 480 Q672 456 606 482 Q540 456 470 480 Z" fill="#f8fafc" opacity="0.92" stroke="%s" stroke-width="3"/>' % c2
        for k in range(4):
            s += '<line x1="500" y1="%d" x2="706" y2="%d" stroke="#334155" stroke-width="3" opacity="0.5"/>' % (436 + k * 10, 438 + k * 10)
        s += '<rect x="720" y="300" width="30" height="46" rx="6" fill="#f1f5f9"/><path d="M750 318 q24 0 24 22 t-24 22" fill="none" stroke="#f1f5f9" stroke-width="8"/>'
        s += '<line x1="0" y1="520" x2="800" y2="520" stroke="%s" stroke-width="2" opacity="0.35"/>' % c1
    elif style == 'solar':
        s += '<rect width="800" height="600" fill="#0b0703"/>' + stars('solar', 50)
        s += '<circle cx="400" cy="560" r="300" fill="%s" opacity="0.22" filter="url(#glow%s)"/>' % (c2, uid)
        for i in range(19):
            a = math.radians(-180 + i * 10)
            x2, y2 = 400 + math.cos(a) * 620, 560 + math.sin(a) * 520 if False else 560 + math.sin(a) * 560
            s += '<line x1="400" y1="560" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="3" opacity="0.28"/>' % (x2, y2 - 90, c2)
        s += '<circle cx="400" cy="560" r="220" fill="url(#gls%s)" opacity="0.5" filter="url(#glow%s)"/>' % (uid, uid)
        s += '<rect x="34" y="34" width="732" height="532" fill="none" stroke="url(#met%s)" stroke-width="2.5" opacity="0.8"/><rect x="46" y="46" width="708" height="508" fill="none" stroke="%s" stroke-width="1" opacity="0.45"/>' % (uid, c1)
        s += '<polygon points="400,58 424,92 400,126 376,92" fill="url(#met%s)"/>' % uid
        for sx in (-1, 1):
            s += '<path d="M%d 150 q40 30 0 60 q-40 30 0 60" fill="none" stroke="%s" stroke-width="2.5" opacity="0.55"/>' % (400 + sx * 250, c1)
        s += sparkle(140, 110, 15, c1) + sparkle(660, 470, 13, '#fff')
    elif style == 'frost':
        s += "<defs>%s%s</defs>" % (grad(uid, '0', '0', '0', '1', [(0, '#071a36', 1), (55, '#0c3c66', 1), (100, '#67e8f9', 0.75)]), grad(uid + 'm', '0', '0', '0', '1', [(0, '#dbeafe', 0.95), (100, '#1e3a8a', 0.9)], 'gm' + uid))
        s += '<rect width="800" height="600" fill="url(#g%s)"/>' % uid + stars('frost', 80, 800, 380, 300)
        for path, w, op in [('M-20 190 C150 110 260 260 430 160 S700 120 830 210', 26, 0.3), ('M-20 240 C170 180 320 320 470 220 S710 190 840 260', 14, 0.4)]:
            s += '<path d="%s" fill="none" stroke="#a5f3fc" stroke-width="%d" stroke-linecap="round" opacity="%s" filter="url(#soft%s)"/>' % (path, w, op, uid)
        s += '<polygon points="0,470 140,300 240,410 360,250 500,430 620,320 800,480 800,600 0,600" fill="url(#gm%s)"/>' % uid
        s += '<polygon points="140,300 172,344 140,372 108,344" fill="#fff" opacity="0.55"/><polygon points="360,250 396,300 360,330 324,300" fill="#fff" opacity="0.6"/><polygon points="620,320 650,356 620,380 590,356" fill="#fff" opacity="0.5"/>'
        s += '<rect x="0" y="470" width="800" height="130" fill="#03101f"/><rect x="0" y="470" width="800" height="130" fill="url(#gls%s)" opacity="0.14"/>' % uid
        s += snow(130, 110, 32, '#e0f7ff') + snow(690, 150, 24, '#a5f3fc') + sparkle(640, 80, 12, '#fff')
    elif style == 'ember':
        s += "<defs>%s</defs>" % grad(uid, '0', '0', '0', '1', [(0, '#1a0507', 1), (55, '#5b1408', 1), (100, '#f97316', 0.85)])
        s += '<rect width="800" height="600" fill="url(#g%s)"/>' % uid
        s += '<circle cx="400" cy="430" r="190" fill="#f97316" opacity="0.4" filter="url(#glow%s)"/>' % uid
        s += '<polygon points="120,600 340,270 420,360 470,300 700,600" fill="#140406"/>'
        s += '<path d="M340 270 L360 330 L330 360 L374 430 L352 470 L400 600" fill="none" stroke="url(#fl)" stroke-width="12" stroke-linejoin="round" filter="url(#glow%s)"/>' % uid
        s += '<path d="M470 300 L490 380 L460 420 L520 520 L500 600" fill="none" stroke="#fb923c" stroke-width="7" stroke-linejoin="round" opacity="0.9"/>'
        for x, y, sc in [(240, 560, 1.3), (580, 570, 1.2), (420, 590, 1.5), (660, 530, 0.9)]:
            s += flame(x, y, sc, c2, c3, 0.85)
        rnd = random.Random(5)
        for _ in range(44):
            s += '<circle cx="%d" cy="%d" r="%s" fill="%s" opacity="%s"/>' % (rnd.randint(40, 760), rnd.randint(60, 540), round(rnd.uniform(1.5, 4), 1), rnd.choice(['#fb923c', '#fde68a', '#f87171']), round(rnd.uniform(0.4, 0.95), 2))
    elif style == 'storm':
        s += "<defs>%s</defs>" % grad(uid, '0', '0', '0', '1', [(0, '#07061a', 1), (60, '#1e1b4b', 1), (100, '#4f46e5', 0.7)])
        s += '<rect width="800" height="600" fill="url(#g%s)"/>' % uid + stars('storm', 50, 800, 280, 240)
        for x, y, rx, ry in [(130, 120, 150, 60), (330, 90, 170, 70), (560, 130, 160, 66), (700, 90, 120, 54), (220, 190, 130, 46)]:
            s += '<ellipse cx="%d" cy="%d" rx="%d" ry="%d" fill="#0b0a24" opacity="0.85"/>' % (x, y, rx, ry)
        s += bolt(290, 110, 3.4) + bolt(520, 150, 2.6, True) + bolt(640, 300, 2.0, True) + bolt(170, 320, 1.6)
        s += '<path d="M180 500 L250 450 L210 500 L270 540 L226 542" fill="none" stroke="#c7d2fe" stroke-width="4" opacity="0.6"/>'
        rnd = random.Random(9)
        for _ in range(52):
            x = rnd.randint(20, 780); y = rnd.randint(240, 580)
            s += '<line x1="%d" y1="%d" x2="%d" y2="%d" stroke="#a5b4fc" stroke-width="2" opacity="0.35"/>' % (x, y, x - 10, y + 26)
    elif style == 'emerald':
        s += "<defs>%s</defs>" % grad(uid, '0', '0', '0', '1', [(0, '#02120c', 1), (55, '#053b2c', 1), (100, '#0f766e', 0.8)])
        s += '<rect width="800" height="600" fill="url(#g%s)"/>' % uid
        s += '<circle cx="560" cy="140" r="70" fill="#d1fae5" opacity="0.9"/><circle cx="560" cy="140" r="110" fill="#34d399" opacity="0.25" filter="url(#glow%s)"/>' % uid
        for i, (x, h, w) in enumerate([(40, 360, 90), (150, 300, 70), (250, 420, 110), (390, 320, 80), (500, 400, 100), (630, 330, 90), (730, 420, 90)]):
            s += '<polygon points="%d,600 %d,%d %d,%d %d,600" fill="#031a12" opacity="0.92"/>' % (x - w // 2, x, 600 - h, x + w // 2, 600 - h // 3, x + 20)
            s += '<polygon points="%d,600 %d,%d %d,%d %d,600" fill="#064e3b" opacity="0.7"/>' % (x - 14, x, 600 - h + 50, x + 14, 600 - h + 90, x + 4)
        for i in range(3):
            s += '<polygon points="560,150 %d,600 %d,600" fill="#a7f3d0" opacity="0.07"/>' % (280 + i * 160, 400 + i * 160)
        rnd = random.Random(3)
        for _ in range(36):
            s += '<circle cx="%d" cy="%d" r="%s" fill="#a7f3d0" opacity="%s"/>' % (rnd.randint(40, 760), rnd.randint(160, 560), round(rnd.uniform(1.5, 4.5), 1), round(rnd.uniform(0.35, 0.9), 2))
        s += sparkle(170, 120, 15, '#d1fae5') + sparkle(700, 470, 13, '#fff')
    elif style == 'royal':
        s += "<defs>%s</defs>" % grad(uid, '0', '0', '0', '1', [(0, '#2a0612', 1), (60, '#6b0f27', 1), (100, '#1a0309', 1)])
        s += '<rect width="800" height="600" fill="url(#g%s)"/>' % uid
        s += '<polygon points="320,0 480,0 640,600 160,600" fill="%s" opacity="0.14" filter="url(#soft%s)"/>' % (c2, uid)
        for sx in (-1, 1):
            x0 = 0 if sx < 0 else 800
            s += '<path d="M%d 0 L%d 0 Q%d 220 %d 420 Q%d 520 %d 600 L%d 600 Z" fill="#3f0a18" stroke="url(#met%s)" stroke-width="3" opacity="0.95"/>' % (x0, x0 + sx * 190, x0 + sx * 150, x0 + sx * 110, x0 + sx * 170, x0 + sx * 90, x0, uid)
            for k in range(4):
                s += '<path d="M%d 60 Q%d 250 %d 520" fill="none" stroke="%s" stroke-width="2.5" opacity="0.5"/>' % (x0 + sx * (50 + k * 34), x0 + sx * (20 + k * 36), x0 + sx * (30 + k * 24), c1)
        s += '<path d="M250 600 L250 250 Q400 60 550 250 L550 600" fill="none" stroke="url(#met%s)" stroke-width="4" opacity="0.65"/>' % uid
        s += '<path d="M344 140 L358 92 L384 122 L400 76 L416 122 L442 92 L456 140 Z" fill="url(#met%s)" stroke="%s" stroke-width="2.5" filter="url(#ds%s)"/>' % (uid, c3, uid)
        s += '<circle cx="400" cy="128" r="7" fill="#fff0f3" stroke="%s" stroke-width="2"/>' % c2 + sparkle(140, 120, 14, c1) + sparkle(660, 150, 12, '#fff')
    else:  # minimal
        s += "<defs>%s</defs>" % grad(uid, '0', '1', '0', '0', [(0, '#08080c', 1), (100, '#1c1c24', 1)])
        s += '<rect width="800" height="600" fill="url(#g%s)"/>' % uid
        s += '<rect x="42" y="42" width="716" height="516" fill="none" stroke="%s" stroke-width="1.5" opacity="0.55"/><rect x="54" y="54" width="692" height="492" fill="none" stroke="%s" stroke-width="1" opacity="0.22"/>' % (c1, c2)
        s += '<circle cx="400" cy="520" r="260" fill="%s" opacity="0.1" filter="url(#glow%s)"/>' % (c2, uid)
        s += '<line x1="330" y1="120" x2="470" y2="120" stroke="%s" stroke-width="1.5" opacity="0.7"/>' % c1
        s += '<polygon points="%s" fill="%s"/>' % (poly(400, 120, 10, 4, 0), c1)
        s += sparkle(670, 480, 11, c1, 0.8) + sparkle(120, 150, 8, '#fff', 0.7)
    s += '<rect width="800" height="600" fill="url(#vig%s)"/>' % uid
    return close_svg(s)

# ------------------------------------------------------------------ ROZETLER
def badge_svg(r, style, uid):
    s = open_svg(r, uid, 'bd' + style + uid)
    c1, c2, c3 = r['c1'], r['c2'], r['c3']
    s += '<circle cx="400" cy="292" r="184" fill="%s" opacity="0.24" filter="url(#soft%s)"/>' % (r['glow'], uid)
    s += '<path d="M330 388 L262 520 L338 492 L372 414 Z" fill="url(#met%s)" opacity="0.95"/><path d="M470 388 L538 520 L462 492 L428 414 Z" fill="url(#met%s)" opacity="0.95"/>' % (uid, uid)
    shield = 'M400 100 L552 162 L536 334 Q518 432 400 494 Q282 432 264 334 L248 162 Z'
    inner = 'M400 136 L520 186 L506 328 Q492 404 400 456 Q308 404 294 328 L280 186 Z'
    s += '<path d="%s" fill="url(#deep%s)" stroke="url(#met%s)" stroke-width="12" filter="url(#ds%s)"/>' % (shield, uid, uid, uid)
    s += '<path d="%s" fill="%s" opacity="0.2" stroke="%s" stroke-width="2.5"/>' % (inner, c2, c1)
    s += '<path d="%s" fill="none" stroke="%s" stroke-width="3" opacity="0.35" transform="scale(0.94) translate(24 18)"/>' % (inner, c1)
    cx, cy = 400, 290
    if style == 'frost':
        s += snow(cx, cy, 86, '#e0f7ff', 0.98) + '<polygon points="%s" fill="url(#gls%s)" stroke="#fff" stroke-width="3" filter="url(#glow%s)"/>' % (poly(cx, cy, 56, 6, 30), uid, uid)
        s += '<polygon points="%s" fill="#fff" opacity="0.55"/>' % poly(cx, cy, 30, 6, 30)
    elif style == 'ember':
        s += flame(cx, cy + 96, 1.9, c2, c3) + '<ellipse cx="400" cy="310" rx="50" ry="62" fill="#fef08a" opacity="0.85" filter="url(#glow%s)"/>' % uid
    elif style == 'storm':
        s += bolt(cx - 30, cy - 88, 3.0) + bolt(cx + 24, cy - 60, 2.1, True)
        s += '<polygon points="%s" fill="none" stroke="#e0e7ff" stroke-width="5" stroke-dasharray="40 22" filter="url(#glow%s)"/>' % (poly(cx, cy, 74, 8, 22.5), uid)
    elif style == 'cosmic':
        s += '<circle cx="400" cy="292" r="58" fill="url(#gls%s)"/><ellipse cx="400" cy="292" rx="92" ry="26" fill="none" stroke="url(#met%s)" stroke-width="7" transform="rotate(-20 400 292)"/>' % (uid, uid)
        s += '<circle cx="474" cy="252" r="9" fill="#fff"/>' + sparkle(344, 244, 14, c1)
    elif style == 'neon':
        s += '<polygon points="%s" fill="none" stroke="#22d3ee" stroke-width="9" filter="url(#glow%s)"/>' % (poly(cx, cy, 78, 6, 30), uid)
        s += '<polygon points="%s" fill="#0b0724" stroke="#f0abfc" stroke-width="4"/><polygon points="%s" fill="url(#met%s)"/>' % (poly(cx, cy, 52, 3, 30), poly(cx, cy, 30, 3, 30), uid)
    elif style == 'emerald':
        s += '<path d="M400 196 C458 244 452 318 400 372 C348 318 342 244 400 196 Z" fill="url(#gls%s)" stroke="#ecfdf5" stroke-width="3" filter="url(#glow%s)"/>' % (uid, uid)
        s += '<path d="M400 196 L400 372 M342 266 L458 266 M356 320 L444 320" stroke="#fff" stroke-width="2.5" opacity="0.6" fill="none"/>'
    elif style == 'royal':
        s += '<path d="M316 266 L334 200 L368 242 L400 176 L432 242 L466 200 L484 266 Z" fill="url(#met%s)" stroke="%s" stroke-width="3" filter="url(#ds%s)"/>' % (uid, c3, uid)
        s += '<rect x="316" y="266" width="168" height="26" rx="10" fill="url(#met%s)"/>' % uid
        for x, col in ((350, '#f43f5e'), (400, '#fff'), (450, '#f43f5e')):
            s += '<circle cx="%d" cy="232" r="8" fill="%s" stroke="%s" stroke-width="2"/>' % (x, col, c3)
        s += '<circle cx="400" cy="348" r="24" fill="#f43f5e" stroke="url(#met%s)" stroke-width="4"/>' % uid
    elif style == 'scholar':
        s += '<polygon points="%s" fill="url(#met%s)" filter="url(#glow%s)"/>' % (poly(cx, cy, 82, 4, 0), uid, uid)
        s += '<path d="M312 334 Q356 312 400 334 Q444 312 488 334 L488 358 Q444 336 400 360 Q356 336 312 358 Z" fill="#fef3c7" stroke="%s" stroke-width="3"/>' % c3
        s += '<line x1="400" y1="314" x2="400" y2="360" stroke="%s" stroke-width="4"/>' % c3
    elif style == 'minimal':
        s += '<polygon points="%s" fill="none" stroke="%s" stroke-width="3"/><polygon points="%s" fill="url(#met%s)"/>' % (poly(cx, cy, 84, 4, 0), c1, poly(cx, cy, 46, 4, 0), uid)
        s += '<circle cx="400" cy="292" r="10" fill="%s"/>' % c1
    else:  # solar
        s += '<polygon points="%s" fill="url(#met%s)" filter="url(#glow%s)" stroke="%s" stroke-width="2"/>' % (star_pts(400, 292, 86, 36), uid, uid, c3)
        s += '<polygon points="%s" fill="#fff" opacity="0.55"/>' % star_pts(400, 292, 48, 20)
        s += '<path d="M318 140 L340 98 L372 128 L400 78 L428 128 L460 98 L482 140 Z" fill="url(#met%s)" stroke="%s" stroke-width="2"/>' % (uid, c3)
        s += '<circle cx="400" cy="78" r="9" fill="%s"/>' % c1
    for dx in (-42, 0, 42):
        s += '<path d="M%d 418 l11 13 l-11 13 l-11 -13 Z" fill="%s" opacity="0.95" stroke="%s" stroke-width="1.5"/>' % (400 + dx, 'url(#met%s)' % uid if dx == 0 else c2, c1)
    s += sparkle(232, 200, 14, c1) + sparkle(576, 182, 12, '#fff') + sparkle(600, 384, 15, c2) + sparkle(198, 380, 10, '#fff')
    return close_svg(s)

def star_pts(cx, cy, outer, inner, n=5, rot=-90):
    pts = []
    for i in range(n * 2):
        rad = outer if i % 2 == 0 else inner
        a = math.radians(rot + i * 180.0 / n)
        pts.append('%.1f,%.1f' % (cx + rad * math.cos(a), cy + rad * math.sin(a)))
    return ' '.join(pts)

# ------------------------------------------------------------------ ISIM EFEKTLERI
def name_svg(r, style, uid):
    s = open_svg(r, uid, 'nf' + style + uid)
    c1, c2, c3 = r['c1'], r['c2'], r['c3']
    s += '<ellipse cx="400" cy="300" rx="292" ry="116" fill="%s" opacity="0.18" filter="url(#soft%s)"/>' % (r['glow'], uid)
    if style == 'solar':
        for i in range(11):
            a = math.radians(-158 + i * 15.6)
            s += '<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="4" stroke-linecap="round" opacity="0.85"/>' % (400 + math.cos(a) * 214, 272 + math.sin(a) * 122, 400 + math.cos(a) * (268 if i % 2 else 286), 272 + math.sin(a) * (158 if i % 2 else 170), c1)
        s += '<path d="M318 238 L336 198 L366 226 L400 170 L434 226 L464 198 L482 238 Z" fill="url(#met%s)" stroke="%s" stroke-width="2"/>' % (uid, c3)
    elif style == 'frost':
        s += snow(180, 190, 30, c1) + snow(628, 398, 24, c2) + '<polygon points="400,150 430,196 400,232 370,196" fill="url(#gls%s)" stroke="#fff" stroke-width="2"/>' % uid
    elif style == 'ember':
        s += flame(150, 380, 1.2, c2, c3, 0.9) + flame(650, 380, 1.2, c2, c3, 0.9) + flame(400, 190, 0.62, c2, c3, 0.9)
    elif style == 'storm':
        s += bolt(108, 150, 1.9) + bolt(672, 170, 1.7, True) + '<path d="M120 396 L200 362 L150 392 L220 414" fill="none" stroke="#e0e7ff" stroke-width="4" opacity="0.8"/>'
    elif style == 'cosmic':
        s += '<ellipse cx="400" cy="300" rx="290" ry="78" fill="none" stroke="%s" stroke-width="3" opacity="0.55" transform="rotate(-14 400 300)"/>' % c2
        s += '<circle cx="652" cy="232" r="22" fill="url(#gls%s)"/><ellipse cx="652" cy="232" rx="38" ry="9" fill="none" stroke="%s" stroke-width="3" transform="rotate(-22 652 232)"/>' % (uid, c1)
        s += '<circle cx="148" cy="372" r="13" fill="url(#met%s)"/>' % uid
    elif style == 'neon':
        s += '<rect x="150" y="176" width="500" height="14" rx="7" fill="#22d3ee" opacity="0.8" filter="url(#glow%s)"/>' % uid
        s += '<rect x="200" y="400" width="400" height="10" rx="5" fill="#f0abfc" opacity="0.8" filter="url(#glow%s)"/>' % uid
        s += '<path d="M96 250 L64 250 L64 350 L96 350 M704 250 L736 250 L736 350 L704 350" fill="none" stroke="#22d3ee" stroke-width="5" filter="url(#glow%s)"/>' % uid
    elif style == 'emerald':
        s += leaves(400, 300, 236, r, uid)
        s += '<path d="M600 160 C628 186 626 214 600 232 C574 214 572 186 600 160 Z" fill="url(#gls%s)"/>' % uid
    elif style == 'royal':
        s += '<path d="M318 176 L334 132 L364 160 L400 112 L436 160 L466 132 L482 176 Z" fill="url(#met%s)" stroke="%s" stroke-width="2.5"/>' % (uid, c3)
        s += '<circle cx="400" cy="122" r="8" fill="#f43f5e"/>'
    elif style == 'scholar':
        s += '<polygon points="%s" fill="url(#met%s)"/>' % (poly(400, 168, 26, 4, 0), uid) + '<line x1="250" y1="190" x2="550" y2="190" stroke="%s" stroke-width="2" opacity="0.6"/>' % c1
        s += '<path d="M286 396 Q343 374 400 398 Q457 374 514 396" fill="none" stroke="url(#met%s)" stroke-width="6" stroke-linecap="round"/>' % uid
    else:
        s += '<line x1="140" y1="262" x2="228" y2="262" stroke="%s" stroke-width="2.5" opacity="0.8"/><line x1="572" y1="262" x2="660" y2="262" stroke="%s" stroke-width="2.5" opacity="0.8"/>' % (c1, c1)
        s += '<line x1="200" y1="350" x2="600" y2="350" stroke="%s" stroke-width="1.5" opacity="0.5"/>' % c2
    txt = 'YKS ARENA'
    s += '<text x="400" y="336" text-anchor="middle" font-family="Segoe UI, Arial, sans-serif" font-weight="900" font-size="94" letter-spacing="3" fill="#05030d" opacity="0.85">%s</text>' % txt
    s += '<text x="400" y="328" text-anchor="middle" font-family="Segoe UI, Arial, sans-serif" font-weight="900" font-size="94" letter-spacing="3" fill="url(#ink%s)" stroke="%s" stroke-width="2.5" filter="url(#glow%s)">%s</text>' % (uid, c2, uid, txt)
    s += '<path d="M216 372 Q400 432 584 372" fill="none" stroke="url(#met%s)" stroke-width="6" stroke-linecap="round"/>' % uid
    s += '<path d="M300 394 Q400 430 500 394" fill="none" stroke="%s" stroke-width="2.5" stroke-linecap="round" opacity="0.8"/>' % c1
    s += '<path d="M400 408 l13 17 l-13 17 l-13 -17 Z" fill="url(#met%s)"/>' % uid
    s += sparkle(186, 192, 15, c1) + sparkle(616, 206, 12, '#fff') + sparkle(642, 400, 16, c2) + sparkle(156, 402, 10, '#fff')
    return close_svg(s)

# ------------------------------------------------------------------ ANIMASYON (CSS animasyonlu SVG)
def anim_svg(r, style, uid, aurora=False):
    c1, c2, c3 = r['c1'], r['c2'], r['c3']
    css = ('<style>'
           '.sp{animation:stspin 9s linear infinite}.sp2{animation:stspin 14s linear infinite reverse}.sp3{animation:stspin 22s linear infinite}'
           '.pl{animation:stpulse 2.6s ease-in-out infinite}.pl2{animation:stpulse 1.7s ease-in-out infinite}'
           '.fl{animation:stfloat 4.2s ease-in-out infinite}.fl2{animation:stfloat 5.6s ease-in-out infinite reverse}'
           '.tw{animation:sttw 1.8s ease-in-out infinite}'
           '@keyframes stspin{to{transform:rotate(360deg)}}'
           '@keyframes stpulse{0%,100%{opacity:.45}50%{opacity:1}}'
           '@keyframes stfloat{0%,100%{transform:translateY(0)}50%{transform:translateY(-14px)}}'
           '@keyframes sttw{0%,100%{opacity:.25}50%{opacity:1}}'
           '.sp,.sp2,.sp3{transform-origin:400px 300px}'
           '</style>')
    s = head(r, uid, 'an' + style + uid) + css + stars('an' + style, 70)
    s += '<circle cx="400" cy="300" r="200" fill="%s" opacity="0.24" filter="url(#glow%s)" class="pl"/>' % (r['glow'], uid)
    # yorungeler
    s += '<g class="sp"><ellipse cx="400" cy="300" rx="250" ry="98" fill="none" stroke="%s" stroke-width="3" opacity="0.7" stroke-dasharray="46 22" transform="rotate(-20 400 300)"/><circle cx="566" cy="166" r="13" fill="%s"/><circle cx="234" cy="434" r="8" fill="#fff"/></g>' % (c2, c1)
    s += '<g class="sp2"><ellipse cx="400" cy="300" rx="216" ry="80" fill="none" stroke="%s" stroke-width="2.5" opacity="0.6" transform="rotate(26 400 300)"/><circle cx="598" cy="372" r="10" fill="%s"/><polygon points="%s" fill="%s"/></g>' % (c1, c2, poly(190, 220, 9, 4, 0), c1)
    s += '<g class="sp3"><circle cx="400" cy="300" r="236" fill="none" stroke="%s" stroke-width="2" opacity="0.45" stroke-dasharray="3 16"/><circle cx="330" cy="66" r="5" fill="#fff"/></g>' % c1
    if style == 'ember' or style == 'solar':
        s += flame(260, 520, 1.5, c2, c3, 0.8) + flame(540, 520, 1.5, c2, c3, 0.8) + flame(400, 552, 1.8, c2, c3, 0.85)
    elif style == 'frost':
        s += '<g class="fl">' + snow(170, 180, 34, c1) + '</g><g class="fl2">' + snow(636, 410, 28, c2) + '</g>'
    elif style == 'storm':
        s += '<g class="tw">' + bolt(120, 100, 2.0) + bolt(676, 120, 1.8, True) + bolt(110, 420, 1.5) + '</g>'
        s += '<path d="M190 300 L250 268 L214 300 L268 330 L228 334" fill="none" stroke="#c7d2fe" stroke-width="5" class="pl2"/>'
    elif style == 'cosmic' or aurora:
        s += '<g class="fl"><path d="M20 330 C190 190 300 420 480 270 S700 190 790 290" fill="none" stroke="#34d399" stroke-width="18" stroke-linecap="round" opacity="0.42" filter="url(#soft%s)"/></g>' % uid
        s += '<g class="fl2"><path d="M0 300 C190 160 340 370 520 240 S720 180 800 250" fill="none" stroke="#a78bfa" stroke-width="13" stroke-linecap="round" opacity="0.55" filter="url(#soft%s)"/></g>' % uid
        s += '<g class="fl"><path d="M40 360 C230 250 360 440 540 310 S740 250 810 340" fill="none" stroke="#38bdf8" stroke-width="11" stroke-linecap="round" opacity="0.5" filter="url(#soft%s)"/></g>' % uid
    elif style == 'neon':
        for i in range(4):
            s += '<rect x="90" y="%d" width="620" height="4" rx="2" fill="%s" opacity="0.7" filter="url(#glow%s)" class="pl"/>' % (150 + i * 90, '#22d3ee' if i % 2 else '#f0abfc', uid)
    elif style == 'emerald':
        for i, (x, y) in enumerate([(180, 200), (620, 190), (640, 420), (200, 440), (400, 150)]):
            s += '<circle cx="%d" cy="%d" r="9" fill="#a7f3d0" opacity="0.9" filter="url(#glow%s)" class="%s"/>' % (x, y, uid, 'pl' if i % 2 else 'pl2')
    elif style == 'royal':
        s += '<g class="fl"><path d="M330 150 L346 104 L376 134 L400 86 L424 134 L454 104 L470 150 Z" fill="url(#met%s)" stroke="%s" stroke-width="2.5" transform="translate(0 30)"/></g>' % (uid, c3)
    elif style == 'minimal':
        s += '<g class="sp2"><polygon points="%s" fill="none" stroke="%s" stroke-width="2" opacity="0.7"/></g>' % (poly(400, 300, 214, 4, 0), c1)
    else:  # scholar
        s += '<g class="fl"><polygon points="%s" fill="url(#met%s)"/></g>' % (poly(400, 150, 28, 4, 0), uid)
        s += '<g class="sp2"><circle cx="400" cy="300" r="196" fill="none" stroke="%s" stroke-width="3" stroke-dasharray="8 18" opacity="0.7"/></g>' % c1
    s += '<circle cx="400" cy="300" r="150" fill="none" stroke="url(#met%s)" stroke-width="10" opacity="0.9"/>' % uid
    s += '<circle cx="400" cy="300" r="150" fill="none" stroke="%s" stroke-width="26" opacity="0.35" filter="url(#glow%s)" class="pl"/>' % (r['glow'], uid)
    s += '<circle cx="400" cy="300" r="118" fill="#0b0620" opacity="0.55"/>'
    s += '<g class="tw">' + sparkle(190, 180, 16, c1) + '</g><g class="tw" style="animation-delay:.6s">' + sparkle(610, 200, 13, '#fff') + '</g><g class="tw" style="animation-delay:1.1s">' + sparkle(630, 420, 16, c2) + '</g>'
    s += '</svg>\n'
    return s

# ------------------------------------------------------------------ KOLEKSIYON PARCALARI
def collectible_svg(r, style, uid):
    s = open_svg(r, uid, 'cl' + style + uid)
    c1, c2, c3 = r['c1'], r['c2'], r['c3']
    s += '<circle cx="400" cy="280" r="186" fill="%s" opacity="0.22" filter="url(#soft%s)"/>' % (r['glow'], uid)
    s += '<ellipse cx="400" cy="512" rx="160" ry="28" fill="#000" opacity="0.5"/>'
    s += '<path d="M280 486 L316 524 L484 524 L520 486 Z" fill="url(#deep%s)" stroke="url(#met%s)" stroke-width="4"/>' % (uid, uid)
    s += '<ellipse cx="400" cy="486" rx="120" ry="20" fill="%s" opacity="0.35"/>' % c2
    if style == 'frost':
        s += '<polygon points="400,96 494,202 470,404 400,462 330,404 306,202" fill="url(#gls%s)" filter="url(#glow%s)"/>' % (uid, uid)
        s += '<path d="M400 96 L400 462 M306 202 L400 286 L494 202 M330 404 L400 286 L470 404" fill="none" stroke="#fff" stroke-width="3" opacity="0.6"/>' + snow(400, 270, 58, '#fff', 0.8)
    elif style == 'solar':
        s += '<circle cx="400" cy="280" r="112" fill="none" stroke="url(#met%s)" stroke-width="18" filter="url(#ds%s)"/>' % (uid, uid)
        s += '<circle cx="400" cy="280" r="66" fill="url(#gls%s)"/>' % uid
        s += '<polygon points="%s" fill="url(#met%s)"/>' % (star_pts(400, 280, 60, 24), uid) + '<path d="M400 96 L400 140 M400 420 L400 464 M216 280 L260 280 M540 280 L584 280" stroke="%s" stroke-width="9" stroke-linecap="round"/>' % c1
    elif style == 'ember':
        s += '<circle cx="400" cy="300" r="96" fill="#7c2d12" stroke="url(#met%s)" stroke-width="8"/>' % uid + flame(400, 390, 2.3, c2, c3) + flame(330, 400, 1.3, c2, c3, 0.8) + flame(470, 400, 1.3, c2, c3, 0.8)
    elif style == 'storm':
        s += '<circle cx="400" cy="290" r="118" fill="url(#deep%s)" stroke="url(#met%s)" stroke-width="8" filter="url(#ds%s)"/>' % (uid, uid, uid)
        s += bolt(390, 172, 2.8) + '<circle cx="400" cy="290" r="146" fill="none" stroke="%s" stroke-width="3" stroke-dasharray="22 20"/>' % c1
    elif style == 'cosmic':
        s += '<circle cx="400" cy="280" r="106" fill="url(#gls%s)"/><ellipse cx="400" cy="280" rx="178" ry="44" fill="none" stroke="url(#met%s)" stroke-width="9" transform="rotate(-20 400 280)"/>' % (uid, uid)
        s += '<circle cx="342" cy="238" r="24" fill="#fff" opacity="0.28"/><circle cx="508" cy="304" r="14" fill="%s"/>' % c2
    elif style == 'neon':
        s += '<polygon points="%s" fill="#0b0724" stroke="#22d3ee" stroke-width="6" filter="url(#glow%s)"/>' % (poly(400, 280, 116, 6, 30), uid)
        s += '<polygon points="%s" fill="none" stroke="#f0abfc" stroke-width="4" transform="rotate(30 400 280)"/>' % poly(400, 280, 76, 3, 30)
        s += '<polygon points="%s" fill="url(#met%s)" opacity="0.9"/>' % (poly(400, 280, 38, 6, 30), uid)
    elif style == 'emerald':
        s += '<path d="M400 108 C504 190 494 344 400 438 C306 344 296 190 400 108 Z" fill="url(#gls%s)" stroke="#ecfdf5" stroke-width="3" filter="url(#glow%s)"/>' % (uid, uid)
        s += '<path d="M400 108 L400 438 M300 246 L500 246 M322 340 L478 340" fill="none" stroke="#fff" stroke-width="2.5" opacity="0.55"/>'
    elif style == 'royal':
        s += '<rect x="298" y="230" width="204" height="170" rx="22" fill="url(#deep%s)" stroke="url(#met%s)" stroke-width="6"/>' % (uid, uid)
        s += '<path d="M310 234 L332 164 L366 206 L400 142 L434 206 L468 164 L490 234 Z" fill="url(#met%s)" stroke="%s" stroke-width="3"/>' % (uid, c3)
        s += '<circle cx="400" cy="300" r="36" fill="#f43f5e" stroke="url(#met%s)" stroke-width="7"/><circle cx="388" cy="288" r="9" fill="#fff" opacity="0.6"/>' % uid
    elif style == 'scholar':
        s += '<path d="M292 360 Q346 330 400 360 Q454 330 508 360 L508 420 Q454 392 400 420 Q346 392 292 420 Z" fill="#f8fafc" stroke="%s" stroke-width="4"/>' % c2
        s += '<path d="M282 356 Q342 322 400 354 Q458 322 518 356 L508 344 Q454 316 400 344 Q346 316 292 344 Z" fill="url(#met%s)"/>' % uid
        s += '<line x1="400" y1="354" x2="400" y2="422" stroke="%s" stroke-width="5"/>' % c3
        for k in range(3):
            s += '<line x1="320" y1="%d" x2="372" y2="%d" stroke="#334155" stroke-width="4" opacity="0.5"/><line x1="428" y1="%d" x2="480" y2="%d" stroke="#334155" stroke-width="4" opacity="0.5"/>' % (366 + k * 14, 370 + k * 14, 366 + k * 14, 370 + k * 14)
        s += '<polygon points="%s" fill="url(#met%s)"/>' % (star_pts(400, 180, 56, 22), uid)
    else:
        s += '<polygon points="400,120 502,214 462,412 400,456 338,412 298,214" fill="url(#met%s)" filter="url(#glow%s)"/>' % (uid, uid)
        s += '<path d="M400 120 L400 456 M298 214 L400 300 L502 214" fill="none" stroke="#fff" stroke-width="2.5" opacity="0.6"/>'
    s += sparkle(246, 166, 15, c1) + sparkle(556, 176, 12, '#fff') + sparkle(594, 380, 15, c2) + sparkle(206, 366, 10, '#fff')
    return close_svg(s)
