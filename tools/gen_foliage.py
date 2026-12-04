#!/usr/bin/env python3
"""3B ağaçların dokuları: yaprak kümesi atlası ve ağaç kabuğu.

Yaprak kümeleri ağaç fotoğraflarının (assets/textures/trees/*.png) taç bölgesinden kesilir;
kenarlar düzensiz, yuvarlak bir maskeyle yumuşatılır ki her kart dallardan sarkan bir yaprak
öbeği gibi dursun. Atlas: 4 sütun x 3 satır, 256 px hücreler.
  satır 0: zeytin, satır 1: servi, satır 2: çalı
Kabuk (bark.png, 256x512): dikey çatlaklı gri-kahve, döşenebilir.

Kullanım: python3 -I tools/gen_foliage.py <proje_kökü>
"""
import sys
import numpy as np
from PIL import Image

CELL = 256
rng = np.random.default_rng(1554)


def load(root, name):
    im = np.asarray(Image.open(f"{root}/assets/textures/trees/{name}.png").convert("RGBA")).astype(np.float32) / 255.0
    return im


def blob_mask(n, elong=1.0, seed=0):
    """Düzensiz kenarlı yuvarlak maske (0..1); kenara doğru geniş geçiş."""
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    cx = cy = (n - 1) / 2.0
    dx = (x - cx) / (n * 0.5)
    dy = (y - cy) / (n * 0.5) / elong
    ang = np.arctan2(dy, dx)
    rad = np.sqrt(dx * dx + dy * dy)
    # kenar dalgalanması: birkaç harmonik
    wob = np.zeros_like(ang)
    for k in range(3, 9):
        wob += r.uniform(0.02, 0.06) * np.sin(k * ang + r.uniform(0, 6.28))
    edge = 0.86 + wob
    return np.clip((edge - rad) / 0.38, 0.0, 1.0)


def pick_patch(im, box, size, cov_lo, cov_hi, tries=400):
    x0, y0, x1, y1 = box
    a = im[:, :, 3]
    best = None
    for _ in range(tries):
        px = int(rng.integers(x0, max(x0 + 1, x1 - size)))
        py = int(rng.integers(y0, max(y0 + 1, y1 - size)))
        sub = a[py:py + size, px:px + size]
        if sub.shape[0] < size or sub.shape[1] < size:
            continue
        c = float((sub > 0.5).mean())
        if cov_lo <= c <= cov_hi:
            return im[py:py + size, px:px + size].copy()
        if best is None or abs(c - (cov_lo + cov_hi) / 2) < best[0]:
            best = (abs(c - (cov_lo + cov_hi) / 2), im[py:py + size, px:px + size].copy())
    return best[1]


