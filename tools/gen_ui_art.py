#!/usr/bin/env python3
"""Losso-i Ludus arayüz çizimleri (kodla üretilir, telif sorunu yok).

Çıktılar:
  assets/ui/ico_*.png        menü ve ekran simgeleri (beyaz siluet, 128 px)
  assets/ui/laurel.png       logo için altın defne çelengi
  assets/ui/logo_helmet.png  logo miğferi (tunç + kızıl sorguç)
  assets/textures/banner_laurel.png  kızıl sancak, altın defne amblemi (arena)
  assets/ui/locked_*.png     modeli henüz olmayan sınıfların siluet portreleri

Çalıştırma: python3 tools/gen_ui_art.py
"""
import math
import os
import random

from PIL import ImageFont, Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
UI = os.path.join(ROOT, "assets", "ui")
TEX = os.path.join(ROOT, "assets", "textures")
SS = 4  # süper örnekleme


def canvas(size):
    return Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))


def save(img, path, size):
    img = img.resize((size, size), Image.LANCZOS)
    img.save(path)


def rot(pts, ang, cx, cy):
    c, s = math.cos(ang), math.sin(ang)
    return [(cx + (x - cx) * c - (y - cy) * s, cy + (x - cx) * s + (y - cy) * c) for x, y in pts]


def P(v):
    return v * SS


W = (255, 255, 255, 255)
CLEAR = (0, 0, 0, 0)

# ---------------------------------------------------------------- simgeler (128 px, 512 üzerinde çizilir)


def sword(d, cx, cy, ang, L=100, col=W):
    # dikey kılıç (uç yukarı), sonra döndürülür
    pts = {
        "blade": [(cx - 6, cy + 18), (cx - 6, cy - L + 22), (cx, cy - L + 8), (cx + 6, cy - L + 22), (cx + 6, cy + 18)],
        "guard": [(cx - 20, cy + 18), (cx + 20, cy + 18), (cx + 20, cy + 26), (cx - 20, cy + 26)],
        "grip": [(cx - 4, cy + 26), (cx + 4, cy + 26), (cx + 4, cy + 46), (cx - 4, cy + 46)],
    }
    for k in ("blade", "guard", "grip"):
        d.polygon([(P(x), P(y)) for x, y in rot(pts[k], ang, cx, cy)], fill=col)
    px, py = rot([(cx, cy + 51)], ang, cx, cy)[0]
    d.ellipse([P(px - 7), P(py - 7), P(px + 7), P(py + 7)], fill=col)


def ico_quick():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    sword(d, 64, 70, math.radians(40), 104)
    sword(d, 64, 70, math.radians(-40), 104)
    return im


def person(d, cx, cy, s, col=W):
    d.ellipse([P(cx - 13 * s), P(cy - 40 * s), P(cx + 13 * s), P(cy - 14 * s)], fill=col)
    d.pieslice([P(cx - 28 * s), P(cy - 8 * s), P(cx + 28 * s), P(cy + 46 * s)], 180, 360, fill=col)


def ico_multi():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    person(d, 42, 66, 0.9)
    person(d, 86, 66, 0.9)
    # öndeki kişi: arkadakileri kesen koyu kenar
    d2 = ImageDraw.Draw(im)
    d2.ellipse([P(64 - 17), P(56 - 46), P(64 + 17), P(56 - 12)], fill=CLEAR)
    d2.pieslice([P(64 - 36), P(56 - 6), P(64 + 36), P(56 + 64)], 180, 360, fill=CLEAR)
    person(d2, 64, 58, 1.15)
    return im


