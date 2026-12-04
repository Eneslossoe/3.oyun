#!/usr/bin/env python3
"""Arka planı silinmiş ağaç görsellerini (Meshy text-to-image) çapraz düzlemli ağaç dokusuna çevirir.

Alfa sınır kutusuna kırpar, gövde dibinin altındaki çimen/gölge artığını siler, kenarı 4'ün
katına ayarlar ve gövde dibinin yatay konumunu (0..1) ve en/boy oranını yazdırır
(build.gd'deki TREES tablosuna girer).

Kullanım: python3 -I tools/make_trees.py <kaynak_klasör> <hedef_klasör>
"""
import sys
import numpy as np
from PIL import Image

# ad: (çıktı yüksekliği, alttan kesilecek pay oranı: yere düşen gölge lekesi)
SPECS = {"olive": (512, 0.0), "cypress": (1024, 0.022), "bush": (256, 0.0)}


def process(name, src, dst):
    im = np.asarray(Image.open(f"{src}/{name}.png").convert("RGBA")).astype(np.float32)
    a = im[:, :, 3] / 255.0
    # arka plan silicinin soluklaştırdığı yaprak kenarlarını geri kazan (alfa kesiği 0.5'te)
    a = np.clip((a - 0.12) / 0.4, 0.0, 1.0)
    rows = np.where((a > 0.5).sum(axis=1) > 2)[0]
    cols = np.where((a > 0.5).sum(axis=0) > 2)[0]
    y0, y1, x0, x1 = rows.min(), rows.max(), cols.min(), cols.max()
    y1 -= int((y1 - y0) * SPECS[name][1])
    # gövde dibi: alttan yukarı, opak sütun genişliği daralıp gövdeye dönüştüğü yer; altındaki
    # yarı saydam çimen ve gölge silinir
    h = y1 - y0
    base = y1
    for y in range(y1, y0 + int(h * 0.7), -1):
        solid = (a[y, x0:x1 + 1] > 0.85).sum()
        if solid > 3:
            base = y
            break
    a[base + 1:, :] = 0.0
    # gövde dibinin altındaki birkaç satırda kalan yarı saydam pikseller de gitsin
    band = slice(max(y0, base - int(h * 0.04)), base + 1)
    a[band] = np.where(a[band] < 0.7, 0.0, a[band])
    im[:, :, 3] = a * 255.0
    crop = im[y0:base + 1, x0:x1 + 1]
    ch, cw = crop.shape[:2]
    # gövde merkezi: dipteki son %6'lık bandın opaklık ağırlıklı x ortalaması
    bot = crop[int(ch * 0.94):, :, 3]
    xs = np.arange(cw)[None, :]
    tc = float((bot * xs).sum() / max(bot.sum(), 1.0)) / cw
    out_h = SPECS[name][0]
    out_w = max(4, int(round(cw * out_h / ch / 4.0)) * 4)
    img = Image.fromarray(np.clip(crop, 0, 255).astype(np.uint8), "RGBA").resize((out_w, out_h), Image.LANCZOS)
    img.save(f"{dst}/{name}.png", optimize=True)
    print(f'"{name}": aspect={cw / ch:.3f} trunk={tc:.3f} size={out_w}x{out_h}')


def main():
    src, dst = sys.argv[1], sys.argv[2]
    for n in SPECS:
        process(n, src, dst)


if __name__ == "__main__":
    main()
