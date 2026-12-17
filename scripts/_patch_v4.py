# -*- coding: utf-8 -*-
"""index.html ana script bloguna Magaza v4 (Asama 1) yamasi."""
import sys
p = 'index.html'
s = open(p, encoding='utf-8').read()
A = '<script type="text/plain" id="main-src">'
a = s.index(A); a = s.index('\n', a) + 1
b = s.index('</script>', a)
m = s[a:b]
orig_len = len(m)

def cut(start_marker, end_marker, new, include_end=False):
    global m
    i = m.index(start_marker)
    j = m.index(end_marker, i)
    if include_end:
        j += len(end_marker)
    m = m[:i] + new + m[j:]

def rep(old, new, count=1):
    global m
    assert m.count(old) >= count, 'BULUNAMADI: ' + old[:90]
    m = m.replace(old, new, count)

# 1) Kategoriler / yuvalar
rep(
"const STORE_CAT_LBL = { frame: 'Avatar Çerçevesi', theme: 'Profil Arka Planı', badge: 'Rozet', name_effect: 'İsim Efekti', anim_effect: 'Animasyon', collectible: 'Koleksiyon' };",
"const STORE_CAT_LBL = { frame: 'Profil Çerçevesi', crown: 'Taç ve Kafa Aksesuarı', theme: 'Profil Arka Planı', badge: 'Profil Rozeti', name_effect: 'İsim Efekti', anim_effect: 'Profil Animasyonu', ornament: 'Özel Profil Süslemesi', collectible: 'Koleksiyon' };\nconst STORE_NEW_SLOTS = ['crown', 'ornament'];")
rep("const STORE_SLOTS = ['frame', 'theme', 'badge', 'name_effect', 'anim_effect', 'collectible'];",
    "const STORE_SLOTS = ['frame', 'crown', 'theme', 'badge', 'name_effect', 'anim_effect', 'ornament', 'collectible'];")
rep("""  wand: '<path d="M4 20 16 8"/><path d="m14 4 1.2 2.8L18 8l-2.8 1.2L14 12l-1.2-2.8L10 8l2.8-1.2Z"/><path d="M19 14v3M17.5 15.5h3"/>'
});""",
"""  wand: '<path d="M4 20 16 8"/><path d="m14 4 1.2 2.8L18 8l-2.8 1.2L14 12l-1.2-2.8L10 8l2.8-1.2Z"/><path d="M19 14v3M17.5 15.5h3"/>',
  ornament: '<path d="M12 3l2 4.4 4.6 1.4-3.7 3.6.8 5.1L12 15.1 8.3 17.5l.8-5.1L5.4 8.8 10 7.4Z"/><circle cx="12" cy="11.4" r="1.3" fill="currentColor" stroke="none"/>'
});""")

# 2) Stiller (18)
cut("/* ---------- Koleksiyon stilleri (10 tema) ---------- */", "function storeStyleLabel(st)", r'''/* ---------- Koleksiyon stilleri (18 tema: 8 yeni koleksiyon + 10 klasik) ---------- */
const STORE_STYLE_ORDER = ['imperium', 'cosmic_legend', 'dark_academy', 'ice_empire', 'golden_age', 'neon_future', 'storm_god', 'crystal_kingdom', 'solar', 'frost', 'ember', 'storm', 'cosmic', 'neon', 'emerald', 'royal', 'scholar', 'minimal'];
const STORE_NEW_STYLES = ['imperium', 'cosmic_legend', 'dark_academy', 'ice_empire', 'golden_age', 'neon_future', 'storm_god', 'crystal_kingdom'];
const STORE_OLD_STYLES = ['solar', 'frost', 'ember', 'storm', 'cosmic', 'neon', 'emerald', 'royal', 'scholar', 'minimal'];
const STORE_STYLES = {
  imperium: { lbl: 'İmparatorluk Koleksiyonu', desc: 'Kızıl kadife, altın kartal arması ve hükümdar tacıyla hanedan ihtişamı.' },
  cosmic_legend: { lbl: 'Kozmik Efsane Koleksiyonu', desc: 'Derin uzay, yörüngeler ve yıldız tozundan doğan efsanevi uyum.' },
  dark_academy: { lbl: 'Karanlık Akademi', desc: 'Gece kütüphanesi, kehribar ışık ve gölge bilgeliği.' },
  ice_empire: { lbl: 'Buz İmparatorluğu', desc: 'Buzul sarayı, kristal zirveler ve auroralarla dondurucu bir imparatorluk.' },
  golden_age: { lbl: 'Altın Çağ', desc: 'Klasik altın çelenk, güneş arması ve zamansız parlaklık.' },
  neon_future: { lbl: 'Neon Gelecek', desc: 'Siber şehir ışıkları, camgöbeği-magenta neon ve geleceğin ritmi.' },
  storm_god: { lbl: 'Fırtına Tanrısı', desc: 'Yıldırım mızrakları, gök gürültüsü ve mor-mavi elektrik enerjisi.' },
  crystal_kingdom: { lbl: 'Kristal Krallık', desc: 'Prizma taçlar, pembe-mavi kristaller ve ışık kırılmaları.' },
  solar: { lbl: 'Solar Prestij', desc: 'Altın ve siyahın görkemli uyumu; güneş defnesi, taç ve prestij çizgileri.' },
  frost: { lbl: 'Buz Krallığı', desc: 'Buz kristalleri, kar taneleri ve aurora ışığıyla dondurucu bir zarafet.' },
  ember: { lbl: 'Alev Diyarı', desc: 'Kor alevleri, lav parıltıları ve sıcak metal dokunuşlar.' },
  storm: { lbl: 'Fırtına', desc: 'Yıldırım kıvılcımları ve elektrik mavisi enerji hatları.' },
  cosmic: { lbl: 'Galaksi', desc: 'Derin uzay, yörüngeler, nebula ve yıldız tozu.' },
  neon: { lbl: 'Neon Şehir', desc: 'Siberpunk neon tabelalar, camgöbeği ve magenta ışıklar.' },
  emerald: { lbl: 'Zümrüt Ormanı', desc: 'Zümrüt taşları, sarmaşıklar ve ateş böceği ışıltısı.' },
  royal: { lbl: 'Kraliyet', desc: 'Kızıl kadife, altın taç ve asil filigranlar.' },
  scholar: { lbl: 'Akademi', desc: 'YKS çalışma masası, kitaplar, sıcak lamba ve yıldızlı pencere.' },
  minimal: { lbl: 'Minimal', desc: 'Sade gümüş çizgiler ve ferah bir premium duruş.' }
};
/* Yeni koleksiyonlara ozgu ifadeler (klasik anahtar kelimelerden once denenir). */
const STORE_STYLE_UNIQUE = {
  imperium: ['imparatorluk', 'imparator', 'hanedan', 'hükümdar', 'hukumdar', 'sovereign', 'imperial', 'eclipse', 'tutulma', 'saltanat'],
  cosmic_legend: ['kozmik efsane', 'efsane kozmik', 'yıldız efsanesi', 'yildiz efsanesi', 'legend'],
  dark_academy: ['karanlık akademi', 'karanlik akademi', 'gölge akademi', 'golge akademi', 'gece okulu', 'karanlık kütüphane', 'karanlik kutuphane'],
  ice_empire: ['buz imparatorluğu', 'buz imparatorlugu', 'buz imparator', 'donmuş taht', 'donmus taht', 'kış tahtı', 'kis tahti'],
  golden_age: ['altın çağ', 'altin cag', 'altin cagi', 'altın dönem', 'altin donem'],
  neon_future: ['neon gelecek', 'siber gelecek', 'gelecek şehri', 'gelecek sehri', 'cyber future'],
  storm_god: ['fırtına tanrısı', 'firtina tanrisi', 'şimşek tanrısı', 'simsek tanrisi', 'gök gürültüsü', 'gok gurultusu'],
  crystal_kingdom: ['kristal krallık', 'kristal krallik', 'kristal saray', 'kristal taht', 'billur saray']
};
const STORE_STYLE_KEYS = {
  imperium: ['kral', 'kraliyet', 'taç', 'crown', 'monarch', 'saray', 'altın mühür'],
  cosmic_legend: ['kozmik', 'galaksi', 'nebula', 'yıldız', 'yildiz', 'uzay'],
  dark_academy: ['akademi', 'kütüphane', 'kutuphane', 'defter', 'kitap'],
  ice_empire: ['kutup', 'kış', 'kis', 'kar'],
  golden_age: ['altın', 'altin', 'gold', 'laurel', 'defne'],
  neon_future: ['neon', 'siber', 'cyber', 'hologram'],
  storm_god: ['fırtına', 'firtina', 'şimşek', 'simsek', 'yıldırım', 'yildirim', 'thunder'],
  crystal_kingdom: ['kristal', 'crystal', 'billur', 'pırlanta', 'pirlanta'],
  solar: ['solar', 'güneş', 'gunes', 'altın', 'altin', 'gold', 'laurel', 'defne', 'prestige', 'prestij', 'şafak', 'safak'],
  frost: ['frost', 'buz', 'ice', 'snow', 'karlı', 'karli', 'glacier', 'donuk'],
  ember: ['ember', 'alev', 'ateş', 'ates', 'fire', 'flame', 'lav', 'lava', 'magma', 'kızıl', 'kizil', 'phoenix', 'anka'],
  storm: ['storm', 'fırtına', 'firtina', 'şimşek', 'simsek', 'yıldırım', 'yildirim', 'thunder', 'lightning', 'volt', 'elektrik', 'electric'],
  cosmic: ['cosmic', 'kozmik', 'galaksi', 'galaxy', 'uzay', 'space', 'nebula', 'bulutsu', 'yıldız', 'yildiz', 'astro', 'aurora', 'meteor', 'gezegen', 'planet'],
  neon: ['neon', 'cyber', 'siber', 'şehir', 'sehir', 'city', 'synth', 'grid', 'hologram', 'arcade'],
  emerald: ['emerald', 'zümrüt', 'zumrut', 'orman', 'forest', 'yaprak', 'leaf', 'vines', 'sarmaşık', 'sarmasik'],
  royal: ['royal', 'kral', 'kraliyet', 'taç', 'crown', 'ruby', 'yakut', 'saray', 'hanedan', 'monarch'],
  scholar: ['scholar', 'akademi', 'academy', 'study', 'desk', 'kitap', 'book', 'kalem', 'pencil', 'çalışma', 'calisma', 'sınav', 'sinav', 'exam', 'kütüphane', 'kutuphane', 'defter', 'lamba'],
  minimal: ['minimal', 'sade', 'platinum', 'platin', 'clean', 'temiz', 'monokrom']
};
const STORE_RAR_STYLE = { normal: 'minimal', rare: 'storm', epic: 'cosmic_legend', legendary: 'golden_age' };
const STORE_FX_KIND = { solar: 'metal', golden_age: 'metal', imperium: 'metal', royal: 'royal', minimal: 'silver', dark_academy: 'silver', neon: 'neon', neon_future: 'neon', frost: 'ice', ice_empire: 'ice', crystal_kingdom: 'ice', cosmic: 'cosmic', cosmic_legend: 'cosmic', storm: 'energy', storm_god: 'energy', ember: 'energy', emerald: 'emerald', scholar: 'scholar' };
function storeFxKind(st) { return STORE_FX_KIND[st] || 'metal'; }

function storeStyleOf(obj) {
  const raw = [obj && obj.visual_key, obj && obj.name, obj && obj.category].filter(Boolean).join(' ').toLowerCase();
  if (raw) {
    /* 1) Tam stil kimligi (or. frame_imperium, crown_golden_age, anim_effect_frost) */
    for (let i = 0; i < STORE_STYLE_ORDER.length; i++) { if (raw.indexOf(STORE_STYLE_ORDER[i]) >= 0) return STORE_STYLE_ORDER[i]; }
    /* 2) Yeni koleksiyonlara ozgu ifadeler */
    for (let i = 0; i < STORE_NEW_STYLES.length; i++) {
      const st = STORE_NEW_STYLES[i], list = STORE_STYLE_UNIQUE[st] || [];
      for (let j = 0; j < list.length; j++) { if (raw.indexOf(list[j]) >= 0) return st; }
    }
    /* 3) Klasik 10 stilin anahtar kelimeleri (mevcut urunler ayni kalir) */
    for (let i = 0; i < STORE_OLD_STYLES.length; i++) {
      const st = STORE_OLD_STYLES[i], list = STORE_STYLE_KEYS[st] || [];
      for (let j = 0; j < list.length; j++) { if (raw.indexOf(list[j]) >= 0) return st; }
    }
    /* 4) Yeni stillerin genel anahtar kelimeleri */
    for (let i = 0; i < STORE_NEW_STYLES.length; i++) {
      const st = STORE_NEW_STYLES[i], list = STORE_STYLE_KEYS[st] || [];
      for (let j = 0; j < list.length; j++) { if (raw.indexOf(list[j]) >= 0) return st; }
    }
  }
  return STORE_RAR_STYLE[(obj && obj.rarity) || 'normal'] || 'minimal';
}
''')

