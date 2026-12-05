#!/usr/bin/env python3
"""Darbe efektleri için dokular (kan lekeleri, yumuşak nokta, toz bulutu, ekran kanı, gürültü).

Kullanım: python3 tools/gen_fx_textures.py
Çıktı: assets/textures/fx/*.png
"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures", "fx")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(155)


def value_noise(n, cells, seed):
    """Döşenebilir değer gürültüsü (0..1)."""
    r = np.random.default_rng(seed)
    g = r.random((cells, cells))
    # bikübik büyütme + döşenebilirlik için sar
    g = np.pad(g, 2, mode="wrap")
    z = ndimage.zoom(g, (n + 4 * n / cells) / g.shape[0], order=3, mode="grid-wrap")
    off = int(2 * n / cells)
    z = z[off:off + n, off:off + n]
    z = (z - z.min()) / (z.max() - z.min() + 1e-9)
    return z


def fbm(n, seed, octaves=5):
    acc = np.zeros((n, n))
    amp = 1.0
    tot = 0.0
    for o in range(octaves):
        acc += value_noise(n, 4 * 2 ** o, seed + o) * amp
        tot += amp
        amp *= 0.5
    return acc / tot


def save_rgba(name, rgb, a):
    rgb = np.clip(rgb, 0, 1)
    a = np.clip(a, 0, 1)
    img = np.dstack([rgb, a[..., None]]) if rgb.ndim == 3 else np.dstack([rgb, rgb, rgb, a])
    Image.fromarray((img * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, name))
    print("yazıldı", name)


def blood_color(n, seed):
    """Koyu, ıslak kan rengi: kenarlar daha açık, ortası koyu ve hafif değişken."""
    v = fbm(n, seed, 4)
    base = np.array([0.36, 0.02, 0.02])
    dark = np.array([0.16, 0.0, 0.005])
    t = np.clip(v * 1.3 - 0.15, 0, 1)[..., None]
    return base * (1 - t) + dark * t


def blood_splat(name, seed, streak=1.0):
    """Yere düşmüş kan: düzensiz ana leke + uçuşan damlalar ve sıçrama izleri (+X yönünde)."""
    n = 256
    r = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:n, 0:n] / n - 0.5
    field = np.zeros((n, n))
    # ana leke: birkaç üst üste binen yumuşak daire
    for _ in range(r.integers(4, 7)):
        cx, cy = r.normal(-0.06, 0.06), r.normal(0, 0.05)
        rad = r.uniform(0.08, 0.16)
        d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
        field = np.maximum(field, np.clip(1 - d / rad, 0, 1))
    # kenarı gürültüyle boz
    edge = fbm(n, seed + 7, 5)
    field = field + (edge - 0.5) * 0.55
    mask = np.clip((field - 0.18) * 9, 0, 1)
    # uçuşan damlalar: +X yönünde yayılan, uzadıkça küçülen
    for _ in range(int(r.integers(14, 26) * streak)):
        ang = r.normal(0, 0.55)
        dist = r.uniform(0.12, 0.44)
        cx, cy = np.cos(ang) * dist - 0.05, np.sin(ang) * dist
        rad = r.uniform(0.006, 0.022) * (1.2 - dist)
        # damla hafifçe uçuş yönünde uzar
        ex = (xx - cx) * np.cos(ang) + (yy - cy) * np.sin(ang)
        ey = -(xx - cx) * np.sin(ang) + (yy - cy) * np.cos(ang)
        d = np.sqrt((ex / 1.8) ** 2 + ey ** 2)
        mask = np.maximum(mask, np.clip((1 - d / rad) * 4, 0, 1))
    # birkaç ince sıçrama çizgisi
    for _ in range(int(r.integers(3, 6) * streak)):
        ang = r.normal(0, 0.4)
        length = r.uniform(0.12, 0.3)
        w = r.uniform(0.004, 0.009)
        ex = (xx + 0.04) * np.cos(ang) + yy * np.sin(ang)
        ey = -(xx + 0.04) * np.sin(ang) + yy * np.cos(ang)
        line = np.clip(1 - np.abs(ey) / w, 0, 1) * ((ex > 0.08) & (ex < 0.08 + length))
        taper = np.clip(1 - (ex - 0.08) / length, 0, 1)
        mask = np.maximum(mask, line * taper * 1.2)
    mask = ndimage.gaussian_filter(np.clip(mask, 0, 1), 0.7)
    # kenara doğru incelen, ortası dolgun alfa (ıslak kan)
    a = np.clip(mask * 1.1, 0, 1) * 0.92
    rgb = blood_color(n, seed + 3)
    # kuruyan kenar: kenarda biraz daha kahverengi
    edge_t = np.clip(1 - mask * 1.5, 0, 1)[..., None]
    rgb = rgb * (1 - edge_t * 0.4) + np.array([0.22, 0.05, 0.03]) * edge_t * 0.4
    save_rgba(name, rgb, a)


def soft_dot():
    n = 64
    yy, xx = np.mgrid[0:n, 0:n] / (n - 1) - 0.5
    d = np.sqrt(xx ** 2 + yy ** 2) * 2
    a = np.clip(1 - d, 0, 1) ** 2
    save_rgba("soft_dot.png", np.ones((n, n)), a)


def dust_puff():
    n = 128
    yy, xx = np.mgrid[0:n, 0:n] / (n - 1) - 0.5
    d = np.sqrt(xx ** 2 + yy ** 2) * 2
    v = fbm(n, 31, 5)
    a = np.clip(1 - d, 0, 1) ** 1.5 * np.clip(v * 1.6 - 0.2, 0, 1)
    a = ndimage.gaussian_filter(a, 1.2)
    a = a / a.max()
    save_rgba("dust.png", np.ones((n, n)) * (0.85 + 0.15 * v), a)


def noise_tex():
    n = 128
    v = fbm(n, 77, 5)
    Image.fromarray((v * 255).astype(np.uint8), "L").save(os.path.join(OUT, "noise.png"))
    print("yazıldı noise.png")


def blood_screen():
    """Ağır darbe alınca ekran kenarlarına sıçrayan kan (ortası boş): düzensiz lekeler, akıntılar,
    içe doğru uzanan sıçrama izleri."""
    w, h = 640, 360
    r = np.random.default_rng(9)
    yy, xx = np.mgrid[0:h, 0:w]
    u = xx / w - 0.5
    v = (yy / h - 0.5) * (h / w)
    warp = ndimage.zoom(fbm(128, 21, 5), (h / 128, w / 128), order=1)[:h, :w]
    warp2 = ndimage.zoom(fbm(128, 22, 5), (h / 128, w / 128), order=1)[:h, :w]
    uw = u + (warp - 0.5) * 0.03
    vw = v + (warp2 - 0.5) * 0.03
    mask = np.zeros((h, w))

    def edge_point():
        side = r.integers(0, 4)
        if side == 0:
            return r.uniform(-0.5, 0.5), -0.281 + r.uniform(0.0, 0.05), np.array([0, 1.0])
        if side == 1:
            return r.uniform(-0.5, 0.5), 0.281 - r.uniform(0.0, 0.05), np.array([0, -1.0])
        if side == 2:
            return -0.5 + r.uniform(0.0, 0.08), r.uniform(-0.28, 0.28), np.array([1.0, 0])
        return 0.5 - r.uniform(0.0, 0.08), r.uniform(-0.28, 0.28), np.array([-1.0, 0])

    # büyük düzensiz lekeler
    for _ in range(26):
        cx, cy, inward = edge_point()
        rad = r.uniform(0.02, 0.06)
        ax = r.uniform(0.6, 1.6)
        d = np.sqrt(((uw - cx) / ax) ** 2 + ((vw - cy) * ax) ** 2)
        mask = np.maximum(mask, np.clip((1 - d / rad) * 2.5, 0, 1))
        # içe doğru sıçrama izleri
        for _ in range(r.integers(2, 6)):
            ang = np.arctan2(inward[1], inward[0]) + r.normal(0, 0.5)
            dist = r.uniform(rad, rad + 0.09)
            px, py = cx + np.cos(ang) * dist, cy + np.sin(ang) * dist
            pr = r.uniform(0.003, 0.012)
            ex = (u - px) * np.cos(ang) + (v - py) * np.sin(ang)
            ey = -(u - px) * np.sin(ang) + (v - py) * np.cos(ang)
            dd = np.sqrt((ex / 2.2) ** 2 + ey ** 2)
            mask = np.maximum(mask, np.clip((1 - dd / pr) * 3, 0, 1))
        # aşağı akan iz
        if r.random() < 0.5:
            length = r.uniform(0.03, 0.14)
            wdt = rad * r.uniform(0.15, 0.3)
            wob = (warp - 0.5) * 0.01
            run = np.clip(1 - np.abs(u - cx + wob) / wdt, 0, 1) * ((v > cy) & (v < cy + length))
            mask = np.maximum(mask, run * np.clip(1.15 - (v - cy) / length, 0, 1))
    # kenar boyunca ince kan perdesi
    edge = np.clip((np.maximum(np.abs(u) / 0.5, np.abs(v) / 0.28) - 0.7) * 2.6, 0, 1)
    mask = np.maximum(mask, edge * np.clip(warp * 1.6 - 0.35, 0, 1) * 0.8)
    mask = ndimage.gaussian_filter(np.clip(mask, 0, 1), 0.7)
    rgb = np.dstack([0.30 - warp * 0.14, 0.008 + warp * 0.008, 0.01 + warp2 * 0.008])
    # kenarlar koyu ve dolgun, içe doğru incelen
    save_rgba("blood_screen.png", rgb, np.clip(mask * 1.15, 0, 1) * 0.96)


if __name__ == "__main__":
    for i, (s, k) in enumerate([(101, 1.0), (202, 1.4), (303, 0.7), (404, 1.1)]):
        blood_splat("blood_splat_%d.png" % (i + 1), s, k)
    soft_dot()
    dust_puff()
    noise_tex()
    blood_screen()
