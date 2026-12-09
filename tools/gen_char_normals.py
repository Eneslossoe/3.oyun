#!/usr/bin/env python3
"""Karakter dokularından ince ayrıntı normal haritası üretir (kumaş kıvrımı, deri dikişi, ten gözeneği).

Meshy karakterlerinde yalnız renk haritası var; düz ışıklanan yüzey plastik görünüyor. Renk haritasının
ışıklılığı yüksek geçiren süzgeçten geçirilip (yalnız ince ayrıntı kalsın, büyük renk alanları kabartmaya
dönüşmesin) yükseklik sayılır ve Sobel türeviyle OpenGL (Y+) normal haritası yazılır. UV adası
kenarlarındaki keskin renk geçişleri dikiş izi bırakmasın diye kenar maskesiyle bastırılır.

Kullanım: python3 -I tools/gen_char_normals.py   (assets/models/chars/<ad>_Image_0.jpg -> <ad>_n.png)
"""
import glob
import os

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STRENGTH = 4.0


def build(src, dst):
    im = np.asarray(Image.open(src).convert("RGB")).astype(np.float32) / 255.0
    lum = im @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    # yüksek geçiren: büyük renk bölgelerini çıkar
    hp = lum - ndimage.gaussian_filter(lum, 3.5)
    hp = ndimage.gaussian_filter(hp, 0.7)
    # güçlü renk sınırları (UV adası kenarı, boyalı desen sınırı) kabartmayı abartmasın
    edge = np.hypot(ndimage.sobel(ndimage.gaussian_filter(lum, 2.0), 0), ndimage.sobel(ndimage.gaussian_filter(lum, 2.0), 1))
    damp = 1.0 / (1.0 + (edge / 0.1) ** 2)
    damp = ndimage.minimum_filter(damp, 5)
    h = np.clip(hp, -0.08, 0.08) * damp
    dx = ndimage.sobel(h, 1)
    dy = ndimage.sobel(h, 0)
    n = np.dstack([-dx * STRENGTH, dy * STRENGTH, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    out = ((n * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(out).save(dst, optimize=True)
    print(os.path.relpath(dst, ROOT))


def main():
    for src in sorted(glob.glob(os.path.join(ROOT, "assets/models/chars/*_Image_0.jpg"))):
        dst = src.replace("_Image_0.jpg", "_n.png")
        build(src, dst)
        imp = dst + ".import"
        if not os.path.exists(imp):
            rel = "res://" + os.path.relpath(dst, ROOT)
            with open(imp, "w") as f:
                f.write(f"""[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="{rel}"

[params]

compress/mode=2
compress/normal_map=1
mipmaps/generate=true
process/size_limit=1024
detect_3d/compress_to=1
""")


if __name__ == "__main__":
    main()