# 3) set uyumu: yeni yuvalar dahil
cut("/* Bir koleksiyonun en az 2 parçası", "function storeStyleCounts(eq) {", r'''/* Bir koleksiyonun en az 2 parcası birlikte kusanildiysa uyum (set) vurgusu etkinlesir. */
const STORE_SET_SLOTS = ['frame', 'crown', 'theme', 'badge', 'name_effect', 'ornament'];
function storeSetOf(eq) {
  try {
    const r = storeResolveEquipped(eq);
    const cnt = {}; let best = '', n = 0;
    STORE_SET_SLOTS.forEach(function (slot) {
      const o = r[slot]; if (!o) return;
      const st = storeStyleOf(o);
      cnt[st] = (cnt[st] || 0) + 1;
      if (cnt[st] > n) { n = cnt[st]; best = st; }
    });
    return n >= 2 ? best : '';
  } catch (_) { return ''; }
}
''')

# 4) Gorsel URL esleme (v4)
cut("/* Urundan gorsel URL'si:", "function storeImgTag(it, extra) {", r'''/* Urundan gorsel URL'si: image_url -> ozel anahtar -> v4 stil gorseli -> kategori_nadirlik SVG. */
const STORE_SPECIAL_IMG = {
  frame_solar_laurel: 'frame_solar_laurel.svg',
  theme_imperial_eclipse: 'theme_imperial_eclipse.svg',
  badge_sovereign_star: 'badge_sovereign_star.svg',
  name_solar_gold: 'name_effect_solar_gold.svg',
  name_effect_solar_gold: 'name_effect_solar_gold.svg',
  anim_aurora_wave: 'anim_effect_aurora_wave.svg',
  anim_effect_aurora_wave: 'anim_effect_aurora_wave.svg'
};
function storeImgFallback(it) {
  const cat = STORE_CAT_LBL[it && it.category] ? it.category : 'collectible';
  const rar = STORE_RAR_LBL[it && it.rarity] ? it.rarity : 'normal';
  if (cat === 'crown') return 'assets/store/crown_' + rar + '.svg';
  if (cat === 'anim_effect') return 'assets/store/anim/anim_effect_' + rar + '.svg';
  return 'assets/store/' + cat + '_' + rar + '.svg';
}
function storeItemImg(it) {
  const u = storeSafeUrl(it && it.image_url);
  if (u) return u;
  const keys = [it && it.visual_key, it && it.name];
  for (let i = 0; i < keys.length; i++) {
    const k = String(keys[i] || '').trim().toLowerCase();
    if (k && STORE_SPECIAL_IMG[k]) return 'assets/store/' + STORE_SPECIAL_IMG[k];
  }
  const cat = STORE_CAT_LBL[it && it.category] ? it.category : 'collectible';
  const st = storeStyleOf(it);
  if (cat === 'anim_effect') return 'assets/store/anim/anim_effect_' + st + '.svg';
  return 'assets/store/' + cat + '_' + st + '.svg';
}
/* Animasyonlu arka plan (SMIL SVG) yalnizca theme kategorisinde. */
function storeBgAnimSrc(it) {
  if (!it || (STORE_CAT_LBL[it.category] ? it.category : 'collectible') !== 'theme') return '';
  return 'assets/store/bg/bg_' + storeStyleOf(it) + '.svg';
}
/* Detay medyasi: anim_effect -> animasyonlu urun gorseli; theme -> hareketli arka plan. */
function storeAnimSrc(it) {
  const cat = it && STORE_CAT_LBL[it.category] ? it.category : '';
  if (cat === 'theme') return storeBgAnimSrc(it);
  if (cat !== 'anim_effect') return '';
  const vk = String((it.visual_key || '') + ' ' + (it.name || '') + ' ' + (it.id || '')).toLowerCase();
  if (vk.indexOf('aurora') >= 0) return 'assets/store/anim/anim_effect_aurora_wave.svg';
  return 'assets/store/anim/anim_effect_' + storeStyleOf(it) + '.svg';
}
''')

