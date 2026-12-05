#!/usr/bin/env python3
"""Yeni ağaç türlerinin dokuları (tamamen prosedürel, fotoğrafsız).

leaves2.png (1024x1024, 4 sütun x 4 satır, 256 px hücre): her hücre kameraya dönük bir yaprak
öbeği kartı. Satırlar:
  0: kızılçam (Pinus brutia): uzun, açık yeşil iğne püskülleri
  1: fıstıkçamı (Pinus pinea): kısa, koyu, sık iğne püskülleri
  2: meşe: küçük, loblu koyu yeşil yapraklar
  3: zakkum: mızrak yapraklar + pembe çiçek kümeleri
bark_pine.png (256x512): kızılçam kabuğu: kırmızımsı kahve plakalar, koyu derin yarıklar.
bark_plane.png (256x512): çınar kabuğu: krem/zeytin/gri yamalar (soyulan kabuk).

Çizim 4 kat büyük tuvalde yapılıp küçültülür (kenar yumuşatma); saydam piksellere komşu renk
yayılır (mipmap'te koyu hale olmasın).

Kullanım: python3 -I tools/gen_flora.py <proje_kökü>
"""
import math
import sys

import numpy as np
from PIL import Image, ImageDraw

CELL = 256
SS = 4
S = CELL * SS


def rot(v, a):
    c, s = math.cos(a), math.sin(a)
    return np.array([v[0] * c - v[1] * s, v[0] * s + v[1] * c])


def col8(c, a=1.0):
    return tuple(int(max(0, min(1, x)) * 255) for x in c) + (int(a * 255),)


def blob_points(r, n, cx, cy, rx, ry, power=1.0):
    """Elips içinde rastgele noktalar; power=1 düzgün, >1 merkeze yığılır."""
    out = []
    while len(out) < n:
        x, y = r.uniform(-1, 1), r.uniform(-1, 1)
        d = x * x + y * y
        if d > 1.0 or d <= 0.0:
            continue
        k = d ** (power * 0.5) / math.sqrt(d)
        out.append((cx + x * rx * k, cy + y * ry * k))
    return out


def draw_twigs(d, r, base, tips, col, w0):
    """Tabandan her uca hafif kıvrık ince dal."""
    for t in tips:
        p0 = np.array(base, float)
        p1 = np.array(t, float)
        mid = (p0 + p1) * 0.5 + rot(p1 - p0, math.pi / 2) * r.uniform(-0.12, 0.12)
        pts = []
        for i in range(9):
            u = i / 8.0
            q = (1 - u) ** 2 * p0 + 2 * (1 - u) * u * mid + u * u * p1
            pts.append(tuple(q))
        for i in range(8):
            w = int(max(2, w0 * (1.0 - i / 9.0)))
            d.line([pts[i], pts[i + 1]], fill=col8(col), width=w)