def helmet(d, cx, cy, s, col=W, crest=None, hole=CLEAR):
    # tepe kubbe + geniş kenar + yüz ızgarası + sorguç
    if crest is not None:
        for i in range(17):
            a = math.radians(200 + i * 8.5)
            r0, r1 = 26 * s, 46 * s
            x0, y0 = cx + math.cos(a) * r0, cy - 26 * s + math.sin(a) * r0
            x1, y1 = cx + math.cos(a) * r1, cy - 26 * s + math.sin(a) * r1
            d.line([(P(x0), P(y0)), (P(x1), P(y1))], fill=crest, width=int(P(5.2 * s)))
    d.ellipse([P(cx - 28 * s), P(cy - 52 * s), P(cx + 28 * s), P(cy + 4 * s)], fill=col)
    d.rectangle([P(cx - 28 * s), P(cy - 24 * s), P(cx + 28 * s), P(cy + 20 * s)], fill=col)
    d.ellipse([P(cx - 46 * s), P(cy + 8 * s), P(cx + 46 * s), P(cy + 26 * s)], fill=col)
    # yüz ızgarası (delikler)
    for r in range(3):
        for c in range(4):
            x = cx - 13 * s + c * 8.6 * s
            y = cy - 16 * s + r * 8 * s
            d.ellipse([P(x - 2.6 * s), P(y - 2.6 * s), P(x + 2.6 * s), P(y + 2.6 * s)], fill=hole)
    d.rectangle([P(cx - 1.5 * s), P(cy - 46 * s), P(cx + 1.5 * s), P(cy - 22 * s)], fill=hole)


def ico_glad():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    helmet(d, 64, 74, 1.0, W, W)
    return im


def ico_shop():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([P(20), P(56), P(108), P(106)], radius=P(6), fill=W)
    d.pieslice([P(20), P(26), P(108), P(84)], 180, 360, fill=W)
    d.rectangle([P(20), P(54), P(108), P(60)], fill=CLEAR)
    for x in (36, 88):
        d.rectangle([P(x - 4), P(30), P(x + 4), P(106)], fill=CLEAR)
        d.rectangle([P(x - 2), P(30), P(x + 2), P(106)], fill=W)
    d.rounded_rectangle([P(56), P(52), P(72), P(74)], radius=P(3), fill=CLEAR)
    d.ellipse([P(60), P(58), P(68), P(66)], fill=W)
    return im


def ico_settings():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    cx = cy = 64
    for i in range(8):
        a = i * math.pi / 4
        pts = [(-9, -50), (9, -50), (11, -30), (-11, -30)]
        pts = [(cx + x, cy + y) for x, y in pts]
        d.polygon([(P(x), P(y)) for x, y in rot(pts, a, cx, cy)], fill=W)
    d.ellipse([P(cx - 36), P(cy - 36), P(cx + 36), P(cy + 36)], fill=W)
    d.ellipse([P(cx - 15), P(cy - 15), P(cx + 15), P(cy + 15)], fill=CLEAR)
    return im


def ico_exit():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    d.rectangle([P(22), P(14), P(74), P(114)], outline=W, width=P(7))
    d.polygon([(P(22), P(14)), (P(60), P(28)), (P(60), P(118)), (P(22), P(114))], fill=W)
    d.ellipse([P(48), P(62), P(55), P(69)], fill=CLEAR)
    d.rectangle([P(70), P(58), P(98), P(70)], fill=W)
    d.polygon([(P(96), P(46)), (P(118), P(64)), (P(96), P(82))], fill=W)
    return im


def ico_power():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    d.arc([P(22), P(26), P(106), P(110)], -60, 240, fill=W, width=P(11))
    d.rounded_rectangle([P(58), P(12), P(70), P(64)], radius=P(6), fill=W)
    return im


def ico_gift():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    d.rectangle([P(22), P(54), P(106), P(110)], fill=W)
    d.rectangle([P(16), P(40), P(112), P(58)], fill=W)
    d.rectangle([P(16), P(58), P(112), P(62)], fill=CLEAR)
    d.rectangle([P(58), P(40), P(70), P(110)], fill=CLEAR)
    d.ellipse([P(34), P(16), P(64), P(42)], outline=W, width=P(7))
    d.ellipse([P(64), P(16), P(94), P(42)], outline=W, width=P(7))
    return im


def ico_equip():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    torso = [(30, 22), (50, 30), (64, 26), (78, 30), (98, 22), (110, 44), (96, 52), (94, 102), (64, 112), (34, 102), (32, 52), (18, 44)]
    d.polygon([(P(x), P(y)) for x, y in torso], fill=W)
    for seg in ([(64, 34), (64, 104)], [(42, 60), (62, 66)], [(86, 60), (66, 66)], [(44, 84), (62, 88)], [(84, 84), (66, 88)]):
        d.line([(P(x), P(y)) for x, y in seg], fill=CLEAR, width=P(4))
    return im