# 5) Hata metinleri
rep("  if (/invalid_category|invalid_rarity/.test(code)) return 'Geçersiz kategori veya nadirlik.';",
    "  if (/invalid_rarity/.test(code)) return 'Geçersiz nadirlik.';\n  if (/invalid_category/.test(code)) return 'Bu kozmetik yuvası sunucuda henüz etkin değil (yeni taç/süsleme yuvaları için sunucu güncellemesi gerekli).';")

# 6) Rozet + avatar/isim efektleri + katman yardimcilari
cut("function storeBadgeHtml(eq) {", "function storeDmBadgeHtml(m, mine, peer) {", r'''function storeBadgeHtml(eq) {
  try {
    const r = storeResolveEquipped(eq);
    const b = r.badge;
    if (!b) return '';
    const st = storeStyleOf(b);
    const src = 'assets/store/badge_' + st + '.svg';
    const fb = 'assets/store/badge_' + b.rarity + '.svg';
    return '<span class="st-badge st-rar-' + esc(b.rarity) + ' st-vk-' + st + '" title="' + esc((b.name || 'Rozet') + ' · ' + storeStyleLabel(st)) + '">'
      + '<img class="st-badge-ic" src="' + esc(src) + '" alt="" loading="lazy" decoding="async" onerror="this.onerror=null;this.src=\'' + esc(fb) + '\'">'
      + (b.name ? ' ' + esc(b.name) : ' Rozet') + '</span>';
  } catch (_) { return ''; }
}
''')

cut("function storeFrameClass(eq) {", "function storeSyncSelfCosmetics(eq) {", r'''function storeFrameClass(eq) {
  try {
    const r = storeResolveEquipped(eq);
    if (!r.frame) return '';
    let c = 'st-frame st-rar-' + r.frame.rarity + ' st-vk-' + storeStyleOf(r.frame);
    if (r.anim_effect) c += ' st-anim st-anim-vk-' + storeStyleOf(r.anim_effect);
    return c;
  } catch (_) { return ''; }
}
function storeThemeClass(eq) {
  try {
    const r = storeResolveEquipped(eq);
    if (!r.theme) return '';
    let c = ' st-theme st-rar-' + r.theme.rarity + ' st-vk-' + storeStyleOf(r.theme);
    const set = storeSetOf(eq);
    if (set) c += ' st-set st-set-' + set;
    return c;
  } catch (_) { return ''; }
}
/* Avatar uzerinde magaza kozmetigi var mi? (varsayilan .avatar-crown gizlenir) */
function storeAvatarFxCls(eq) {
  try { const r = storeResolveEquipped(eq); return (r.frame || r.crown || r.anim_effect) ? ' st-has-avatar-fx' : ''; } catch (_) { return ''; }
}
/* Profil basligi icin katman siniflari: arka plan, tac bosluğu, susleme, set uyumu. */
function storeHeaderCls(eq) {
  try {
    const r = storeResolveEquipped(eq); let c = '';
    if (r.theme) c += ' st-has-bg';
    if (r.crown) c += ' st-has-crown';
    if (r.ornament) c += ' st-has-orn';
    const set = storeSetOf(eq); if (set) c += ' st-set st-set-' + set;
    return c;
  } catch (_) { return ''; }
}
function storeNameFxHtml(name, eq) {
  try {
    const r = storeResolveEquipped(eq);
    if (r.name_effect) {
      const st = storeStyleOf(r.name_effect);
      return '<span class="st-namefx st-rar-' + esc(r.name_effect.rarity) + ' st-vk-' + st + ' st-fx-' + storeFxKind(st) + '">' + esc(name) + '</span>';
    }
    return esc(name);
  } catch (_) { return esc(name); }
}
function storeCollectibleHtml(eq) {
  try {
    const r = storeResolveEquipped(eq);
    const c = r.collectible;
    if (!c) return '';
    return '<div class="st-collect-line"><span class="st-badge st-rar-' + esc(c.rarity) + ' st-vk-' + storeStyleOf(c) + '">' + storeIcon('collectible', 11) + ' ' + (c.name ? esc(c.name) : 'Koleksiyon') + ' · ' + esc(storeStyleLabel(storeStyleOf(c))) + '</span></div>';
  } catch (_) { return ''; }
}

/* ---------- v4 bagimsiz katman HTML'leri ---------- */
/* Avatar ust katmanlari: cerceve (3) < tac (4) < animasyon halkasi (5). */
function storeAvatarLayersHtml(eq) {
  try {
    const r = storeResolveEquipped(eq);
    let h = '';
    if (r.frame) {
      const st = storeStyleOf(r.frame), fb = 'assets/store/ov/frame_' + r.frame.rarity + '.svg';
      h += '<img class="st-frame-ov" src="assets/store/ov/frame_' + st + '.svg" alt="" aria-hidden="true" decoding="async" onerror="this.onerror=null;this.src=\'' + esc(fb) + '\'">';
    }
    if (r.crown) {
      const st = storeStyleOf(r.crown), fb = 'assets/store/crown_' + r.crown.rarity + '.svg';
      h += '<img class="st-crown-ov" src="assets/store/crown_' + st + '.svg" alt="" aria-hidden="true" decoding="async" onerror="this.onerror=null;this.src=\'' + esc(fb) + '\'">';
    }
    if (r.anim_effect) {
      const st = storeStyleOf(r.anim_effect), fb = 'assets/store/ov/anim_' + r.anim_effect.rarity + '.svg';
      h += '<img class="st-anim-ov" src="assets/store/ov/anim_' + st + '.svg" alt="" aria-hidden="true" decoding="async" onerror="this.onerror=null;this.src=\'' + esc(fb) + '\'">';
    }
    return h;
  } catch (_) { return ''; }
}
/* Arka plan katmani: poster her zaman; anim true ve hareket izni varsa SMIL SVG ustte. */
function storeBgLayerHtml(eq, opts) {
  try {
    const r = storeResolveEquipped(eq);
    if (!r.theme) return '';
    const st = storeStyleOf(r.theme), rar = r.theme.rarity;
    const poster = 'assets/store/theme_' + st + '.svg', pfb = 'assets/store/theme_' + rar + '.svg';
    const animOn = !!(opts && opts.anim) && storeMotionOK();
    let h = '<div class="st-bg-layer" aria-hidden="true"><img class="st-bg-poster" src="' + esc(poster) + '" alt="" loading="lazy" decoding="async" onerror="this.onerror=null;this.src=\'' + esc(pfb) + '\'">';
    if (animOn) h += '<img class="st-bg-anim" src="assets/store/bg/bg_' + st + '.svg" alt="" loading="lazy" decoding="async" onerror="this.onerror=null;this.remove()">';
    return h + '</div>';
  } catch (_) { return ''; }
}
function storeOrnamentHtml(eq) {
  try {
    const r = storeResolveEquipped(eq);
    if (!r.ornament) return '';
    const st = storeStyleOf(r.ornament), fb = 'assets/store/ornament_' + r.ornament.rarity + '.svg';
    return '<div class="st-orn-layer" aria-hidden="true"><img src="assets/store/ornament_' + st + '.svg" alt="" loading="lazy" decoding="async" onerror="this.onerror=null;this.src=\'' + esc(fb) + '\'"></div>';
  } catch (_) { return ''; }
}
function storeHasAvatarCosmetic(eq) {
  try { const r = storeResolveEquipped(eq); return !!(r.frame || r.crown || r.anim_effect); } catch (_) { return false; }
}

''')

