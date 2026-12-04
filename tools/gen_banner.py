#!/usr/bin/env python3
"""Arena flamaları: kızıl keten üzerine altın kenar şeridi, defne çelengi ve SPQR yazısı.
Çıktı: assets/textures/banner.png (256x512, alfa yok; alt ucu üçgen kesik için alfa kanalı var)."""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H = 256, 512
rng = np.random.default_rng(7)

# kumaş: dokuma gürültüsü + yatay/dikey iplik çizgileri
base = np.array([128, 18, 16], np.float32)
n = rng.normal(0, 1, (H, W)).astype(np.float32)
n = np.array(Image.fromarray(((n * 20) + 128).clip(0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.7)), np.float32) / 128.0 - 1.0
yy, xx = np.mgrid[0:H, 0:W]
weave = 0.06 * np.sin(xx * math.pi * 0.9) * np.sin(yy * math.pi * 0.9)
fold = 0.12 * np.sin(xx / W * math.pi * 3.0) ** 2  # hafif dikey kıvrım gölgesi
shade = 1.0 + n * 0.08 + weave - fold
img = (base[None, None, :] * shade[..., None]).clip(0, 255).astype(np.uint8)
im = Image.fromarray(img, "RGB").convert("RGBA")
d = ImageDraw.Draw(im)
gold = (214, 168, 70, 255)
dark_gold = (150, 108, 38, 255)
# kenar şeritleri
for o, c in [(10, gold), (16, dark_gold)]:
    d.rectangle([o, o, W - 1 - o, H - 70 - o], outline=c, width=3)
# defne çelengi: iki yay boyunca yapraklar
cx, cy, R = W // 2, 200, 70
for side in (-1, 1):
    for k in range(13):
        a = math.radians(200 - k * 11) if side < 0 else math.radians(-20 + k * 11)
        a = math.pi - a if side < 0 else a
        x = cx + side * R * abs(math.cos(math.radians(-90 + k * 13)))
        y = cy + R * math.sin(math.radians(-90 + k * 13))
        ang = math.radians(-90 + k * 13)
        lx, ly = math.cos(ang + side * 0.9) * 13, math.sin(ang + side * 0.9) * 13
        d.polygon([(x - lx * 0.2, y - ly * 0.2), (x + lx + ly * 0.35, y + ly - lx * 0.35), (x + lx * 1.25, y + ly * 1.25),
                   (x + lx - ly * 0.35, y + ly + lx * 0.35)], fill=gold, outline=dark_gold)
d.ellipse([cx - 8, cy + R - 8, cx + 8, cy + R + 8], fill=gold)
# SPQR
font = None
for fp in ["/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf", "/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf"]:
    if os.path.exists(fp):
        font = ImageFont.truetype(fp, 46)
        break
if font is None:
    font = ImageFont.load_default()
tw = d.textlength("SPQR", font=font)
d.text((cx - tw / 2, cy - 26), "SPQR", fill=gold, font=font, stroke_width=1, stroke_fill=dark_gold)
# alt uç: kırlangıç kuyruğu (üçgen kesik) + püskül şeridi
mask = Image.new("L", (W, H), 255)
md = ImageDraw.Draw(mask)
md.polygon([(0, H - 70), (W // 2, H - 10), (W, H - 70), (W, H), (0, H)], fill=0)
d.line([(0, H - 70), (W // 2, H - 10), (W, H - 70)], fill=gold, width=5)
im.putalpha(mask)
im.save(os.path.join(ROOT, "assets", "textures", "banner.png"))
print("banner.png yazıldı")
