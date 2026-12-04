#!/usr/bin/env python3
"""Meshy'de üretilen doku örneklerini (kare numune fotoğrafları) oyun dokusuna çevirir.

Adımlar: numunenin iç kısmını kırp -> ışık eğimini düzle -> en az hatalı kesik (min-cut)
ile kenarları dikişsiz birleştir -> renk/parlaklık hedefine çek -> 1024'e ölçekle ->
parlaklıktan normal haritası üret.

Kullanım: python3 -I tools/make_textures.py <kaynak_klasör> <hedef_klasör> [ad ...]
"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

# ad: (kaynak, iç pay, hedef parlaklık, doygunluk, normal gücü, yapılı mı, çıktı boyu)
SPECS = {
    "dry_grass":    ("grass",   0.10, 0.36, 0.95, 0.0, False, 1024),
    "dirt":         ("dirt",    0.06, 0.47, 0.90, 2.2, False, 1024),
    "sand":         ("sand",    0.25, 0.52, 0.62, 0.9, False, 1024),
    "rock":         ("rock",    0.10, 0.52, 0.50, 3.0, False, 1024),
    "plaster":      ("plaster", 0.08, 0.76, 0.70, 1.4, False, 1024),
    "roof_tiles":   ("roof",    0.05, 0.42, 0.95, 3.2, True, 1024),
    "cobble":       ("cobble",  0.08, 0.47, 0.58, 2.4, True, 1024),
    "wood":         ("wood",    0.04, 0.34, 0.90, 2.4, True, 1024),
    "sandstone":    ("ashlar",  0.21, 0.60, 0.68, 3.0, True, 512),
    "cloth_red":    ("cloth",   0.08, 0.26, 1.00, 1.8, False, 512),
}
# Fotoğrafı olmayan (arka plan silici bozduğu için) dokular: prosedürel mermer.
PROCEDURAL = ("marble", "marble_floor", "leather")


def to_lin(a):
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def to_srgb(a):
    a = np.clip(a, 0.0, 1.0)
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * np.power(a, 1 / 2.4) - 0.055)


def interior(rgba, inset):
    """Alfa maskesindeki en büyük dolu kareyi bulup içten pay bırakarak kırpar."""
    a = rgba[:, :, 3].astype(np.float32) / 255.0
    rgb = rgba[:, :, :3].astype(np.float32) / 255.0
    solid = ndimage.binary_closing(a > 0.35, iterations=6)
    if solid.mean() < 0.2:
        # alfa yoksa ya da bozuksa: arka plandan farkla maske kur
        bg = np.median(np.concatenate([rgb[0], rgb[-1], rgb[:, 0], rgb[:, -1]]), axis=0)
        solid = np.abs(rgb - bg).sum(axis=2) > 0.12
    solid = ndimage.binary_opening(solid, iterations=3)
    rows = np.where(solid.mean(axis=1) > 0.5)[0]
    cols = np.where(solid.mean(axis=0) > 0.5)[0]
    y0, y1, x0, x1 = rows.min(), rows.max(), cols.min(), cols.max()
    s = min(y1 - y0, x1 - x0)
    cy, cx = (y0 + y1) // 2, (x0 + x1) // 2
    h = int(s * (1.0 - 2 * inset) / 2)
    return rgb[cy - h:cy + h, cx - h:cx + h]


def flatten(img, sigma_frac=0.16):
    """Düşük frekanslı ışık/renk eğimini kaldırır (kanal başına)."""
    lin = to_lin(img)
    sig = img.shape[0] * sigma_frac
    out = np.empty_like(lin)
    for c in range(3):
        low = ndimage.gaussian_filter(lin[:, :, c], sig, mode="reflect")
        out[:, :, c] = lin[:, :, c] / np.maximum(low, 1e-3) * low.mean()
    return out


def _min_cut_path(err):
    """err: (H, W) -> her satır için kesik sütunu (dikey en düşük maliyetli yol)."""
    h, w = err.shape
    cost = err.copy()
    for y in range(1, h):
        prev = cost[y - 1]
        left = np.concatenate([[np.inf], prev[:-1]])
        right = np.concatenate([prev[1:], [np.inf]])
        cost[y] += np.minimum(np.minimum(left, prev), right)
    path = np.zeros(h, dtype=int)
    path[-1] = int(np.argmin(cost[-1]))
    for y in range(h - 2, -1, -1):
        x = path[y + 1]
        lo, hi = max(0, x - 1), min(w, x + 2)
        path[y] = lo + int(np.argmin(cost[y, lo:hi]))
    return path, float(cost[-1].min()) / h


def seam_x(img, band, search):
    """Yatayda dikişsiz yapar: sağ şeridi sol şeritle en az hatalı kesikle birleştirir."""
    n = img.shape[1]
    best = None
    for m in range(n - band - search, n - band + 1, 2):
        err = ((img[:, m:m + band] - img[:, 0:band]) ** 2).sum(axis=2)
        path, c = _min_cut_path(ndimage.gaussian_filter(err, 1.0))
        if best is None or c < best[0]:
            best = (c, m, path)
    _, m, path = best
    out = img[:, :m].copy()
    cols = np.arange(band)[None, :]
    use_right = cols < path[:, None]
    out[:, :band] = np.where(use_right[:, :, None], img[:, m:m + band], img[:, :band])
    # kesik çizgisini 2 piksel yumuşat
    soft = ndimage.gaussian_filter(use_right.astype(np.float32), 1.2)
    out[:, :band] = soft[:, :, None] * img[:, m:m + band] + (1 - soft[:, :, None]) * img[:, :band]
    return out


def make_tileable(img, structured):
    band = int(img.shape[0] * (0.10 if structured else 0.14))
    search = int(img.shape[0] * (0.12 if structured else 0.04))
    t = seam_x(img, band, search)
    t = seam_x(t.transpose(1, 0, 2), band, search).transpose(1, 0, 2)
    s = min(t.shape[0], t.shape[1])
    return t[:s, :s]


def grade(lin, target_lum, sat, contrast=1.0):
    if contrast != 1.0:
        m = lin.reshape(-1, 3).mean(axis=0)
        lin = m + (lin - m) * contrast
        lin = np.clip(lin, 1e-4, None)
    lum = (lin * np.array([0.2126, 0.7152, 0.0722])).sum(axis=2)
    mean_srgb = to_srgb(lum).mean()
    # parlaklığı hedefe çek (sRGB ortalaması üzerinden, gamma ile)
    g = np.log(max(target_lum, 1e-3)) / np.log(max(mean_srgb, 1e-3))
    srgb = to_srgb(lin)
    srgb = np.power(np.clip(srgb, 1e-4, 1.0), g)
    gray = (srgb * np.array([0.2126, 0.7152, 0.0722])).sum(axis=2, keepdims=True)
    srgb = gray + (srgb - gray) * sat
    return np.clip(srgb, 0.0, 1.0)


def wrap_resize(img, size):
    """Döşenebilirliği bozmadan ölçekle: kenarları sarıp büyütür, sonra ortayı keser."""
    n = img.shape[0]
    pad = n // 8
    big = np.pad(img, ((pad, pad), (pad, pad), (0, 0)), mode="wrap")
    k = size / n
    im = Image.fromarray((np.clip(big, 0, 1) * 255 + 0.5).astype(np.uint8))
    im = im.resize((int(round(big.shape[1] * k)), int(round(big.shape[0] * k))), Image.LANCZOS)
    p = int(round(pad * k))
    return np.asarray(im).astype(np.float32)[p:p + size, p:p + size] / 255.0


def normal_map(srgb, strength):
    lum = (srgb * np.array([0.2126, 0.7152, 0.0722])).sum(axis=2)
    h = ndimage.gaussian_filter(lum, 1.0, mode="wrap")
    h = h - ndimage.gaussian_filter(lum, 24.0, mode="wrap")  # yalnızca kabartma
    dx = ndimage.sobel(h, axis=1, mode="wrap")
    dy = ndimage.sobel(h, axis=0, mode="wrap")
    nx = -dx * strength
    ny = dy * strength  # OpenGL (Y+) düzeni
    nz = np.ones_like(nx)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    n = np.stack([nx / l, ny / l, nz / l], axis=2)
    return n * 0.5 + 0.5


def save(arr, path):
    Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB").save(path, optimize=True)


def build(name, src_dir, dst_dir):
    if name == "leather":
        return leather(dst_dir)
    if name in PROCEDURAL:
        return marble(name, dst_dir)
    src, inset, lum, sat, nstr, structured, size = SPECS[name]
    rgba = np.asarray(Image.open(f"{src_dir}/{src}.png").convert("RGBA"))
    crop = interior(rgba, inset)
    lin = flatten(crop, 0.22 if structured else 0.14)
    tile = make_tileable(lin, structured)
    srgb = grade(tile, lum, sat, 0.72 if name == "cobble" else 1.0)
    out = wrap_resize(srgb, size)
    save(out, f"{dst_dir}/{name}.png")
    if nstr > 0:
        save(normal_map(out, nstr), f"{dst_dir}/{name}_n.png")
    print(name, "<-", src, crop.shape[0], "->", size)


def _turb(n, rng, scales):
    t = np.zeros((n, n), np.float32)
    amp = 1.0
    for sc in scales:
        f = ndimage.gaussian_filter(rng.standard_normal((n, n)).astype(np.float32), sc, mode="wrap")
        t += f / (f.std() + 1e-6) * amp
        amp *= 0.5
    return t / np.abs(t).max()


def marble(name, dst_dir, n=1024):
    """Damarlı beyaz mermer; marble_floor için 4x4 levha, ince derz ve levha başına ton farkı."""
    rng = np.random.default_rng(155 if name == "marble" else 156)
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    base = np.array([0.72, 0.70, 0.66], np.float32)
    out = np.empty((n, n, 3), np.float32)
    turb = _turb(n, rng, [110, 48, 18, 6])
    fine = _turb(n, rng, [2, 1])
    if name == "marble":
        cells = np.zeros((n, n), int)
        k = 3.0
    else:
        cells = (np.floor(x * 4) + np.floor(y * 4) * 4).astype(int)
        k = 0
    vein = np.zeros((n, n), np.float32)
    shade = np.ones((n, n), np.float32)
    for c in np.unique(cells):
        m = cells == c
        a = rng.uniform(0, np.pi)
        # yönlü sinüs + türbülans = damar; döşenebilirlik için tam sayı frekans
        fx, fy = (round(np.cos(a) * 3), round(np.sin(a) * 3)) if k == 0 else (2, 1)
        fx, fy = (fx or 1), fy
        ph = rng.uniform(0, 6.28)
        v = np.abs(np.sin((x * fx + y * fy) * np.pi * 2 + turb * 5.5 + ph))
        v = 0.8 * np.power(1.0 - v, 14.0) + 0.25 * np.power(1.0 - np.abs(np.sin((x * fy - y * fx) * np.pi * 4 + turb * 7 + ph)), 30.0)
        vein[m] = v[m]
        shade[m] = rng.uniform(0.94, 1.03)
    vein = ndimage.gaussian_filter(vein, 1.6, mode="wrap")
    cloud = 0.5 + 0.5 * turb
    for ch in range(3):
        out[:, :, ch] = base[ch] * shade * (0.93 + 0.07 * cloud) + fine * 0.015
    tint = np.array([0.52, 0.53, 0.56], np.float32)
    out = out * (1 - vein[:, :, None] * 0.55) + tint * vein[:, :, None] * 0.55 * 0.6
    if name == "marble_floor":
        gx = np.abs(((x * 4) % 1.0) - 0.5) * 2
        gy = np.abs(((y * 4) % 1.0) - 0.5) * 2
        edge = np.maximum(gx, gy)
        joint = np.clip((edge - 0.985) / 0.01, 0, 1)
        bevel = np.clip((edge - 0.95) / 0.035, 0, 1) * 0.08
        out = out * (1 - bevel[:, :, None]) * (1 - joint[:, :, None] * 0.55)
    out = np.clip(out, 0, 1)
    save(out, f"{dst_dir}/{name}.png")
    save(normal_map(out, 1.2), f"{dst_dir}/{name}_n.png")
    print(name, "<- procedural", n)


def leather(dst_dir, n=512):
    """Yağlanmış, yıpranmış kahverengi deri: lekeli ton, ince gözenek dokusu, kırışıklar."""
    rng = np.random.default_rng(42)
    mott = _turb(n, rng, [60, 20, 6])
    grain = ndimage.gaussian_filter(rng.standard_normal((n, n)).astype(np.float32), 1.3, mode="wrap")
    grain = grain / grain.std()
    pores = np.clip(-grain - 1.2, 0, 2) * 0.5
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    warp = _turb(n, rng, [40, 12])
    crease = np.power(1.0 - np.abs(np.sin((y * 7 + warp * 0.9) * np.pi * 2)), 30.0)
    crease += 0.6 * np.power(1.0 - np.abs(np.sin((x * 5 + y * 2 + warp * 1.4) * np.pi * 2)), 40.0)
    crease = ndimage.gaussian_filter(crease, 0.8, mode="wrap")
    base = np.array([0.40, 0.25, 0.14], np.float32)
    shade = 1.0 + mott * 0.18 + grain * 0.035 - pores * 0.25 - crease * 0.22
    out = np.clip(base[None, None, :] * shade[:, :, None], 0, 1)
    save(out, f"{dst_dir}/leather.png")
    save(normal_map(out, 2.5), f"{dst_dir}/leather_n.png")
    print("leather <- procedural", n)


def main():
    src_dir, dst_dir = sys.argv[1], sys.argv[2]
    names = sys.argv[3:] or list(SPECS) + list(PROCEDURAL)
    for n in names:
        build(n, src_dir, dst_dir)


if __name__ == "__main__":
    main()