# 7) Canli onizleme karti (katmanli)
cut("/* Canlı profil kartı maketi:", "function storePriceFootHtml(it, compact) {", r'''/* Onizleme modunda arka plan animasyonu: theme detayinda Animasyonu Oynat/Durdur durumuna baglidir. */
function storePvBgAnimAllowed(mode, it) {
  if (!storeMotionOK()) return false;
  if (mode === 'item' && it && storeCatOf(it) === 'theme') return !!storeDetailAnimOn;
  return true;
}
/* Canli profil kartı maketi: arka plan, cerceve, tac, animasyon halkasi, isim efekti, rozet, susleme ve koleksiyon ayni katmanlarla gosterilir. */
function storePvHtml(it, mode) {
  const active = mode === 'active';
  const studio = mode === 'studio';
  const eqObj = storePvEquipped(it, mode);
  const r = storeResolveEquipped(eqObj);
  const cat = (!active && !studio && it) ? storeCatOf(it) : '';
  const setStyle = storeSetOf(eqObj);
  let rootCls = 'stpv';
  if (r.theme) rootCls += ' st-has-bg st-theme st-rar-' + esc(r.theme.rarity) + ' st-vk-' + storeStyleOf(r.theme);
  else rootCls += ' st-vk-minimal';
  if (setStyle) rootCls += ' st-set st-set-' + setStyle;
  if (r.crown) rootCls += ' st-has-crown';
  if (r.ornament) rootCls += ' st-has-orn';
  const frameCls = r.frame ? storeFrameClass(eqObj) : '';
  let avWrapCls = 'st-avwrap' + ((r.frame || r.crown || r.anim_effect) ? ' st-has-avatar-fx' : '') + (r.crown ? ' st-has-crown' : '') + (frameCls ? ' ' + frameCls : '');
  const badge = storeBadgeHtml(eqObj);
  const collect = r.collectible ? storeCollectibleHtml(eqObj) : '';
  const trying = !active && storeTryOnCount() > 0;
  let prof = {};
  try { prof = (typeof currentProfile !== 'undefined' && currentProfile) || {}; } catch (_) {}
  const disp = String(prof.display_name || prof.username || 'Sen').trim() || 'Sen';
  const uname = prof.username ? ('@' + prof.username) : 'profilin';
  const avUrl = storeSafeUrl(prof.avatar_url);
  const lvl = (prof.level != null && prof.level !== '') ? prof.level : '—';
  const xpNum = Number(prof.xp || 0);
  const xpTxt = xpNum > 0 ? xpNum.toLocaleString('tr-TR') : '0';
  let streakTxt = '—';
  try { if (typeof calcStreak === 'function') { const sn = Number(calcStreak()) || 0; streakTxt = sn + ' gün'; } } catch (_) {}
  let hint = active ? 'Profilinde, sohbetlerde ve sosyal alanda böyle görünürsün.'
    : (studio ? (trying ? 'Deneme modu: bu görünüm kaydedilmedi; satın alma veya kalıcı kuşanma yapılmadı.' : 'Kuşandığın parçalar bir arada böyle görünür. Bir parçaya dokunarak deneyebilirsin.')
      : 'Kuşandığında profilinde, sohbetlerde ve sosyal alanda böyle görünür.');
  if (!active && !studio) {
    if (cat === 'anim_effect') hint = 'Animasyon halkası, avatarının çevresinde çerçeve ve tacın üstünde döner.';
    else if (cat === 'collectible') hint = 'Koleksiyon parçan profil kartının altında sergilenir.';
    else if (cat === 'badge') hint = 'Rozetin, isminin yanında metalik ikonuyla görünür.';
    else if (cat === 'theme') hint = 'Profil arka planını boyar; hareketli sürümü profilde ve burada canlı oynar.';
    else if (cat === 'name_effect') hint = 'İsim efektin, isminin dokusunu ve ışıltısını değiştirir; okunabilirlik korunur.';
    else if (cat === 'frame') hint = 'Çerçeve, avatarının çevresinde ayrı bir katman olarak durur; tacı etkilemez.';
    else if (cat === 'crown') hint = 'Taç, avatarının üstünde bağımsız durur; çerçeve ve animasyonla birlikte kullanılabilir.';
    else if (cat === 'ornament') hint = 'Süsleme, profil kartının köşesinde ayrı bir katmanda sergilenir.';
  }
  const setCnt = setStyle ? STORE_SET_SLOTS.filter(function (x) { return r[x] && storeStyleOf(r[x]) === setStyle; }).length : 0;
  const banner = [];
  if (trying) banner.push('<span class="stpv-try">DENEME</span>');
  if (active) banner.push('<span class="stpv-look">CANLI GÖRÜNÜM</span>');
  else if (studio && !trying) banner.push('<span class="stpv-look">KUŞANILAN</span>');
  const avInner = avUrl
    ? '<img src="' + esc(avUrl) + '" alt="" loading="lazy" decoding="async" onerror="this.style.display=\'none\'">'
    : esc(disp.charAt(0).toUpperCase());
  return '<div class="' + rootCls + '">'
    + storeBgLayerHtml(eqObj, { anim: storePvBgAnimAllowed(mode, it) })
    + '<div class="stpv-cover"></div>'
    + storeOrnamentHtml(eqObj)
    + (banner.length ? '<div class="stpv-banner">' + banner.join('') + '</div>' : '')
    + '<div class="stpv-body">'
    + '<div class="stpv-top">'
    + '<span class="' + avWrapCls + '"><span class="stpv-av">' + avInner + '</span>' + storeAvatarLayersHtml(eqObj) + '</span>'
    + '<div class="stpv-info">'
    + '<div class="stpv-name">' + storeNameFxHtml(disp, eqObj) + (badge || '') + '</div>'
    + '<div class="stpv-user">' + esc(uname) + ' · ' + (active ? 'senin görünümün' : (studio ? 'stüdyo önizlemesi' : 'önizleme')) + '</div>'
    + '</div></div>'
    + '<div class="stpv-stats"><div class="stpv-stat"><b>' + esc(String(lvl)) + '</b>Seviye</div><div class="stpv-stat"><b>' + esc(xpTxt) + '</b>XP</div><div class="stpv-stat"><b>' + esc(streakTxt) + '</b>Seri</div></div>'
    + collect
    + (setStyle ? '<div><span class="stpv-set">' + storeIcon('crown', 11) + ' ' + esc(storeStyleLabel(setStyle)) + ' uyumu · ' + setCnt + ' parça</span></div>' : '')
    + '<div class="stpv-hint">' + storeIcon('eye', 12) + esc(hint) + '</div>'
    + '</div></div>';
}

''')

# 8) Koleksiyon vitrini + katalog
rep("function storeRenderCatalogHtml() {", r'''function storeCollectionShowcaseHtml(style, items) {
  try {
    const slots = ['frame', 'crown', 'theme', 'badge', 'name_effect', 'ornament'];
    const list = (items || []).filter(function (x) { return storeStyleOf(x) === style; });
    const bySlot = {};
    list.forEach(function (x) { const c = storeCatOf(x); if (!bySlot[c]) bySlot[c] = x; });
    const present = slots.filter(function (s) { return !!bySlot[s]; });
    if (!present.length) return '';
    const ownedN = present.filter(function (s) { return storeIsOwned(bySlot[s]); }).length;
    const complete = ownedN === present.length && present.length >= 3;
    const tiles = present.map(function (s) {
      const it = bySlot[s]; const sid = String(it.id || '').replace(/[^a-zA-Z0-9-]/g, '');
      const own = storeIsOwned(it), eq = storeIsEquipped(it);
      return '<button type="button" class="st-set-tile' + (own ? ' owned' : '') + (eq ? ' eq' : '') + '" onclick="storeOpenDetail(\'' + sid + '\')">'
        + '<span class="st-set-tile-media">' + storeImgTag(it) + '</span>'
        + '<small>' + storeCatIcon(s, 11) + ' ' + esc(STORE_STUDIO_SLOT_LBL[s] || STORE_CAT_LBL[s] || s) + '</small>'
        + '<span>' + (eq ? storeIcon('check', 10) + ' Kuşanıldı' : (own ? storeIcon('check', 10) + ' Sende' : storeIcon('bag', 10) + ' ' + esc(it.name || 'Parça'))) + '</span></button>';
    }).join('');
    return '<div class="st-set-case' + (complete ? ' complete' : '') + '">'
      + '<div class="st-set-case-h">' + storeIcon(complete ? 'crown' : 'collectible', 14) + ' <b>' + esc(storeStyleLabel(style)) + ' Vitrini</b>'
      + '<span class="st-set-case-count">' + ownedN + ' / ' + present.length + ' parça sende</span>'
      + (complete ? '<span class="st-set-banner">' + storeIcon('spark', 11) + ' Tam set tamamlandı</span>' : '<span class="st-set-case-need">' + (present.length - ownedN) + ' parça daha tamamla</span>')
      + '</div><div class="st-set-tiles">' + tiles + '</div></div>';
  } catch (_) { return ''; }
}

function storeRenderCatalogHtml() {''', 1)
rep("      + '</div></div>';\n  }\n  const cats = ['all'].concat(STORE_SLOTS);",
    "      + '</div></div>';\n    out += storeCollectionShowcaseHtml(storeStyleFilter, inStyle);\n  }\n  const cats = ['all'].concat(STORE_SLOTS);")

