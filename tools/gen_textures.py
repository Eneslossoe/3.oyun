#!/usr/bin/env python3
"""Döşenebilir (tileable) prosedürel dokular üretir: kum, taş blok, mermer, sıva, ahşap, kiremit, toprak."""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "textures")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(42)
N = 512


def fnoise(n, beta=2.0, seed=None):
    """Periyodik (döşenebilir) 1/f^beta gürültüsü, 0..1."""
    r = np.random.default_rng(seed)
    w = r.normal(size=(n, n)) + 1j * r.normal(size=(n, n))
    fx = np.fft.fftfreq(n)[:, None]
    fy = np.fft.fftfreq(n)[None, :]
    f = np.sqrt(fx ** 2 + fy ** 2)
    f[0, 0] = 1
    amp = 1.0 / f ** (beta / 2)
    amp[0, 0] = 0
    img = np.real(np.fft.ifft2(w * amp))
    img -= img.min()
    img /= img.max()
    return img


def colorize(v, c0, c1):
    c0 = np.array(c0, float)
    c1 = np.array(c1, float)
    return c0[None, None, :] * (1 - v[..., None]) + c1[None, None, :] * v[..., None]


def save(name, arr):
    arr = np.clip(arr, 0, 255).astype(np.uint8)
    Image.fromarray(arr).save(os.path.join(OUT, name))


def normal_from_height(h, strength=2.0):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    nz = np.ones_like(h)
    l = np.sqrt(gx ** 2 + gy ** 2 + nz ** 2)
    n = np.stack([-gx / l, gy / l, nz / l], -1)
    return (n * 0.5 + 0.5) * 255


def blocks(n, rows, cols, mortar=0.035, jitter=0.25, seed=1):
    """Taş blok deseni: (mask, block_id) döndürür."""
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:n, 0:n] / n
    row = np.floor(y * rows).astype(int)
    offs = (row % 2) * 0.5 / cols
    xs = (x + offs) % 1.0
    col = np.floor(xs * cols).astype(int)
    fy = (y * rows) % 1.0
    fx = (xs * cols) % 1.0
    m = np.minimum(np.minimum(fx, 1 - fx) * (n / cols), np.minimum(fy, 1 - fy) * (n / rows))
    mask = np.clip(m / (mortar * n / max(rows, cols) * 3), 0, 1)
    bid = row * cols + col
    vals = r.random(rows * cols + cols + 2)
    return mask, vals[bid % len(vals)]


# --- Kum (arena ve avlu) ---
v = fnoise(N, 1.6, 1) * 0.6 + fnoise(N, 0.6, 2) * 0.4
sand = colorize(v, (176, 146, 102), (222, 196, 150))
sand += (rng.random((N, N, 1)) - 0.5) * 22
save("sand.png", sand)
save("sand_n.png", normal_from_height(fnoise(N, 1.0, 3), 1.5))

# --- Toprak/çakıl ---
v = fnoise(N, 1.8, 4)
dirt = colorize(v, (120, 96, 66), (165, 136, 96)) + (rng.random((N, N, 1)) - 0.5) * 30
save("dirt.png", dirt)

# --- Kumtaşı blok duvar ---
mask, bid = blocks(N, 8, 4, seed=5)
grain = fnoise(N, 1.4, 6)
base = colorize(grain, (170, 140, 98), (214, 184, 136))
base *= (0.85 + 0.3 * bid)[..., None]
mortar = np.array([140, 122, 96], float)
wall = base * mask[..., None] + mortar * (1 - mask[..., None])
wall += (rng.random((N, N, 1)) - 0.5) * 16
save("sandstone.png", wall)
save("sandstone_n.png", normal_from_height(mask * 0.6 + grain * 0.3, 3.0))

# --- Mermer döşeme (agora) ---
mask, bid = blocks(N, 4, 4, mortar=0.02, seed=7)
veins = np.abs(np.sin((fnoise(N, 2.2, 8) * 14.0)))
veins = 1 - np.clip(veins * 4, 0, 1) * 0.25
m = colorize(fnoise(N, 1.2, 9), (205, 200, 188), (238, 234, 224)) * veins[..., None]
m *= (0.9 + 0.12 * bid)[..., None]
floor = m * mask[..., None] + np.array([120, 112, 100.0]) * (1 - mask[..., None])
save("marble_floor.png", floor)
save("marble_floor_n.png", normal_from_height(mask * 0.5, 2.0))

# --- Beyaz mermer (sütun/heykel kaidesi) ---
mar = colorize(fnoise(N, 1.0, 10), (220, 214, 204), (246, 242, 236)) * veins[..., None]
save("marble.png", mar)

# --- Kireç sıva (beyaz badanalı) ---
v = fnoise(N, 1.3, 11)
pl = colorize(v, (214, 204, 186), (240, 234, 222))
stains = fnoise(N, 2.5, 12)
pl *= (0.92 + 0.08 * stains)[..., None]
save("plaster.png", pl)

# --- Ahşap ---
y, x = np.mgrid[0:N, 0:N] / N
rings = np.sin((x * 24 + fnoise(N, 2.0, 13) * 3.0) * np.pi * 2) * 0.5 + 0.5
wood = colorize(rings * 0.6 + fnoise(N, 1.0, 14) * 0.4, (92, 62, 38), (146, 104, 66))
planks = (np.floor(y * 6) % 2) * 0.08
wood *= (0.95 - planks)[..., None]
save("wood.png", wood)

# --- Kiremit çatı ---
rows = 10
fy = (y * rows) % 1.0
cols = 12
fx = ((x + (np.floor(y * rows) % 2) * 0.5 / cols) * cols) % 1.0
curve = np.sin(fx * np.pi)
shade = 0.55 + 0.45 * curve * (0.6 + 0.4 * fy)
tile = colorize(fnoise(N, 1.5, 15), (150, 66, 40), (196, 98, 60)) * shade[..., None]
save("roof_tiles.png", tile)

# --- Kaldırım taşı (kasaba yolları) ---
mask, bid = blocks(N, 10, 7, mortar=0.05, seed=16)
cob = colorize(fnoise(N, 1.6, 17), (130, 122, 110), (176, 168, 150)) * (0.8 + 0.3 * bid)[..., None]
cobble = cob * mask[..., None] + np.array([90, 80, 66.0]) * (1 - mask[..., None])
save("cobble.png", cobble)
save("cobble_n.png", normal_from_height(mask * 0.7, 3.0))

# --- Kumaş (bayrak/tente) kırmızı ---
cl = colorize(fnoise(N, 1.0, 18), (140, 20, 20), (180, 36, 30))
cl *= (0.95 + 0.05 * np.sin(x * N * 0.8))[..., None]
save("cloth_red.png", cl)

# --- Çimen/kuru ot ---
g = colorize(fnoise(N, 1.4, 19), (106, 110, 58), (160, 150, 86)) + (rng.random((N, N, 1)) - 0.5) * 40
save("dry_grass.png", g)
print("textures ok")