def needle_cell(seed, long_needles):
    """Dal ucu yastığı: ana dal + kısa sürgünler, sık iğne püskülleri (alt/iç koyu, üst açık)."""
    r = np.random.default_rng(seed)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if long_needles:  # kızılçam: daha açık, sarımsı yeşil, uzun iğne; biraz seyrek
        n_tufts, L, nn, spread = int(r.integers(26, 32)), 0.1, (42, 56), 1.05
        dark, light = np.array([0.1, 0.17, 0.06]), np.array([0.38, 0.5, 0.2])
        rx, ry = 0.36, 0.27
    else:  # fıstıkçamı: koyu, sık, kısa
        n_tufts, L, nn, spread = int(r.integers(30, 36)), 0.085, (40, 55), 1.2
        dark, light = np.array([0.07, 0.13, 0.05]), np.array([0.3, 0.42, 0.17])
        rx, ry = 0.37, 0.26
    cx, cy = S * 0.5, S * 0.46
    tufts = blob_points(r, n_tufts, cx, cy, S * rx, S * ry, 1.0)
    # ana dal: alttan merkeze; her püskül ana dala en yakın noktadan kısa sürgünle bağlanır
    b0 = np.array([cx + r.uniform(-S * 0.08, S * 0.08), S * 0.98])
    b1 = np.array([cx + r.uniform(-S * 0.12, S * 0.12), cy + S * 0.05])
    d.line([tuple(b0), tuple(b1)], fill=col8((0.27, 0.18, 0.12)), width=16)
    for (tx, ty) in tufts:
        t = np.array([tx, ty])
        u = np.clip(np.dot(t - b0, b1 - b0) / np.dot(b1 - b0, b1 - b0), 0.3, 1.0)
        q = b0 + (b1 - b0) * u
        d.line([tuple(q), (tx, ty)], fill=col8((0.3, 0.2, 0.13)), width=7)
    # alttakiler ve arkadakiler önce (koyu), üsttekiler sonra (açık)
    order = sorted(range(len(tufts)), key=lambda i: -tufts[i][1] + r.normal(0, S * 0.06))
    for rank, i in enumerate(order):
        tx, ty = tufts[i]
        out = np.array([tx - cx, ty - cy])
        nrm = np.linalg.norm(out)
        out = out / nrm if nrm > 1 else np.array([0.0, -1.0])
        up = out + np.array([0.0, -0.9])
        up = up / np.linalg.norm(up)
        depth = rank / max(1, len(order) - 1)
        needles = []
        for k in range(int(r.integers(*nn))):
            a = r.normal(0.0, spread)
            dv = rot(up, a)
            ln = S * L * r.uniform(0.5, 1.0)
            bend = r.uniform(-0.3, 0.3)
            t = np.clip(0.12 + 0.6 * depth + 0.22 * (-dv[1]) + r.normal(0, 0.1), 0, 1)
            needles.append((t, dv, ln, bend))
        needles.sort(key=lambda q: q[0])
        for t, dv, ln, bend in needles:
            c = (dark * (1 - t) + light * t) * r.uniform(0.9, 1.08)
            p0 = np.array([tx, ty])
            p1 = p0 + dv * ln * 0.5 + rot(dv, math.pi / 2) * ln * bend * 0.15
            p2 = p0 + rot(dv, bend * 0.3) * ln
            d.line([tuple(p0), tuple(p1), tuple(p2)], fill=col8(c), width=int(r.integers(4, 6)))
    return img


def leaf_poly(kind, r, length):
    pts = []
    n = 36
    for i in range(n):
        th = 2 * math.pi * i / n
        x = math.cos(th)
        y = math.sin(th)
        if kind == "oak":
            # loblu oval: kenarda 4-5 yuvarlak çıkıntı
            lob = 1.0 + 0.16 * abs(math.sin(4.5 * th))
            px, py = x * 0.5 * length * lob, y * 0.24 * length * lob
        else:  # zakkum: dar mızrak
            px, py = x * 0.5 * length, y * 0.085 * length * (1.0 - 0.35 * x)
        pts.append((px, py))
    return pts