# 9) Detay: theme animasyonu
rep("const animOn = !!(animSrc && storeDetailAnimOn);", "const animOn = !!(animSrc && storeDetailAnimOn);\n  const mediaCls = (cat === 'theme' && animSrc) ? ' class=\"std-bg-media\"' : '';")
rep("'<img id=\"std-media-img\" src=\"' + esc(mediaSrc) + '\" alt=\"' + esc(it.name || 'Ürün görseli') + '\"",
    "'<img id=\"std-media-img\"' + mediaCls + ' src=\"' + esc(mediaSrc) + '\" alt=\"' + esc(it.name || 'Ürün görseli') + '\"")
rep("  if (storeDetailId !== nid) storeDetailAnimOn = false;",
    "  if (storeDetailId !== nid) storeDetailAnimOn = (storeCatOf(it) === 'theme' && storeMotionOK());")
rep("""  if (btn) {
    btn.classList.toggle('on', storeDetailAnimOn);
    btn.setAttribute('aria-pressed', storeDetailAnimOn ? 'true' : 'false');
    btn.innerHTML = storeIcon(storeDetailAnimOn ? 'pause' : 'play', 13) + ' <span>' + (storeDetailAnimOn ? 'Animasyonu Durdur' : 'Animasyonu Oynat') + '</span>';
  }
}""",
"""  if (btn) {
    btn.classList.toggle('on', storeDetailAnimOn);
    btn.setAttribute('aria-pressed', storeDetailAnimOn ? 'true' : 'false');
    btn.innerHTML = storeIcon(storeDetailAnimOn ? 'pause' : 'play', 13) + ' <span>' + (storeDetailAnimOn ? 'Animasyonu Durdur' : 'Animasyonu Oynat') + '</span>';
  }
  if (storeCatOf(it) === 'theme') storeSyncDetailModal();
}""")

