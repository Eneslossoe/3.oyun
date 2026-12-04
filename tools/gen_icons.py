#!/usr/bin/env python3
"""Arayüz ikonları (beyaz, şeffaf zemin; oyunda renklendirilir) + uygulama ikonu."""
import math
import os
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "ui")
os.makedirs(OUT, exist_ok=True)
S = 256  # çizim boyutu, sonra 128'e küçültülür
W = (255, 255, 255, 255)


def new():
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def save(im, name, size=128):
    im = im.resize((size, size), Image.LANCZOS)
    im.save(os.path.join(OUT, name + ".png"))


def rot(pts, ang, c=(S / 2, S / 2)):
    ca, sa = math.cos(ang), math.sin(ang)
    return [((x - c[0]) * ca - (y - c[1]) * sa + c[0], (x - c[0]) * sa + (y - c[1]) * ca + c[1]) for x, y in pts]


# kılıç
im, d = new()
blade = [(122, 20), (134, 20), (140, 40), (140, 160), (116, 160), (116, 40)]
guard = [(84, 160), (172, 160), (172, 176), (84, 176)]
grip = [(120, 176), (136, 176), (136, 220), (120, 220)]
a = math.radians(40)
for poly in (blade, guard, grip):
    d.polygon(rot(poly, a), fill=W)
cx, cy = rot([(128, 232)], a)[0]
d.ellipse([cx - 16, cy - 16, cx + 16, cy + 16], fill=W)
save(im, "attack")

# ağır saldırı (kılıç + darbe çizgileri)
im2 = im.copy()
d2 = ImageDraw.Draw(im2)
for i in range(3):
    r = 90 + i * 22
    d2.arc([128 - r, 128 - r, 128 + r, 128 + r], 200, 250, fill=W, width=10)
save(im2, "heavy")

# kalkan (scutum)
im, d = new()
d.rounded_rectangle([60, 24, 196, 232], radius=36, fill=W)
d.rounded_rectangle([76, 40, 180, 216], radius=26, fill=(0, 0, 0, 0))
d.ellipse([104, 104, 152, 152], fill=W)
d.rectangle([122, 40, 134, 216], fill=W)
save(im, "block")

# kaçınma (çift ok)
im, d = new()
for ox in (0, 70):
    d.polygon([(40 + ox, 60), (100 + ox, 128), (40 + ox, 196), (66 + ox, 196), (126 + ox, 128), (66 + ox, 60)], fill=W)
save(im, "dodge")

# zıplama
im, d = new()
d.polygon([(128, 30), (210, 120), (160, 120), (160, 220), (96, 220), (96, 120), (46, 120)], fill=W)
save(im, "jump")

# koşu (şimşek)
im, d = new()
d.polygon([(150, 16), (64, 140), (122, 140), (96, 240), (196, 104), (136, 104), (172, 16)], fill=W)
save(im, "sprint")
save(im, "stamina")

# el (etkileşim)
im, d = new()
d.rounded_rectangle([70, 110, 190, 230], radius=40, fill=W)
for i, h in enumerate([70, 40, 48, 70]):
    x = 72 + i * 30
    d.rounded_rectangle([x, h, x + 24, 150], radius=12, fill=W)
d.rounded_rectangle([30, 120, 92, 150], radius=14, fill=W)
save(im, "interact")

# kalp
im, d = new()
d.ellipse([28, 40, 132, 144], fill=W)
d.ellipse([124, 40, 228, 144], fill=W)
d.polygon([(34, 110), (222, 110), (128, 226)], fill=W)
save(im, "heart")

# ekmek (açlık)
im, d = new()
d.ellipse([20, 70, 236, 200], fill=W)
for i in range(3):
    x = 80 + i * 44
    d.line([(x, 90), (x + 26, 150)], fill=(0, 0, 0, 0), width=14)
save(im, "hunger")

# ay (enerji / uyku)
im, d = new()
d.ellipse([30, 30, 226, 226], fill=W)
d.ellipse([84, 10, 260, 186], fill=(0, 0, 0, 0))
save(im, "energy")

