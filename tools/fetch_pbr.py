#!/usr/bin/env python3
"""Fotoğraf taramalı PBR dokularını Poly Haven'dan (CC0, https://polyhaven.com/license) indirip oyuna işler.

Her doku için 1K renk (diff), OpenGL normal (nor_gl) ve ARM (R: ortam kapanması, G: pürüzlülük,
B: metal) haritası alınır. Renk haritası, sahnelerin ışık dengesi bozulmasın diye eski dokunun ortalama
parlaklığına ve (yarı yarıya) ortalama tonuna çekilir. Çıktı: assets/textures/<ad>.png, <ad>_n.png,
<ad>_arm.png ve assets/textures/CREDITS.md.

Kullanım: python3 -I tools/fetch_pbr.py <indirme_klasörü> [ad ...]
İndirme için curl gerekir (Poly Haven, Python'un varsayılan istemci adını reddediyor).
"""
import json
import os
import subprocess
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "textures")
RES = "1k"

# oyundaki ad: (Poly Haven kimliği, renk tonuna çekme oranı, normal gücü)
SPECS = {
    "sand": ("coast_sand_01", 0.5, 1.0),
    "dirt": ("brown_mud_dry", 0.4, 1.0),
    "dry_grass": ("grass_path_2", 0.35, 1.0),
    "rock": ("rock_boulder_dry", 0.3, 1.0),
    "plaster": ("grey_plaster_02", 0.6, 1.0),
    "roof_tiles": ("clay_roof_tiles_02", 0.3, 1.0),
    "cobble": ("monastery_stone_floor", 0.5, 1.0),
    "wood": ("wood_planks", 0.4, 1.0),
    "sandstone": ("sandstone_blocks_08", 0.4, 1.0),
    "marble": ("marble_rock_02", 0.5, 0.8),
    "leather": ("brown_leather", 0.4, 1.0),
}
MAPS = {"diff": "Diffuse", "nor": "nor_gl", "arm": "arm"}


def fetch(dl, pid):
    os.makedirs(dl, exist_ok=True)
    meta = subprocess.run(["curl", "-sS", "-m", "30", f"https://api.polyhaven.com/files/{pid}"],
                          capture_output=True, check=True).stdout
    files = json.loads(meta)
    out = {}
    for k, m in MAPS.items():
        entry = files[m][RES]
        url = (entry.get("jpg") or entry.get("png"))["url"]
        path = os.path.join(dl, f"{pid}_{k}{os.path.splitext(url)[1]}")
        if not os.path.exists(path) or os.path.getsize(path) == 0:
            subprocess.run(["curl", "-sS", "-m", "180", "-o", path, url], check=True)
        out[k] = path
    return out


def to_lin(a):
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def to_srgb(a):
    a = np.clip(a, 0.0, 1.0)
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * np.power(a, 1 / 2.4) - 0.055)


def load_rgb(path, size=1024):
    im = Image.open(path).convert("RGB")
    if im.size != (size, size):
        im = im.resize((size, size), Image.LANCZOS)
    return np.asarray(im).astype(np.float32) / 255.0


def process(name, pid, hue_mix, nstr, files):
    old_path = os.path.join(OUT, name + ".png")
    diff = to_lin(load_rgb(files["diff"]))
    mean_new = diff.reshape(-1, 3).mean(0)
    if os.path.exists(old_path):
        old = to_lin(load_rgb(old_path))
        mean_old = old.reshape(-1, 3).mean(0)
    else:
        mean_old = mean_new
    lum = np.array([0.2126, 0.7152, 0.0722])
    # ton: kanal oranlarını eski ortalamaya doğru kısmen çek
    ratio = (mean_old / np.maximum(mean_new, 1e-4)) ** hue_mix
    diff = diff * ratio
    # parlaklık: ortalama ışıklılık eskisiyle aynı
    diff *= (mean_old @ lum) / max((diff.reshape(-1, 3).mean(0) @ lum), 1e-4)
    Image.fromarray((to_srgb(diff) * 255 + 0.5).astype(np.uint8)).save(old_path, optimize=True)
    nor = load_rgb(files["nor"])
    if nstr != 1.0:
        v = nor * 2.0 - 1.0
        v[..., :2] *= nstr
        v /= np.linalg.norm(v, axis=-1, keepdims=True)
        nor = v * 0.5 + 0.5
    Image.fromarray((nor * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name + "_n.png"), optimize=True)
    arm = load_rgb(files["arm"])
    Image.fromarray((arm * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name + "_arm.png"), optimize=True)
    for suffix, nm in (("_arm", 0), ("_n", 1)):
        imp = os.path.join(OUT, name + suffix + ".png.import")
        if not os.path.exists(imp):
            with open(imp, "w") as f:
                f.write(IMPORT % {"src": f"res://assets/textures/{name}{suffix}.png", "nm": nm})
    print(f"{name}: {pid}  ort.ışıklılık {mean_new @ lum:.3f} -> {mean_old @ lum:.3f}")


IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="%(src)s"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/normal_map=%(nm)d
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
process/size_limit=1024
detect_3d/compress_to=1
"""


def credits():
    with open(os.path.join(OUT, "CREDITS.md"), "w") as f:
        f.write("# Doku kaynakları\n\n")
        f.write("Aşağıdaki dokular [Poly Haven](https://polyhaven.com) fotoğraf taramalarıdır; lisans: CC0 "
                "(kamu malı, atıf gerekmez — https://polyhaven.com/license). `tools/fetch_pbr.py` ile indirilip "
                "renk/parlaklık sahneye uyarlanmıştır.\n\n")
        f.write("| Oyundaki ad | Poly Haven varlığı |\n|---|---|\n")
        for name, (pid, _, _) in SPECS.items():
            f.write(f"| {name} | [{pid}](https://polyhaven.com/a/{pid}) |\n")
        f.write("\nDiğer dokular (kumaş, mermer zemin, sancak, ağaçlar, kalabalık, efektler) proje içinde "
                "üretilmiştir.\n")


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    dl = sys.argv[1]
    names = sys.argv[2:] or list(SPECS)
    for name in names:
        pid, hue_mix, nstr = SPECS[name]
        process(name, pid, hue_mix, nstr, fetch(dl, pid))
    credits()


if __name__ == "__main__":
    main()