def leaf_cell(seed, kind):
    r = np.random.default_rng(seed)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = S * 0.5, S * 0.47
    if kind == "oak":
        n_leaves, length = int(r.integers(120, 150)), S * 0.085
        dark, light = np.array([0.1, 0.17, 0.06]), np.array([0.32, 0.43, 0.15])
        rx, ry = 0.36, 0.33
    else:
        n_leaves, length = int(r.integers(70, 90)), S * 0.15
        dark, light = np.array([0.1, 0.19, 0.08]), np.array([0.3, 0.45, 0.2])
        rx, ry = 0.34, 0.31
    tips = blob_points(r, 7, cx, cy, S * rx * 0.75, S * ry * 0.75, 1.0)
    base = (cx + r.uniform(-S * 0.04, S * 0.04), S * 0.97)
    draw_twigs(d, r, base, tips, (0.28, 0.21, 0.15), 12)
    leaves = []
    for (lx, ly) in blob_points(r, n_leaves, cx, cy, S * rx, S * ry, 0.85):
        out = np.array([lx - cx, ly - cy])
        ang = math.atan2(out[1], out[0]) + r.normal(0, 0.9)
        depth = r.random()
        t = np.clip(0.2 + 0.55 * depth + 0.3 * (cy - ly) / (S * ry) * 0.5 + r.normal(0, 0.1), 0, 1)
        leaves.append((t, lx, ly, ang, length * r.uniform(0.7, 1.15)))
    leaves.sort(key=lambda q: q[0])
    for t, lx, ly, ang, ln in leaves:
        c = (dark * (1 - t) + light * t) * r.uniform(0.9, 1.08)
        poly = [tuple(np.array([lx, ly]) + rot(np.array(p), ang)) for p in leaf_poly(kind, r, ln)]
        d.polygon(poly, fill=col8(c))
        # orta damar
        a = np.array([lx, ly]) + rot(np.array([-0.45 * ln, 0]), ang)
        b = np.array([lx, ly]) + rot(np.array([0.45 * ln, 0]), ang)
        d.line([tuple(a), tuple(b)], fill=col8(c * 0.72), width=3)
    if kind == "oleander":
        # uçlarda pembe çiçek kümeleri (beş taçyapraklı)
        for (fx, fy) in blob_points(r, int(r.integers(5, 8)), cx, cy - S * 0.06, S * rx * 0.85, S * ry * 0.7, 0.7):
            for k in range(int(r.integers(4, 8))):
                px = fx + r.normal(0, S * 0.022)
                py = fy + r.normal(0, S * 0.018)
                pc = np.array([0.93, 0.47, 0.6]) * r.uniform(0.85, 1.05)
                rr = S * r.uniform(0.012, 0.017)
                for p in range(5):
                    a = 2 * math.pi * p / 5 + r.uniform(0, 1)
                    qx, qy = px + math.cos(a) * rr * 0.9, py + math.sin(a) * rr * 0.9
                    d.ellipse([qx - rr * 0.7, qy - rr * 0.7, qx + rr * 0.7, qy + rr * 0.7], fill=col8(pc))
                d.ellipse([px - rr * 0.35, py - rr * 0.35, px + rr * 0.35, py + rr * 0.35], fill=col8((0.98, 0.85, 0.7)))
    return img


def bleed(rgba, iters=16):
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
    if known.any():
        rgb[~known] = rgb[known].mean(axis=0)
    out = rgba.copy()
    out[:, :, :3] = rgb
    return out


def shrink(img):
    a = np.asarray(img).astype(np.float32) / 255.0
    # önceden çarpılmış alfa ile küçült (kenarda siyah hale olmasın)
    pm = a.copy()
    pm[:, :, :3] *= pm[:, :, 3:4]
    sm = np.asarray(Image.fromarray((pm * 255).astype(np.uint8), "RGBA").resize((CELL, CELL), Image.LANCZOS)).astype(np.float32) / 255.0
    al = sm[:, :, 3:4]
    rgb = np.where(al > 1e-3, sm[:, :, :3] / np.maximum(al, 1e-3), 0)
    out = np.concatenate([np.clip(rgb, 0, 1), np.clip((al - 0.06) / 0.6, 0, 1)], axis=2)
    return out


def atlas(root):
    rows = [
        [needle_cell(100 + i, True) for i in range(4)],
        [needle_cell(200 + i, False) for i in range(4)],
        [leaf_cell(300 + i, "oak") for i in range(4)],
        [leaf_cell(400 + i, "oleander") for i in range(4)],
    ]
    at = np.zeros((CELL * 4, CELL * 4, 4), np.float32)
    for ri, cells in enumerate(rows):
        for ci, cell in enumerate(cells):
            at[ri * CELL:(ri + 1) * CELL, ci * CELL:(ci + 1) * CELL] = shrink(cell)
    at = bleed(at)
    Image.fromarray((np.clip(at, 0, 1) * 255).astype(np.uint8), "RGBA").save(f"{root}/assets/textures/trees/leaves2.png")