def ico_back():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    d.rectangle([P(40), P(56), P(108), P(72)], fill=W)
    d.polygon([(P(14), P(64)), (P(54), P(28)), (P(54), P(100))], fill=W)
    return im


def ico_next():
    im = ico_back().transpose(Image.FLIP_LEFT_RIGHT)
    return im


def ico_run():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    d.ellipse([P(70), P(10), P(90), P(30)], fill=W)
    lw = P(11)
    d.line([(P(76), P(36)), (P(62), P(70))], fill=W, width=P(15))
    d.line([(P(74), P(40)), (P(94), P(54)), (P(108), P(46))], fill=W, width=lw, joint="curve")
    d.line([(P(72), P(40)), (P(50), P(44)), (P(36), P(60))], fill=W, width=lw, joint="curve")
    d.line([(P(62), P(70)), (P(82), P(86)), (P(76), P(114))], fill=W, width=lw, joint="curve")
    d.line([(P(62), P(70)), (P(44), P(90)), (P(18), P(88))], fill=W, width=lw, joint="curve")
    return im


def ico_shield():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    pts = [(20, 22), (64, 10), (108, 22), (104, 70), (64, 118), (24, 70)]
    d.polygon([(P(x), P(y)) for x, y in pts], fill=W)
    inner = [(32, 30), (64, 21), (96, 30), (93, 68), (64, 104), (35, 68)]
    d.polygon([(P(x), P(y)) for x, y in inner], fill=CLEAR)
    d.ellipse([P(50), P(46), P(78), P(74)], fill=W)
    return im


def ico_sword():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    sword(d, 64, 72, math.radians(45), 110)
    return im


def ico_heart():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    d.ellipse([P(14), P(22), P(66), P(72)], fill=W)
    d.ellipse([P(62), P(22), P(114), P(72)], fill=W)
    d.polygon([(P(17), P(56)), (P(111), P(56)), (P(64), P(112))], fill=W)
    return im


def ico_lock():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    d.arc([P(36), P(14), P(92), P(74)], 180, 360, fill=W, width=P(10))
    d.rectangle([P(36), P(44), P(46), P(60)], fill=W)
    d.rectangle([P(82), P(44), P(92), P(60)], fill=W)
    d.rounded_rectangle([P(24), P(56), P(104), P(114)], radius=P(8), fill=W)
    d.ellipse([P(56), P(72), P(72), P(88)], fill=CLEAR)
    d.rectangle([P(61), P(84), P(67), P(100)], fill=CLEAR)
    return im


def ico_vip():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    d.polygon([(P(14), P(40)), (P(40), P(66)), (P(64), P(24)), (P(88), P(66)), (P(114), P(40)), (P(102), P(98)), (P(26), P(98))], fill=W)
    d.rectangle([P(26), P(102), P(102), P(114)], fill=W)
    for x, y in ((14, 40), (64, 24), (114, 40)):
        d.ellipse([P(x - 8), P(y - 8), P(x + 8), P(y + 8)], fill=W)
    return im


def ico_ad():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([P(12), P(24), P(116), P(104)], radius=P(12), fill=W)
    d.polygon([(P(52), P(44)), (P(88), P(64)), (P(52), P(84))], fill=CLEAR)
    return im


def ico_check():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    d.line([(P(20), P(66)), (P(52), P(98)), (P(110), P(30))], fill=W, width=P(16), joint="curve")
    return im


def ico_paint():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    d.polygon([(P(64), P(10)), (P(96), P(66)), (P(32), P(66))], fill=W)
    d.ellipse([P(30), P(42), P(98), P(112)], fill=W)
    d.ellipse([P(46), P(70), P(60), P(84)], fill=CLEAR)
    return im


def ico_arena():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    d.ellipse([P(10), P(54), P(118), P(110)], outline=W, width=P(8))
    for i in range(7):
        x = 22 + i * 14
        d.rectangle([P(x), P(30), P(x + 8), P(76)], fill=W)
        d.pieslice([P(x - 2), P(22), P(x + 10), P(38)], 180, 360, fill=W)
    d.rectangle([P(14), P(18), P(114), P(26)], fill=W)
    return im