# damla (tuvalet)
im, d = new()
d.polygon([(128, 18), (198, 140), (58, 140)], fill=W)
d.ellipse([52, 92, 204, 240], fill=W)
save(im, "bladder")

# sikke
im, d = new()
d.ellipse([20, 20, 236, 236], fill=W)
d.ellipse([46, 46, 210, 210], fill=(0, 0, 0, 0))
d.ellipse([62, 62, 194, 194], fill=W)
d.rectangle([116, 84, 140, 172], fill=(0, 0, 0, 0))
save(im, "coin")

# yıldız (seviye)
im, d = new()
pts = []
for i in range(10):
    r = 112 if i % 2 == 0 else 48
    ang = -math.pi / 2 + i * math.pi / 5
    pts.append((128 + r * math.cos(ang), 132 + r * math.sin(ang)))
d.polygon(pts, fill=W)
save(im, "star")

# menü
im, d = new()
for y in (56, 116, 176):
    d.rounded_rectangle([40, y, 216, y + 28], radius=12, fill=W)
save(im, "menu")

# miğfer (karakter)
im, d = new()
d.pieslice([40, 50, 216, 226], 180, 360, fill=W)
d.rectangle([40, 136, 216, 200], fill=W)
d.rectangle([100, 120, 156, 200], fill=(0, 0, 0, 0))
d.rectangle([118, 120, 138, 236], fill=W)
d.ellipse([90, 10, 166, 70], fill=W)
save(im, "helmet")

# konuşma balonu
im, d = new()
d.rounded_rectangle([20, 30, 236, 180], radius=40, fill=W)
d.polygon([(60, 170), (110, 170), (50, 236)], fill=W)
save(im, "chat")

# zincirli kapı / yolculuk (ok)
im, d = new()
d.polygon([(30, 100), (150, 100), (150, 40), (236, 128), (150, 216), (150, 156), (30, 156)], fill=W)
save(im, "travel")

# joystick tabanı ve topuzu (yumuşak daireler)
im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
d.ellipse([6, 6, S - 6, S - 6], outline=(255, 255, 255, 200), width=8)
d.ellipse([20, 20, S - 20, S - 20], fill=(255, 255, 255, 40))
save(im, "joy_base", 256)
im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
d.ellipse([10, 10, S - 10, S - 10], fill=(255, 255, 255, 230))
save(im, "joy_knob", 128)

# yuvarlak buton zemini
im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
d.ellipse([4, 4, S - 4, S - 4], fill=(20, 14, 10, 150), outline=(214, 170, 96, 230), width=8)
save(im, "btn_round", 256)

# uygulama ikonu: kırmızı zemin, tunç miğfer, altın çerçeve
I = 512
im = Image.new("RGBA", (I, I), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
d.rounded_rectangle([0, 0, I - 1, I - 1], radius=96, fill=(120, 18, 14, 255))
d.rounded_rectangle([18, 18, I - 19, I - 19], radius=82, outline=(222, 176, 92, 255), width=14)
# Korint miğferi: kubbe, yanak siperleri, T biçimli yüz açıklığı, at kılı sorguç
br = (214, 160, 78, 255)
dk = (70, 16, 12, 255)
d.pieslice([100, 60, 412, 372], 180, 360, fill=(200, 30, 24, 255))  # sorguç yelpazesi
d.rectangle([100, 200, 412, 222], fill=(120, 18, 14, 255))
d.ellipse([130, 150, 382, 402], fill=br)
d.polygon([(130, 276), (382, 276), (370, 440), (300, 462), (212, 462), (142, 440)], fill=br)
d.polygon([(166, 282), (346, 282), (346, 318), (276, 318), (270, 462), (242, 462), (236, 318), (166, 318)], fill=dk)
d.line([(150, 236), (362, 236)], fill=(170, 116, 50, 255), width=8)
im.save(os.path.join(ROOT, "icon.png"))
im.resize((192, 192), Image.LANCZOS).save(os.path.join(OUT, "app_icon_192.png"))
print("icons ok")