def smooth_noise(h, w, sy, sx, seed):
    r = np.random.default_rng(seed)
    g = r.random((h // sy + 2, w // sx + 2)).astype(np.float32)
    g[-1, :] = g[0, :]
    g[:, -1] = g[:, 0]
    img = Image.fromarray((g * 255).astype(np.uint8)).resize((w + sx * 2, h + sy * 2), Image.BICUBIC)
    return np.asarray(img).astype(np.float32)[:h, :w] / 255.0


def voronoi(h, w, n, sy, seed):
    """Döşenebilir, dikine uzamış Voronoi: (en yakın mesafe, ikinci - birinci, hücre no)."""
    r = np.random.default_rng(seed)
    px = r.uniform(0, w, n)
    py = r.uniform(0, h, n)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    d1 = np.full((h, w), 1e9, np.float32)
    d2 = np.full((h, w), 1e9, np.float32)
    idx = np.zeros((h, w), np.int32)
    for i in range(n):
        for ox in (-w, 0, w):
            for oy in (-h, 0, h):
                dx = x - (px[i] + ox)
                dy = (y - (py[i] + oy)) / sy
                dd = np.sqrt(dx * dx + dy * dy)
                closer = dd < d1
                d2 = np.where(closer, d1, np.minimum(d2, dd))
                idx = np.where(closer, i, idx)
                d1 = np.where(closer, dd, d1)
    return d1, d2 - d1, idx


def bark_pine(root):
    H, W = 512, 256
    _, edge, idx = voronoi(H, W, 150, 3.4, 7)
    edge = edge + (smooth_noise(H, W, 6, 3, 11) - 0.5) * 3.0
    r = np.random.default_rng(8)
    tone = r.uniform(0.75, 1.15, 150)[idx]
    orange = r.uniform(0.0, 1.0, 150)[idx]
    n = smooth_noise(H, W, 16, 8, 3) * 0.6 + smooth_noise(H, W, 4, 4, 4) * 0.4
    plate = np.array([0.42, 0.29, 0.22])[None, None, :] * (tone[:, :, None] * (0.8 + 0.4 * n[:, :, None]))
    plate = plate * (1 - orange[:, :, None] * 0.3) + np.array([0.62, 0.38, 0.24])[None, None, :] * orange[:, :, None] * 0.3
    crack = np.clip(1.0 - edge / 3.2, 0, 1) ** 1.2
    dark = np.array([0.1, 0.07, 0.05])
    col = plate * (1 - crack[:, :, None]) + dark[None, None, :] * crack[:, :, None]
    # plaka kenarlarında hafif gri, soyulmuş pul
    lich = np.clip((smooth_noise(H, W, 32, 32, 9) - 0.7) * 4.0, 0, 1)[:, :, None]
    col = col * (1 - lich * 0.25) + np.array([0.5, 0.48, 0.44])[None, None, :] * lich * 0.25
    Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8), "RGB").save(f"{root}/assets/textures/trees/bark_pine.png")


def bark_plane(root):
    H, W = 512, 256
    _, edge, idx = voronoi(H, W, 90, 1.5, 17)
    edge = edge + (smooth_noise(H, W, 5, 5, 12) - 0.5) * 3.0
    r = np.random.default_rng(18)
    pal = np.array([[0.78, 0.74, 0.6], [0.55, 0.56, 0.42], [0.62, 0.58, 0.5], [0.42, 0.4, 0.33], [0.7, 0.68, 0.55]])
    pick = r.integers(0, len(pal), 90)[idx]
    col = pal[pick] * (0.92 + 0.12 * smooth_noise(H, W, 8, 8, 5)[:, :, None])
    rim = np.clip(1.0 - edge / 2.0, 0, 1)[:, :, None]
    col = col * (1 - rim * 0.25)
    Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8), "RGB").save(f"{root}/assets/textures/trees/bark_plane.png")


if __name__ == "__main__":
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    atlas(root)
    bark_pine(root)
    bark_plane(root)
    print("ok")