def ico_train():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    # palus: talim direği ve tahta kılıç
    d.rounded_rectangle([P(30), P(16), P(54), P(114)], radius=P(8), fill=W)
    d.rectangle([P(18), P(106), P(66), P(116)], fill=W)
    sword(d, 86, 70, math.radians(-30), 92)
    return im


def ico_pause():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([P(30), P(22), P(54), P(106)], radius=P(5), fill=W)
    d.rounded_rectangle([P(74), P(22), P(98), P(106)], radius=P(5), fill=W)
    return im


def ico_diamond():
    im = canvas(128)
    d = ImageDraw.Draw(im)
    d.polygon([(P(64), P(10)), (P(118), P(64)), (P(64), P(118)), (P(10), P(64))], fill=W)
    d.polygon([(P(64), P(34)), (P(94), P(64)), (P(64), P(94)), (P(34), P(64))], fill=CLEAR)
    d.polygon([(P(64), P(46)), (P(82), P(64)), (P(64), P(82)), (P(46), P(64))], fill=W)
    return im


ICONS = {
    "ico_quick": ico_quick, "ico_multi": ico_multi, "ico_glad": ico_glad, "ico_shop": ico_shop,
    "ico_settings": ico_settings, "ico_exit": ico_exit, "ico_power": ico_power, "ico_gift": ico_gift,
    "ico_equip": ico_equip, "ico_back": ico_back, "ico_next": ico_next, "ico_run": ico_run,
    "ico_shield": ico_shield, "ico_sword": ico_sword, "ico_heart": ico_heart, "ico_lock": ico_lock,
    "ico_vip": ico_vip, "ico_ad": ico_ad, "ico_check": ico_check, "ico_paint": ico_paint,
    "ico_arena": ico_arena, "ico_train": ico_train, "ico_pause": ico_pause, "ico_diamond": ico_diamond,
}

# ---------------------------------------------------------------- defne çelengi


def gold(t):
    """t 0..1 -> koyu-açık altın."""
    a = (122, 82, 28)
    b = (246, 214, 128)
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)) + (255,)


def leaf(d, x, y, ang, L, Wd, light):
    pts = []
    for i in range(24):
        t = i / 23.0 * math.pi * 2
        px = math.cos(t) * L * 0.5
        py = math.sin(t) * Wd * 0.5 * (1.0 - 0.35 * math.cos(t))
        pts.append((px + L * 0.5, py))
    c, s = math.cos(ang), math.sin(ang)
    poly = [(x + px * c - py * s, y + px * s + py * c) for px, py in pts]
    d.polygon(poly, fill=(58, 34, 10, 255))
    inner = [(x + (px * 0.9 + L * 0.04) * c - py * 0.72 * s, y + (px * 0.9 + L * 0.04) * s + py * 0.72 * c) for px, py in pts]
    d.polygon(inner, fill=gold(light))
    d.line([(x, y), (x + L * 0.85 * c, y + L * 0.85 * s)], fill=gold(max(0, light - 0.35)), width=max(1, int(Wd * 0.09)))


def laurel_branch(d, cx, cy, r, a0, a1, side, scale=1.0, n=13):
    # dal: yay boyunca; yapraklar dışa/içe dönüşümlü
    pts = []
    for i in range(60):
        a = a0 + (a1 - a0) * i / 59.0
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    d.line(pts, fill=(70, 42, 12, 255), width=int(10 * scale))
    d.line(pts, fill=gold(0.45), width=int(5 * scale))
    for i in range(n):
        t = (i + 0.6) / n
        a = a0 + (a1 - a0) * t
        x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
        tang = a + side * math.pi / 2
        L = (104 - 40 * t) * scale
        Wd = L * 0.46
        light = 0.55 + 0.4 * (1 - abs(math.sin(a)))
        for sgn in (-1, 1):
            leaf(d, x, y, tang + sgn * 0.62 * side * -1 + (0.0 if sgn > 0 else 0.0), L, Wd, min(1.0, light + (0.12 if sgn > 0 else -0.05)))
    # uçta tek yaprak
    a = a1
    x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
    leaf(d, x, y, a + side * math.pi / 2, 50 * scale, 22 * scale, 0.9)