# 10) Studyo v4
cut("/* ---------- Kozmetik Stüdyosu ve deneme modu (v3) ---------- */", "/* ---------- Sayfa ---------- */", r'''/* ---------- Kozmetik Stüdyosu ve deneme modu (v4) ---------- */
const STORE_STUDIO_SLOT_LBL = { frame: 'Çerçeve', crown: 'Taç', theme: 'Arka Plan', badge: 'Rozet', name_effect: 'İsim Efekti', anim_effect: 'Animasyon', ornament: 'Süsleme', collectible: 'Koleksiyon' };
const STORE_LOOKS_KEY = 'yks_store_looks_v1';
let storeLooks = null;

/* Gecici kombinasyon kaydi: yalnizca bu cihazin localStorage'inda; sunucuya/hesaba yazilmaz. */
function storeLooksLoad() {
  if (storeLooks !== null) return storeLooks;
  let arr = [];
  try {
    const raw = window.localStorage.getItem(STORE_LOOKS_KEY);
    const p = raw ? JSON.parse(raw) : [];
    if (Array.isArray(p)) arr = p.filter(function (x) { return x && typeof x === 'object' && x.id && x.items && typeof x.items === 'object'; }).slice(0, 12);
  } catch (_) { arr = []; }
  storeLooks = arr; return storeLooks;
}
function storeLooksPersist() { try { window.localStorage.setItem(STORE_LOOKS_KEY, JSON.stringify((storeLooks || []).slice(0, 12))); } catch (_) {} }
function storeLookItemsValid(items) {
  const out = {};
  STORE_SLOTS.forEach(function (s) {
    const id = items && items[s] ? String(items[s]) : '';
    if (!id) return;
    const it = storeDetailItem(id) || (storeInvItems || []).find(function (x) { return x && String(x.id) === id; });
    if (it && storeCatOf(it) === s) out[s] = id;
  });
  return out;
}
function storeSaveLookFromInput() {
  const inp = $('studio-look-name');
  const items = storeLookItemsValid(storeTryOn);
  const n = Object.keys(items).length;
  if (!n) return toast('Kaydetmek için en az bir parça denemelisin.', 'err');
  storeLooksLoad();
  const name = String((inp && inp.value) || '').trim().slice(0, 32) || ('Kombinasyon ' + ((storeLooks || []).length + 1));
  const rec = { id: 'lk-' + Date.now().toString(36) + '-' + Math.random().toString(36).slice(2, 6), name: name, at: Date.now(), items: items };
  storeLooks.unshift(rec); storeLooks = (storeLooks || []).slice(0, 12); storeLooksPersist();
  toast('Kombinasyon geçici olarak kaydedildi (bu cihazda).', 'ok');
  renderApp();
}
function storeOpenLook(id) {
  const looks = storeLooksLoad();
  const rec = (looks || []).find(function (x) { return String(x.id) === String(id); });
  if (!rec) return toast('Kombinasyon bulunamadı.', 'err');
  const valid = storeLookItemsValid(rec.items);
  const keys = Object.keys(valid);
  if (!keys.length) return toast('Bu kombinasyondaki parçalar artık katalogda yok.', 'err');
  storeTryOn = valid;
  if (STORE_SLOTS.indexOf(keys[0]) >= 0) storeStudioSlot = keys[0];
  toast('Kombinasyon denemeye açıldı (geçici; kaydedilmedi, coin harcanmadı).', 'ok');
  renderApp();
}
function storeDeleteLook(id) {
  storeLooksLoad();
  storeLooks = (storeLooks || []).filter(function (x) { return String(x.id) !== String(id); });
  storeLooksPersist(); renderApp();
}
function storeLooksHtml() {
  storeLooksLoad();
  const looks = storeLooks || [];
  const rows = looks.length ? looks.map(function (lk) {
    const valid = storeLookItemsValid(lk.items);
    const keys = Object.keys(valid);
    const thumbs = keys.slice(0, 6).map(function (s) { const it = storeDetailItem(valid[s]); return it ? '<img src="' + esc(storeItemImg(it)) + '" alt="" loading="lazy" decoding="async">' : ''; }).join('');
    const nm = keys.map(function (s) { const it = storeDetailItem(valid[s]); return (STORE_STUDIO_SLOT_LBL[s] || s) + ': ' + ((it && it.name) || s); }).join(' · ');
    const lid = String(lk.id || '').replace(/[^a-zA-Z0-9-]/g, '');
    const dt = storeFmtDate(lk.at);
    return '<div class="studio-look-row"><div><b>' + esc(lk.name || 'Kombinasyon') + '</b>'
      + '<small>' + keys.length + ' parça' + (dt ? ' · ' + esc(dt) : '') + '</small>'
      + (nm ? '<small>' + esc(nm) + '</small>' : '')
      + '<div class="studio-look-thumbs">' + thumbs + '</div></div>'
      + '<div class="studio-look-acts"><button type="button" class="studio-btn fill" onclick="storeOpenLook(\'' + lid + '\')">' + storeIcon('eye', 12) + ' Denemeye Aç</button>'
      + '<button type="button" class="studio-btn ghost" onclick="storeDeleteLook(\'' + lid + '\')">Sil</button></div></div>';
  }).join('') : '<div class="studio-empty">Henüz kayıtlı kombinasyon yok. Beğendiğin deneme kombinasyonunu adlandırıp geçici olarak kaydedebilirsin.</div>';
  return '<div class="st-sec" style="margin-top:16px"><h2>' + storeIcon('spark', 15) + ' Kombinasyonlarım</h2><small>geçici · bu cihazda</small></div>'
    + '<div class="studio-panel"><div class="studio-looks">'
    + '<div class="studio-look-form"><input id="studio-look-name" maxlength="32" placeholder="Kombinasyon adı (isteğe bağlı)" aria-label="Kombinasyon adı">'
    + '<button type="button" class="studio-btn gold" onclick="storeSaveLookFromInput()">' + storeIcon('check', 13) + ' Kombinasyonu Kaydet</button>'
    + (storeTryOnCount() ? '<button type="button" class="studio-btn ghost" onclick="storeTryOnReset()">Denemeleri Temizle</button>' : '')
    + '</div><div class="studio-note">' + storeIcon('info', 12) + ' <b>Geçici kayıt:</b> Kombinasyonlar yalnızca bu cihazın tarayıcısında saklanır; hesabına veya sunucuya yazılmaz, coin harcanmaz. "Denemeye Aç" yalnızca önizlemeyi değiştirir.</div>'
    + rows + '</div></div>';
}
function storeStudioTryChipsHtml() {
  const chips = STORE_SLOTS.filter(function (s) { return !!storeTryOn[s]; }).map(function (s) {
    const it = storeDetailItem(storeTryOn[s]); if (!it) return '';
    return '<button type="button" class="studio-try-chip st-vk-' + storeStyleOf(it) + '" onclick="storeTryOnClearSlot(\'' + s + '\')" title="Denemeyi bırak">'
      + storeCatIcon(s, 11) + ' <small>' + esc(STORE_STUDIO_SLOT_LBL[s] || s) + ':</small> <b>' + esc(it.name || 'Parça') + '</b> ×</button>';
  }).join('');
  return chips ? '<div class="studio-trybar" aria-label="Denenen kombinasyon">' + chips + '</div>' : '';
}

function storeTryOnCount() {
  let n = 0;
  STORE_SLOTS.forEach(function (s) { if (storeTryOn[s]) n++; });
  return n;
}
/* Deneme modu: kusanilanlara yalnizca onizleme icin storeTryOn uzerindekileri ekler. RPC cagirmaz, kaydetmez. */
function storeEqWithTryOn() {
  const r = storeResolveEquipped(storeEquipped);
  const base = {};
  STORE_SLOTS.forEach(function (s) {
    if (r[s]) base[s] = { slot: s, id: r[s].id, visual_key: r[s].visual_key, name: r[s].name, rarity: r[s].rarity, icon: r[s].icon };
  });
  STORE_SLOTS.forEach(function (s) {
    const id = storeTryOn[s];
    if (!id) return;
    const it = storeDetailItem(id) || (storeInvItems || []).find(function (x) { return x && String(x.id) === String(id); });
    if (!it) { delete storeTryOn[s]; return; }
    const c = storeCatOf(it);
    base[c] = { slot: c, id: String(it.id), visual_key: String(it.visual_key || it.name || ''), name: String(it.name || ''), rarity: storeRarOf(it) };
  });
  return base;
}
function storeTryOnClearSlot(slot) {
  delete storeTryOn[slot];
  if (activeTab === 'store') renderApp();
  storeSyncDetailModal();
}
function storeTryOnReset() {
  storeTryOn = {};
  if (activeTab === 'store') renderApp();
  storeSyncDetailModal();
}
function storeDetailTryToggle(id) {
  const it = storeDetailItem(id);
  if (!it) return;
  const slot = storeCatOf(it), k = String(it.id);
  if (String(storeTryOn[slot] || '') === k) delete storeTryOn[slot];
  else storeTryOn[slot] = k;
  if (storeDetailId) storeSyncDetailModal();
  if (activeTab === 'store') renderApp();
}
function storeStudioPick(id) {
  const it = storeDetailItem(id);
  if (!it) return;
  const slot = storeCatOf(it);
  if (String(storeTryOn[slot] || '') === String(it.id)) delete storeTryOn[slot];
  else { storeTryOn[slot] = String(it.id); if (STORE_SLOTS.indexOf(slot) >= 0) storeStudioSlot = slot; }
  renderApp();
}
function storeStudioSlotSet(slot) {
  if (STORE_SLOTS.indexOf(slot) < 0) return;
  storeStudioSlot = slot;
  renderApp();
}
async function storeStudioEquip(id) {
  const it = storeDetailItem(id);
  if (!it || !storeIsOwned(it)) return toast('Bu ürün envanterinde yok.', 'err');
  delete storeTryOn[storeCatOf(it)];
  await storeEquip(it.id);
  if (activeTab === 'store') renderApp();
}
async function storeStudioUnequip(slot) {
  delete storeTryOn[slot];
  await storeUnequip(slot);
  if (activeTab === 'store') renderApp();
}
function storeOpenInStudio(cat, id) {
  const it = id ? storeDetailItem(id) : null;
  const slot = (STORE_SLOTS.indexOf(cat) >= 0) ? cat : (it ? storeCatOf(it) : 'frame');
  storeStudioSlot = slot;
  if (id && it) storeTryOn[slot] = String(id);
  try { closeModal(); } catch (_) {}
  storeSetTab('studio');
}
function storeIsNewItem(it) {
  const t = Date.parse((it && (it.created_at || it.createdAt)) || '');
  return t > 0 && (Date.now() - t) < 21 * 864e5;
}
function storeNewestList(all) {
  const arr = (all || []).filter(Boolean).slice();
  const ts = function (x) { return Date.parse((x && (x.created_at || x.createdAt)) || '') || 0; };
  const anyDate = arr.some(function (x) { return ts(x) > 0; });
  arr.sort(function (a, b) {
    const d = anyDate ? (ts(b) - ts(a)) : 0;
    return d || ((Number(b.sort_order) || 0) - (Number(a.sort_order) || 0)) || String(a.name || '').localeCompare(String(b.name || ''), 'tr');
  });
  return arr.slice(0, 6);
}
function storeToggleDetailAnim() {
  const it = storeDetailItem(storeDetailId);
  if (!it) return;
  const asrc = storeAnimSrc(it);
  if (!asrc) return;
  storeDetailAnimOn = !storeDetailAnimOn;
  const img = $('std-media-img'), btn = $('std-anim-btn');
  if (img) {
    img.onerror = function () { this.onerror = null; this.src = storeItemImg(it); };
    img.src = storeDetailAnimOn ? asrc : storeItemImg(it);
  }
  if (btn) {
    btn.classList.toggle('on', storeDetailAnimOn);
    btn.setAttribute('aria-pressed', storeDetailAnimOn ? 'true' : 'false');
    btn.innerHTML = storeIcon(storeDetailAnimOn ? 'pause' : 'play', 13) + ' <span>' + (storeDetailAnimOn ? 'Animasyonu Durdur' : 'Animasyonu Oynat') + '</span>';
  }
  if (storeCatOf(it) === 'theme') storeSyncDetailModal();
}
function storeStudioCatalog() {
  const map = {}; const seen = {};
  STORE_SLOTS.forEach(function (s) { map[s] = []; });
  const push = function (it) {
    if (!it || !it.id) return;
    const s = storeCatOf(it);
    const k = s + ':' + String(it.id);
    if (seen[k]) return;
    seen[k] = 1; map[s].push(it);
  };
  (storeCatalog || []).forEach(push);
  storeInvList().forEach(push);
  const rarOrder = ['legendary', 'epic', 'rare', 'normal'];
  STORE_SLOTS.forEach(function (s) {
    map[s].sort(function (a, b) {
      return (storeIsOwned(a) ? 0 : 1) - (storeIsOwned(b) ? 0 : 1)
        || rarOrder.indexOf(storeRarOf(a)) - rarOrder.indexOf(storeRarOf(b))
        || String(a.name || '').localeCompare(String(b.name || ''), 'tr');
    });
  });
  return map;
}

function storeRenderStudioHtml() {
  const eqReal = storeResolveEquipped(storeEquipped);
  const eqLook = storeResolveEquipped(storeEqWithTryOn());
  const tryCount = storeTryOnCount();
  const bySlot = storeStudioCatalog();
  const slot = STORE_SLOTS.indexOf(storeStudioSlot) >= 0 ? storeStudioSlot : 'frame';
  const tryId = String(storeTryOn[slot] || '');
  const selItem = tryId ? storeDetailItem(tryId) : (eqReal[slot] ? storeDetailItem(eqReal[slot].id) || eqReal[slot] : null);
  const selOwned = selItem ? storeIsOwned(selItem) : false;
  const selSlot = selItem ? storeCatOf(selItem) : slot;
  const selEq = selItem ? !!(eqReal[selSlot] && String(eqReal[selSlot].id) === String(selItem.id)) : false;
  const selCoinOn = selItem ? (selItem.coin_enabled === true && Number(selItem.coin_price) > 0) : false;
  const sId = selItem ? String(selItem.id).replace(/[^a-zA-Z0-9-]/g, '') : '';
  let acts = '';
  if (tryId && selItem) {
    if (selOwned) {
      acts += selEq
        ? '<button type="button" class="studio-btn ghost" onclick="storeStudioUnequip(\'' + selSlot + '\')">' + storeIcon('check', 13) + ' Çıkar</button>'
        : '<button type="button" class="studio-btn fill" onclick="storeStudioEquip(\'' + sId + '\')">' + storeIcon('check', 13) + ' Kuşan</button>';
    } else if (selCoinOn) {
      acts += '<button type="button" class="studio-btn gold" onclick="storeOpenBuyConfirm(\'' + sId + '\')">' + storeIcon('coin', 13) + ' ' + Number(selItem.coin_price) + ' Coin ile Al</button>';
    }
    acts += '<button type="button" class="studio-btn ghost" onclick="storeOpenDetail(\'' + sId + '\')">' + storeIcon('eye', 13) + ' İncele</button>';
    acts += '<button type="button" class="studio-btn ghost" onclick="storeTryOnClearSlot(\'' + selSlot + '\')">Denemeyi Bırak</button>';
  } else if (selItem && selItem.id) {
    acts += '<button type="button" class="studio-btn ghost" onclick="storeOpenDetail(\'' + sId + '\')">' + storeIcon('eye', 13) + ' İncele</button>';
    acts += '<button type="button" class="studio-btn ghost" onclick="storeStudioUnequip(\'' + selSlot + '\')">Çıkar</button>';
  }
  if (tryCount) acts += '<button type="button" class="studio-btn ghost" onclick="storeTryOnReset()">Tüm Denemeleri Sıfırla</button>';
  if (!acts) acts = '<button type="button" class="studio-btn ghost" onclick="storeSetTab(\'catalog\')">' + storeIcon('grid', 13) + ' Mağazadan Parça Seç</button>';

  const slotTabs = '<div class="studio-slots">' + STORE_SLOTS.map(function (s) {
    const items = bySlot[s] || [];
    const nOwn = items.filter(storeIsOwned).length;
    let marks = '';
    if (nOwn) marks += '<i>' + storeIcon('check', 9) + ' ' + nOwn + '</i>';
    if (storeTryOn[s]) marks += '<i class="try">deneme</i>';
    return '<button type="button" class="studio-slot' + (slot === s ? ' on' : '') + '" onclick="storeStudioSlotSet(\'' + s + '\')">'
      + storeCatIcon(s, 12) + ' ' + esc(STORE_STUDIO_SLOT_LBL[s] || STORE_CAT_LBL[s] || s) + ' ' + marks + '</button>';
  }).join('') + '</div>';

  const items = bySlot[slot] || [];
  const emptyMsg = (slot === 'crown' || slot === 'ornament')
    ? 'Bu yuva istemcide hazır. Taç ve süsleme ürünleri katalogda göründüğünde burada bağımsız olarak denenip kuşanılabilir; kalıcı kuşanma için sunucu tarafındaki yuva güncellemesi (Aşama 2) gerekir.'
    : 'Bu kategoride henüz ürün yok. Mağaza kataloğuna yeni parça eklendiğinde burada görünür.';
  const itemsHtml = !items.length
    ? '<div class="studio-empty">' + emptyMsg + '</div>'
    : '<div class="studio-items">' + items.map(function (it) {
        const sid = String(it.id || '').replace(/[^a-zA-Z0-9-]/g, '');
        const owned = storeIsOwned(it);
        const realEq = !!(eqReal[slot] && String(eqReal[slot].id) === String(it.id));
        const isTryOn = String(storeTryOn[slot] || '') === String(it.id);
        const on = isTryOn || (!String(storeTryOn[slot] || '') && realEq);
        const st = storeStyleOf(it);
        let tag;
        if (isTryOn) tag = '<span class="studio-item-tag try">Deniyorsun</span>';
        else if (realEq) tag = '<span class="studio-item-tag eq">Kuşanıldı</span>';
        else if (owned) tag = '<span class="studio-item-tag">Sahipsin</span>';
        else tag = '<span class="studio-item-tag try">Dene</span>';
        const coinOn = it.coin_enabled === true && Number(it.coin_price) > 0;
        const sub = owned ? (realEq ? 'Kuşanıldı' : 'Envanterinde') : (coinOn ? Number(it.coin_price) + ' Coin' : 'Satışta değil');
        return '<button type="button" class="studio-item st-vk-' + st + (on ? ' on' : '') + '" onclick="storeStudioPick(\'' + sid + '\')" aria-label="' + esc((it.name || 'Ürün') + (owned ? ' · seç' : ' · dene')) + '">'
          + '<span class="studio-item-media">' + storeImgTag(it) + tag + '</span>'
          + '<span class="studio-item-body"><b>' + esc(it.name || 'Ürün') + '</b><small class="' + (owned ? 'free' : '') + '">' + esc(sub) + '</small></span>'
          + '</button>';
      }).join('') + '</div>';

  let lookLbl = items.length + ' parça';
  if (eqLook[slot] && eqLook[slot].name) lookLbl += ' · ' + eqLook[slot].name;

  const awards = [
    { th: 'frame_frost', t: 'Seviye 5', d: 'Buz Kristali çerçevesi' },
    { th: 'badge_solar', t: 'Seviye 15', d: 'Altın Şafak rozeti' },
    { th: 'name_effect_royal', t: '30 günlük seri', d: 'Kraliyet isim efekti' },
    { th: 'collectible_emerald', t: '500 soru hedefi', d: 'Zümrüt koleksiyon parçası' }
  ];
  const awardsHtml = '<div class="st-sec" style="margin-top:16px"><h2>' + storeIcon('star', 15) + ' Ücretsiz Ödüller</h2><small>seviye ve başarımla</small></div>'
    + '<div class="studio-awards">' + awards.map(function (a) {
      return '<div class="studio-award"><div class="studio-award-th"><img src="assets/store/' + a.th + '.svg" alt="" loading="lazy" decoding="async"></div><div><b>' + esc(a.t) + '</b><small>' + esc(a.d) + '</small><br><span class="studio-soon">Aşama 2 (SQL) gerekli</span></div></div>';
    }).join('') + '</div>'
    + '<div class="studio-note" style="margin-top:8px"><b>Sunucu tarafı bekleniyor:</b> Seviye, çalışma serisi ve soru hedefine ulaşan oyuncuya bu kozmetikleri envantere güvenli ve tekrar etmeyecek şekilde ekleyecek ödül RPC’si henüz kurulu değil. Sahte teslim yapılmaz; Aşama 2’de SQL güncellemesiyle etkinleştirilecek.</div>';

  const uploadHtml = '<div class="studio-upload">'
    + '<div class="studio-upload-ic">' + storeIcon('upload', 20) + '</div>'
    + '<div><b>Kendi Fotoğrafınla Profil Arka Planı</b><small>Sunucu tarafı gerekiyor (Aşama 2): JPG, PNG veya WebP · en fazla 5 MB · yatay (16:9 önerilir) · yüklendiğinde varsayılan olarak gizli, yalnızca izin verdiğin kişiler görür · telif hakkı sana ait olmalı; müstehcen, şiddet içeren veya başkalarının haklarını ihlal eden fotoğraflar moderasyonla kaldırılır. Özel depolama, görünürlük ve moderasyon RPC’leri kurulmadan yükleme açılmaz.</small></div>'
    + '<button type="button" class="studio-btn ghost" disabled>Aşama 2 (SQL) gerekli</button></div>';

  return '<div class="studio-head"><div><h2>' + storeIcon('wand', 17) + ' Kozmetik Stüdyosu</h2>'
    + '<p>Çerçeve, taç, arka plan, rozet, isim efekti, animasyon ve süslemeyi bağımsız yuvalarda birleştir; henüz almadıklarını satın almadan dene. Deneme modu yalnızca önizlemedir; hiçbir satın alma veya kalıcı kuşanma yapılmaz.</p></div>'
    + '<button type="button" class="studio-btn ghost" onclick="storeSetTab(\'catalog\')">' + storeIcon('grid', 13) + ' Mağazaya Git</button></div>'
    + '<div class="studio-grid">'
    + '<div class="studio-panel">'
    + '<div class="st-sec" style="margin:0 2px 9px"><h2>' + storeIcon('eye', 15) + ' Canlı Görünüm</h2><small>' + (tryCount ? tryCount + ' deneme açık' : 'kuşandığın gibi') + '</small></div>'
    + storePvHtml(null, 'studio')
    + storeStudioTryChipsHtml()
    + '<div class="studio-actions">' + acts + '</div>'
    + '<div class="studio-note" style="margin-top:9px">' + storeIcon('info', 12) + ' <b>Çoklu deneme:</b> Farklı yuvalardan beğendiğin parçalara dokun; hepsi aynı anda canlı görünümde birleşir. Bu sırada hiçbir coin harcanmaz ve hiçbir parça hesabına kaydedilmez. Kuşanmak için önce satın almalısın.</div>'
    + '</div>'
    + '<div class="studio-panel">'
    + '<div class="st-sec" style="margin:0 2px 9px"><h2>' + storeCatIcon(slot, 15) + ' ' + esc(STORE_STUDIO_SLOT_LBL[slot] || STORE_CAT_LBL[slot] || slot) + '</h2><small>' + esc(lookLbl) + '</small></div>'
    + slotTabs + itemsHtml
    + '<div class="studio-note" style="margin-top:2px">' + storeIcon('info', 12) + ' Envanterindeki bir parçayı seçip "Kuşan" ile kalıcı hale getirebilir, "Çıkar" ile çıkarabilirsin. Deneme parçaları yalnızca bu ekranda ve detay önizlemesinde görünür.</div>'
    + '</div></div>'
    + storeLooksHtml() + awardsHtml + uploadHtml;
}

''')