def to_cell(patch, elong, seed, gain=1.0):
    img = Image.fromarray((np.clip(patch, 0, 1) * 255).astype(np.uint8), "RGBA").resize((CELL, CELL), Image.LANCZOS)
    p = np.asarray(img).astype(np.float32) / 255.0
    m = blob_mask(CELL, elong, seed)
    a = np.clip((p[:, :, 3] - 0.2) / 0.5, 0, 1)
    # kenar yapraklı dağılsın: geçiş bandında önce koyu pikseller (yapraklar arası gölge) düşer
    lum = p[:, :, :3].mean(axis=2)
    lum = (lum - lum.min()) / max(1e-4, lum.max() - lum.min())
    hf = np.asarray(Image.fromarray((np.random.default_rng(seed + 99).random((CELL // 3, CELL // 3)) * 255).astype(np.uint8)).resize((CELL, CELL), Image.BILINEAR)).astype(np.float32) / 255.0
    keep = (lum * 0.7 + hf * 0.3) > (1.0 - m) * 1.05
    a = a * keep * np.clip(m * 4.0, 0, 1)
    p[:, :, 3] = a
    p[:, :, :3] = np.clip(p[:, :, :3] * gain, 0, 1)
    return p


def bleed(rgba, iters=12):
    """Saydam piksellere komşu renkleri yay (mipmap'te koyu hale olmasın)."""
    rgb = rgba[:, :, :3].copy()
    known = rgba[:, :, 3] > 0.3
    for _ in range(iters):
        acc = np.zeros_like(rgb)
        cnt = np.zeros(known.shape, np.float32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            k = np.roll(known, (dy, dx), (0, 1))
            acc += np.roll(rgb, (dy, dx), (0, 1)) * k[:, :, None]
            cnt += k
        fill = (~known) & (cnt > 0)
        rgb[fill] = acc[fill] / cnt[fill][:, None]
        known = known | fill
    rgb[~known] = rgb[known].mean(axis=0)
    out = rgba.copy()
    out[:, :, :3] = rgb
    return out


def atlas(root):
    olive = load(root, "olive")
    cyp = load(root, "cypress")
    bush = load(root, "bush")
    rows = []
    # zeytin: tacın üst-yan bölümleri (gövdeyi ve kalın dalları almamak için üst %55)
    h, w = olive.shape[:2]
    rows.append([to_cell(pick_patch(olive, (0, 0, w, int(h * 0.5)), 150, 0.45, 0.75), 1.0, 10 + i, 1.0) for i in range(4)])
    # servi: dar sütun; yoğun yaprak, dikine uzun küme
    h, w = cyp.shape[:2]
    rows.append([to_cell(pick_patch(cyp, (int(w * 0.18), int(h * 0.08), int(w * 0.82), int(h * 0.85)), 96, 0.6, 0.95), 1.25, 20 + i, 1.0) for i in range(4)])
    # çalı: üst kubbe
    h, w = bush.shape[:2]
    rows.append([to_cell(pick_patch(bush, (int(w * 0.05), 0, int(w * 0.95), int(h * 0.6)), 110, 0.55, 0.9), 1.0, 30 + i, 1.0) for i in range(4)])
    at = np.zeros((CELL * 3, CELL * 4, 4), np.float32)
    for r, cells in enumerate(rows):
        for c, cell in enumerate(cells):
            at[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL] = cell
    at = bleed(at)
    Image.fromarray((np.clip(at, 0, 1) * 255).astype(np.uint8), "RGBA").save(f"{root}/assets/textures/trees/leaves.png")


def smooth_noise(h, w, sy, sx, seed):
    r = np.random.default_rng(seed)
    g = r.random((h // sy + 2, w // sx + 2)).astype(np.float32)
    # döşenebilir olsun: son satır/sütun = ilk
    g[-1, :] = g[0, :]
    g[:, -1] = g[:, 0]
    img = Image.fromarray((g * 255).astype(np.uint8)).resize((w + sx * 2, h + sy * 2), Image.BICUBIC)
    a = np.asarray(img).astype(np.float32)[:h, :w] / 255.0
    return a


def bark(root):
    H, W = 512, 256
    n = np.zeros((H, W), np.float32)
    for (sy, sx, amp, sd) in ((64, 8, 0.45, 1), (24, 4, 0.3, 2), (8, 2, 0.15, 3), (4, 4, 0.1, 4)):
        n += amp * smooth_noise(H, W, sy, sx, sd)
    n /= 1.0
    # dikey çatlaklar: gürültünün dar vadileri
    crack = np.clip(1.0 - np.abs(n - 0.5) * 7.0, 0, 1)
    base = np.array([0.43, 0.40, 0.36], np.float32)  # zeytin kabuğu grisi
    dark = np.array([0.16, 0.13, 0.11], np.float32)
    col = base[None, None, :] * (0.75 + 0.5 * n[:, :, None])
    col = col * (1 - crack[:, :, None] * 0.85) + dark[None, None, :] * crack[:, :, None] * 0.85
    # yosun/liken lekeleri
    lich = np.clip((smooth_noise(H, W, 32, 32, 9) - 0.68) * 5.0, 0, 1)[:, :, None]
    col = col * (1 - lich * 0.35) + np.array([0.5, 0.52, 0.42])[None, None, :] * lich * 0.35
    Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8), "RGB").save(f"{root}/assets/textures/trees/bark.png")


if __name__ == "__main__":
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    atlas(root)
    bark(root)
    print("ok")