def laurel():
    size = 1024
    im = Image.new("RGBA", (size, int(size * 0.8)), CLEAR)
    d = ImageDraw.Draw(im)
    cx, cy, r = size / 2, size * 0.42, size * 0.36
    # sol dal: aşağıdan (90°) yukarı sola (200°); sağ dal simetrik
    laurel_branch(d, cx, cy, r, math.radians(100), math.radians(222), 1)
    laurel_branch(d, cx, cy, r, math.radians(80), math.radians(-42), -1)
    # alttaki kurdele düğümü
    d.ellipse([cx - 26, cy + r - 22, cx + 26, cy + r + 22], fill=(58, 34, 10, 255))
    d.ellipse([cx - 19, cy + r - 15, cx + 19, cy + r + 15], fill=gold(0.8))
    sh = im.filter(ImageFilter.GaussianBlur(6))
    out = Image.new("RGBA", im.size, CLEAR)
    shadow = Image.new("RGBA", im.size, (0, 0, 0, 0))
    shadow.putalpha(sh.split()[3].point(lambda v: int(v * 0.6)))
    out.alpha_composite(shadow, (6, 8))
    out.alpha_composite(im)
    return out.resize((512, 410), Image.LANCZOS)


def logo_helmet():
    """Tunç murmillo miğferi: kubbe, geniş kenar, ızgaralı yüz siperi, kızıl sorguç (gölgeli)."""
    S2 = 4
    im = Image.new("RGBA", (256 * S2, 256 * S2), CLEAR)
    d = ImageDraw.Draw(im)
    q = lambda v: v * S2
    cx = 128
    # sorguç: koyudan açığa kızıl lifler
    for i in range(46):
        a = math.radians(196 + i * 3.4)
        for k, (r0, r1, colr) in enumerate(((38, 92, (92, 10, 8)), (40, 86, (176, 24, 16)), (44, 76, (214, 52, 34)))):
            x0, y0 = cx + math.cos(a) * r0, 104 + math.sin(a) * r0
            x1, y1 = cx + math.cos(a) * r1, 104 + math.sin(a) * r1
            d.line([(q(x0), q(y0)), (q(x1), q(y1))], fill=colr + (255,), width=q(4 - k))
    # kubbe: koyu kenardan açık merkeze katmanlar
    for k in range(14):
        t = k / 13.0
        c = tuple(int(a + (b - a) * t) for a, b in zip((70, 50, 30), (214, 188, 140))) + (255,)
        ox, oy = -6 * t, -10 * t
        r = 56 - 30 * t
        d.ellipse([q(cx - r + ox), q(112 - r * 1.05 + oy), q(cx + r + ox), q(112 + r * 1.05 + oy)], fill=c)
    # yanaklar ve alt gövde
    d.rounded_rectangle([q(cx - 52), q(112), q(cx + 52), q(178)], radius=q(16), fill=(150, 116, 74, 255))
    d.rounded_rectangle([q(cx - 46), q(116), q(cx + 46), q(174)], radius=q(14), fill=(186, 152, 102, 255))
    # yüz siperi (koyu ızgara)
    d.rounded_rectangle([q(cx - 30), q(118), q(cx + 30), q(172)], radius=q(10), fill=(70, 54, 38, 255))
    for r in range(4):
        for c in range(5):
            x = cx - 20 + c * 10
            y = 128 + r * 11
            d.ellipse([q(x - 3.2), q(y - 3.2), q(x + 3.2), q(y + 3.2)], fill=(18, 12, 8, 255))
    # orta sırt
    d.rounded_rectangle([q(cx - 4), q(58), q(cx + 4), q(118)], radius=q(3), fill=(226, 204, 158, 255))
    # geniş kenar
    d.ellipse([q(cx - 96), q(168), q(cx + 96), q(204)], fill=(92, 66, 40, 255))
    d.ellipse([q(cx - 92), q(166), q(cx + 92), q(196)], fill=(196, 164, 112, 255))
    d.ellipse([q(cx - 70), q(170), q(cx + 70), q(190)], fill=(150, 118, 78, 255))
    # parıltı
    d.ellipse([q(cx - 34), q(72), q(cx - 14), q(96)], fill=(255, 244, 214, 150))
    im = im.resize((256, 256), Image.LANCZOS)
    sh = Image.new("RGBA", im.size, (0, 0, 0, 0))
    sh.putalpha(im.split()[3].filter(ImageFilter.GaussianBlur(5)).point(lambda v: int(v * 0.7)))
    out = Image.new("RGBA", im.size, CLEAR)
    out.alpha_composite(sh, (4, 6))
    out.alpha_composite(im)
    return out