# 11) Hero metni
rep("+ '<p>10 özgün koleksiyon: avatar çerçeveleri, profil arka planları, isim efektleri, rozetler, animasyonlar ve koleksiyon parçaları. Satın aldıkların anında envanterine eklenir.</p></div>'",
    "+ '<p>18 özgün koleksiyon; bağımsız katmanlar: profil çerçevesi, taç ve kafa aksesuarları, hareketli profil arka planı, rozet, isim efekti, profil animasyonu ve süsleme. Satın aldıkların anında envanterine eklenir.</p></div>'")

# 12) Profil sayfasi
rep("""  const eqFrameCls = (typeof storeFrameClass === 'function') ? storeFrameClass(eqRaw) : '';
  const eqThemeCls = (typeof storeThemeClass === 'function') ? storeThemeClass(eqRaw) : '';
  const eqBadge = (typeof storeBadgeHtml === 'function') ? storeBadgeHtml(eqRaw) : '';
  const eqCollect = (typeof storeCollectibleHtml === 'function') ? storeCollectibleHtml(eqRaw) : '';""",
"""  const eqFrameCls = (typeof storeFrameClass === 'function') ? storeFrameClass(eqRaw) : '';
  const eqThemeCls = (typeof storeThemeClass === 'function') ? storeThemeClass(eqRaw) : '';
  const eqBadge = (typeof storeBadgeHtml === 'function') ? storeBadgeHtml(eqRaw) : '';
  const eqCollect = (typeof storeCollectibleHtml === 'function') ? storeCollectibleHtml(eqRaw) : '';
  const eqBgHtml = (typeof storeBgLayerHtml === 'function') ? storeBgLayerHtml(eqRaw, { anim: true }) : '';
  const eqOrnHtml = (typeof storeOrnamentHtml === 'function') ? storeOrnamentHtml(eqRaw) : '';
  const eqAvatarLayers = (typeof storeAvatarLayersHtml === 'function') ? storeAvatarLayersHtml(eqRaw) : '';
  const eqAvatarFxCls = (typeof storeAvatarFxCls === 'function') ? storeAvatarFxCls(eqRaw) : '';
  const eqHeaderCls = (typeof storeHeaderCls === 'function') ? storeHeaderCls(eqRaw) : '';""")
rep("""    <div class="profile-header adm-theme-${esc((admMe&&admMe.profile_theme)||(currentProfile&&currentProfile.profile_theme)||'default')}${eqThemeCls}">
      <div class="avatar-container${eqFrameCls ? ' ' + eqFrameCls : ''}">
        <div class="avatar-crown">👑</div>
        ${av}
        <div class="avatar-cam" onclick="triggerAvatarUpload()">${ICO.camera}</div>
      </div>""",
"""    <div class="profile-header adm-theme-${esc((admMe&&admMe.profile_theme)||(currentProfile&&currentProfile.profile_theme)||'default')}${eqThemeCls}${eqHeaderCls}">
      ${eqBgHtml}
      ${eqOrnHtml}
      <div class="avatar-container${eqFrameCls ? ' ' + eqFrameCls : ''}${eqAvatarFxCls}">
        <div class="avatar-crown">👑</div>
        ${av}
        ${eqAvatarLayers}
        <div class="avatar-cam" onclick="triggerAvatarUpload()">${ICO.camera}</div>
      </div>""")

# 13) Sosyal profil modali: katmanlar
rep("const _stC=(typeof storeCollectibleHtml==='function')?storeCollectibleHtml(_eqc):'';openModal(`<div style=\"display:flex;gap:14px;align-items:center;margin-bottom:12px\">${_stF?`<span class=\"st-avwrap ${_stF}\">${socAvatar(p,64)}</span>`:socAvatar(p,64)}",
    "const _stC=(typeof storeCollectibleHtml==='function')?storeCollectibleHtml(_eqc):'';const _stFx=(typeof storeAvatarFxCls==='function')?storeAvatarFxCls(_eqc):'';const _stL=(typeof storeAvatarLayersHtml==='function')?storeAvatarLayersHtml(_eqc):'';const _stH=(typeof storeHeaderCls==='function')?storeHeaderCls(_eqc):'';const _stBg=(typeof storeBgLayerHtml==='function')?storeBgLayerHtml(_eqc,{anim:true}):'';openModal(`<div class=\"soc-prof-card${_stH}\">${_stBg}<div style=\"display:flex;gap:14px;align-items:center;margin-bottom:12px\">${_stF||_stFx?`<span class=\"st-avwrap ${_stF}${_stFx}\">${socAvatar(p,64)}${_stL}</span>`:`<span class=\"st-avwrap\">${socAvatar(p,64)}${_stL}</span>`}")
rep("${_stC}<div class=\"soc-prof-grid\">", "${_stC}<div class=\"soc-prof-grid\">")
rep("<button class=\"btn-primary\" style=\"background:#333;margin-top:12px\" onclick=\"closeModal()\">Kapat</button>`)}",
    "<button class=\"btn-primary\" style=\"background:#333;margin-top:12px\" onclick=\"closeModal()\">Kapat</button></div>`)}")

# 14) Sohbet avatarinda tac (mini) + mesaj rozeti zaten storeBadgeHtml kullaniyor
rep("  if (typeof storeFrameClass === 'function' && equipped) { var _sfc = storeFrameClass(equipped); if (_sfc) avWrap.className += ' ' + _sfc; }",
    "  if (typeof storeFrameClass === 'function' && equipped) { var _sfc = storeFrameClass(equipped); if (_sfc) avWrap.className += ' ' + _sfc; }\n  if (typeof storeAvatarFxCls === 'function' && equipped) { var _sfx = storeAvatarFxCls(equipped); if (_sfx) avWrap.className += _sfx; }")

out = s[:a] + m + s[b:]
open(p, 'w', encoding='utf-8').write(out)
print('YAMA OK, eski %d -> yeni %d karakter' % (orig_len, len(m)))