# ---------------------------------------------------------------- sancak


def banner():
    Wd, H = 256, 512
    rng = random.Random(7)
    im = Image.new("RGBA", (Wd, H), CLEAR)
    px = im.load()
    for y in range(H):
        for x in range(Wd):
            fold = 0.82 + 0.18 * math.sin(x / Wd * math.pi * 5.0 + 0.7) * math.sin(y / H * 2.0 + 1.1)
            n = rng.random() * 0.06
            r = int((150 + 40 * fold) * (fold + n - 0.03))
            px[x, y] = (min(255, r), int(18 * fold), int(14 * fold), 255)
    d = ImageDraw.Draw(im)
    # kırlangıç kuyruğu alt kenar
    d.polygon([(0, H - 60), (Wd / 2, H - 4), (Wd, H - 60), (Wd, H), (0, H)], fill=CLEAR)
    d.polygon([(0, H - 60), (Wd / 2, H - 4), (Wd, H - 60), (Wd, H - 70), (Wd / 2, H - 16), (0, H - 70)], fill=(212, 168, 74, 255))
    # altın kenar şeritleri ve üst çubuk
    for x0 in (10, Wd - 18):
        d.rectangle([x0, 0, x0 + 8, H - 66 - (0 if x0 < 20 else 0)], fill=(206, 160, 66, 255))
    d.rectangle([0, 0, Wd, 22], fill=(96, 60, 22, 255))
    d.rectangle([0, 22, Wd, 30], fill=(214, 172, 80, 255))
    # defne amblemi
    em = laurel().resize((236, 189), Image.LANCZOS)
    im.alpha_composite(em, ((Wd - 236) // 2, 140))
    return im


def locked_portrait(kind):
    """Modeli olmayan sınıf için karanlık siluet (256 px)."""
    im = canvas(256)
    d = ImageDraw.Draw(im)
    col = (32, 26, 22, 255)
    # omuzlar
    d.pieslice([P(20), P(160), P(236), P(360)], 180, 360, fill=col)
    if kind == "thraex":
        helmet(d, 128, 150, 1.8, col, col, (22, 18, 16, 255))
        d.polygon([(P(128), P(40)), (P(176), P(22)), (P(150), P(70))], fill=col)  # grifon sorguç
    elif kind == "secutor":
        d.ellipse([P(78), P(52), P(178), P(196)], fill=col)
        d.ellipse([P(104), P(104), P(116), P(116)], fill=(14, 12, 10, 255))
        d.ellipse([P(140), P(104), P(152), P(116)], fill=(14, 12, 10, 255))
    else:  # retiarius: başı açık, omuzda galerus
        d.ellipse([P(92), P(62), P(164), P(150)], fill=col)
        d.polygon([(P(150), P(150)), (P(236), P(120)), (P(236), P(190)), (P(170), P(200))], fill=col)
    return im.resize((256, 256), Image.LANCZOS)


FONT_TITLE = os.path.join(ROOT, "assets", "fonts", "cinzel_700.woff2")


def _bg_disc(size, inset=0):
    """Koyu kızıl, ortası aydınlık zemin (uygulama simgesi arka planı)."""
    bg = Image.new("RGBA", (size, size), (24, 8, 6, 255))
    glow = Image.new("RGBA", (size, size), CLEAR)
    gd = ImageDraw.Draw(glow)
    for k in range(40):
        t = k / 39.0
        r = size * (0.75 - 0.55 * t)
        c = (int(40 + 120 * t), int(10 + 18 * t), int(8 + 8 * t), 255)
        gd.ellipse([size / 2 - r, size * 0.46 - r, size / 2 + r, size * 0.46 + r], fill=c)
    bg.alpha_composite(glow.filter(ImageFilter.GaussianBlur(size * 0.04)))
    return bg


def _emblem(size):
    """Defne çelengi içinde tunç miğfer (saydam zemin)."""
    em = Image.new("RGBA", (size, size), CLEAR)
    la = laurel().resize((int(size * 0.98), int(size * 0.98 * 0.8)), Image.LANCZOS)
    em.alpha_composite(la, (int(size * 0.01), int(size * 0.16)))
    hm = logo_helmet().resize((int(size * 0.62), int(size * 0.62)), Image.LANCZOS)
    em.alpha_composite(hm, (int(size * 0.19), int(size * 0.13)))
    return em


def app_icons():
    """icon.png (512), uyarlanabilir simge ön/arka plan (432), Play Store simgesi (512)."""
    full = _bg_disc(512)
    full.alpha_composite(_emblem(512).resize((470, 470), Image.LANCZOS), (21, 18))
    mask = Image.new("L", (512, 512), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, 511, 511], radius=96, fill=255)
    rounded = Image.new("RGBA", (512, 512), CLEAR)
    rounded.paste(full, (0, 0), mask)
    rounded.save(os.path.join(ROOT, "icon.png"))
    os.makedirs(os.path.join(ROOT, "assets", "brand"), exist_ok=True)
    full.convert("RGB").save(os.path.join(ROOT, "assets", "brand", "play_store_icon_512.png"))
    # uyarlanabilir: ön plan güvenli bölgede (ortadaki 264 px), arka plan düz desen
    fg = Image.new("RGBA", (432, 432), CLEAR)
    fg.alpha_composite(_emblem(432).resize((280, 280), Image.LANCZOS), (76, 70))
    fg.save(os.path.join(ROOT, "assets", "brand", "icon_fg_432.png"))
    _bg_disc(432).save(os.path.join(ROOT, "assets", "brand", "icon_bg_432.png"))
    # tek renkli (Android 13 temalı simge)
    mono = Image.new("RGBA", (432, 432), CLEAR)
    a = fg.split()[3]
    mono.paste((255, 255, 255, 255), (0, 0), a)
    mono.save(os.path.join(ROOT, "assets", "brand", "icon_mono_432.png"))


def splash():
    """Açılış ekranı: koyu zemin, çelenk + miğfer, LOSSO-I LUDUS yazısı."""
    Wd, H = 1280, 720
    im = Image.new("RGBA", (Wd, H), (20, 12, 8, 255))
    glow = Image.new("RGBA", (Wd, H), CLEAR)
    gd = ImageDraw.Draw(glow)
    for k in range(30):
        t = k / 29.0
        r = 520 - 380 * t
        gd.ellipse([Wd / 2 - r * 1.3, 300 - r, Wd / 2 + r * 1.3, 300 + r], fill=(int(30 + 60 * t), int(16 + 20 * t), int(10 + 8 * t), 255))
    im.alpha_composite(glow.filter(ImageFilter.GaussianBlur(30)))
    em = _emblem(360)
    im.alpha_composite(em, (Wd // 2 - 180, 40))
    d = ImageDraw.Draw(im)
    for text, size, y in (("LOSSO-I", 64, 410), ("LUDUS", 132, 470)):
        f = ImageFont.truetype(FONT_TITLE, size)
        bb = d.textbbox((0, 0), text, font=f)
        x = (Wd - (bb[2] - bb[0])) / 2 - bb[0]
        d.text((x + 3, y + 5), text, font=f, fill=(0, 0, 0, 170))
        d.text((x, y), text, font=f, fill=(246, 210, 128, 255), stroke_width=3, stroke_fill=(70, 34, 10, 255))
    im.convert("RGB").save(os.path.join(ROOT, "assets", "brand", "splash.png"))


def main():
    os.makedirs(UI, exist_ok=True)
    for name, fn in ICONS.items():
        save(fn(), os.path.join(UI, name + ".png"), 128)
    laurel().save(os.path.join(UI, "laurel.png"))
    logo_helmet().save(os.path.join(UI, "logo_helmet.png"))
    banner().save(os.path.join(TEX, "banner_laurel.png"))
    for k in ("thraex", "retiarius", "secutor"):
        locked_portrait(k).save(os.path.join(UI, "locked_%s.png" % k))
    app_icons()
    splash()
    print("ok")


if __name__ == "__main__":
    main()
