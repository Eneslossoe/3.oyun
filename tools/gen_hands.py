#!/usr/bin/env python3
"""Birinci şahıs için organik el ve ön kol ağları.

FPHand'in eklem zinciri (parmak boğum uzunlukları, poz açıları, başparmak yönleri) aynen hesaplanır;
avuç, tenar/hipotenar kasları, parmak boğumları, eklem çıkıntıları, tırnaklar ve bilek tek bir
yumuşak birleşimli işaretli uzaklık alanında (SDF) toplanır, marching cubes ile tek parça yüzeye
çevrilir (parmaklar avuca kaynaşır, aralarındaki oluklar kalır). Normaller alanın eğiminden gelir;
köşe renkleri tırnak, eklem kızarıklığı, açık renk avuç içi ve damarları taşır.

Çıktı: assets/models/hands/<ad>.bin (float32: köşe sayısı, sonra her köşe için konum, normal, renk)
ve Godot'un ArrayMesh'e çevirmesi için tools/bake_hands.gd.

Kullanım: python3 tools/gen_hands.py
"""
import os
import struct

import numpy as np
from skimage import measure

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "models", "hands")

# fp_hand.gd ile aynı
FINGERS = [
    (0.027, (0.043, 0.026, 0.021), 0.0098, -0.088),
    (0.009, (0.047, 0.029, 0.022), 0.0103, -0.090),
    (-0.009, (0.044, 0.027, 0.021), 0.0097, -0.088),
    (-0.025, (0.035, 0.021, 0.018), 0.0087, -0.083),
]
POSES = {
    "grip": {"f": [[78, 88, 52], [82, 90, 55], [85, 92, 55], [88, 95, 58]],
             "td": [(-0.62, 0.05, -0.78), (-0.9, -0.2, -0.4), (-0.2, -0.85, -0.45), (-0.8, 0.1, -0.6)]},
    "fist": {"f": [[92, 104, 66], [94, 106, 66], [96, 106, 66], [98, 108, 68]],
             "td": [(-0.66, 0.0, -0.75), (-0.84, -0.24, -0.49), (-0.16, -0.85, -0.5), (-0.8, 0.1, -0.6)]},
    "handle": {"f": [[70, 85, 50], [74, 88, 52], [78, 90, 52], [82, 92, 55]],
               "td": [(-0.6, 0.08, -0.8), (-0.9, -0.15, -0.42), (-0.25, -0.82, -0.5), (-0.8, 0.1, -0.6)]},
    "open": {"f": [[14, 16, 8], [12, 15, 8], [14, 17, 9], [18, 20, 10]], "t": [30, 28, 8, 6]},
}
THUMB_BASE = np.array([-0.006, 0.03, -0.012])


def rx(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def ry(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def rz(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def euler_yxz(x, y, z):
    return ry(y) @ rx(x) @ rz(z)


def seg_basis(d, nail):
    z = -np.asarray(d, float)
    z /= np.linalg.norm(z)
    n = np.asarray(nail, float)
    x = n - z * n.dot(z)
    x /= np.linalg.norm(x)
    y = np.cross(z, x)
    return np.stack([x, y, z], axis=1)


FWD = np.array([0.0, 0.0, -1.0])


def skeleton(pose):
    """Sağ el uzayında eklemler: her parmak için [(baş, son, r0, r1, taban)], başparmak, tırnak yerleri."""
    p = POSES[pose]
    fingers = []
    nails = []
    knuckles = []
    for i, (yo, lens, r, kz) in enumerate(FINGERS):
        a = [np.radians(v) for v in p["f"][i]]
        B = ry(a[0])
        if pose == "open":
            B = ry(a[0]) @ rx(np.radians((1.5 - i) * 4.0))
        j = np.array([0.0, yo, kz])
        segs = []
        for k in range(3):
            if k > 0:
                B = B @ ry(a[k])
            e = j + B @ FWD * lens[k]
            r0 = r * (1.0 - k * 0.09)
            r1 = r * (1.0 - (k + 1) * 0.09) if k < 2 else r * 0.78
            segs.append((j.copy(), e.copy(), r0, r1, B.copy()))
            knuckles.append((j + B @ np.array([r0 * 0.55, 0, 0]), r0 * (0.95 if k == 0 else 0.62), k))
            if k == 2:
                # tırnak: uç boğumun sırtında, ucun biraz gerisinde
                nails.append((j + B @ np.array([r0 * 0.7, 0, -lens[k] * 0.62]), B @ np.array([1.0, 0, 0]), r0))
            j = e
        fingers.append(segs)
    # başparmak
    if "td" in p:
        td = p["td"]
        nail_dir = np.array(td[3], float)
        B0, B1, B2 = (seg_basis(td[k], nail_dir) for k in range(3))
    else:
        t = [np.radians(v) for v in p["t"]]
        B0 = euler_yxz(t[0], t[1], np.radians(-20.0))
        B1 = B0 @ ry(t[2])
        B2 = B1 @ ry(t[3])
    t0 = THUMB_BASE.copy()
    t1 = t0 + B0 @ FWD * 0.042
    t2 = t1 + B1 @ FWD * 0.032
    tip = t2 + B2 @ FWD * 0.027
    thumb = [(t0 + B0 @ FWD * 0.004, t1, 0.0145, 0.0125, B0), (t1, t2, 0.0122, 0.0114, B1), (t2, tip, 0.0114, 0.0092, B2)]
    nails.append((t2 + B2 @ np.array([0.0095, 0, -0.017]), B2 @ np.array([1.0, 0, 0]), 0.0115))
    knuckles.append((t1 + B1 @ np.array([0.006, 0, 0]), 0.008, 1))
    return fingers, thumb, nails, knuckles


# ---------------------------------------------------------------- SDF ilkelleri
def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b * (1 - h) + a * h - k * h * (1 - h)


def sd_round_cone(P, a, b, ra, rb):
    """İki uçta farklı yarıçaplı kapsül (yaklaşık; yarıçap farkı küçük)."""
    ba = b - a
    pa = P - a
    t = np.clip(pa @ ba / ba.dot(ba), 0.0, 1.0)
    q = pa - t[:, None] * ba
    return np.linalg.norm(q, axis=1) - (ra + (rb - ra) * t)


def sd_ellipsoid(P, c, rad, R=None):
    q = P - c
    if R is not None:
        q = q @ R  # dünya -> yerel
    k0 = np.linalg.norm(q / rad, axis=1)
    k1 = np.linalg.norm(q / (rad * rad), axis=1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


def sd_round_box(P, c, half, r):
    q = np.abs(P - c) - (half - r)
    return np.linalg.norm(np.maximum(q, 0.0), axis=1) + np.minimum(np.max(q, axis=1), 0.0) - r


def hand_sdf(P, pose):
    fingers, thumb, nails, knuckles = skeleton(pose)
    # avuç: yassı yuvarlak kutu, bilek tarafı kalın; sırtı hafif kubbeli
    palm = sd_round_box(P, np.array([0.0005, 0.002, -0.046]), np.array([0.0145, 0.04, 0.046]), 0.012)
    palm = smin(palm, sd_ellipsoid(P, np.array([0.004, 0.003, -0.05]), np.array([0.012, 0.036, 0.04])), 0.01)
    # tenar (başparmak kökü) ve hipotenar kası avuç içinde (-X)
    palm = smin(palm, sd_ellipsoid(P, np.array([-0.009, 0.02, -0.032]), np.array([0.013, 0.016, 0.026])), 0.008)
    palm = smin(palm, sd_ellipsoid(P, np.array([-0.009, -0.026, -0.04]), np.array([0.012, 0.014, 0.034])), 0.01)
    # bilek: yassı kapsül, ön kola doğru
    q = P.copy()
    q[:, 0] *= 1.22
    q[:, 1] *= 0.86
    palm = smin(palm, sd_round_cone(q, np.array([0.0, 0.0, 0.024]), np.array([0.0, 0.0, -0.012]), 0.0235, 0.026), 0.012)
    # eklem çıkıntıları (yumrukta belirgin)
    for c, r, k in knuckles:
        if k == 0:
            palm = smin(palm, np.linalg.norm(P - c, axis=1) - r, 0.006)
    parts = []
    for segs in fingers:
        f = None
        for k, (a, b, r0, r1, B) in enumerate(segs):
            # parmak kesiti hafif yassı: yerel X (sırt-avuç) ekseninde %10 ince
            d = sd_round_cone(P, a, b, r0, r1)
            f = d if f is None else smin(f, d, 0.004)
        for c, r, k in knuckles:
            pass
        # tırnak tabakası: hafif kabarık
        parts.append(smin(palm, f, 0.009))
    th = None
    for a, b, r0, r1, B in thumb:
        d = sd_round_cone(P, a, b, r0, r1)
        th = d if th is None else smin(th, d, 0.005)
    parts.append(smin(palm, th, 0.008))
    d = parts[0]
    for x in parts[1:]:
        d = np.minimum(d, x)
    # orta/uç eklem sırtında küçük çıkıntılar
    for c, r, k in knuckles:
        if k > 0:
            d = smin(d, np.linalg.norm(P - c, axis=1) - r, 0.004)
    return d, nails, knuckles


def forearm_sdf(P):
    """Ön kol (kol uzayı: dirsek z≈0, bilek z=-0.27; başparmak tarafı +Y, el sırtı +X)."""
    q = P.copy()
    q[:, 0] *= 1.25
    d = sd_round_cone(q, np.array([0.0, 0.0, 0.07]), np.array([0.0, 0.0, -0.262]), 0.043, 0.0245)
    # brakioradyalis + ekstansörler (üst-dış), fleksörler (avuç tarafı)
    d = smin(d, sd_ellipsoid(P, np.array([0.006, 0.017, -0.05]), np.array([0.027, 0.03, 0.105])), 0.02)
    d = smin(d, sd_ellipsoid(P, np.array([-0.013, -0.003, -0.06]), np.array([0.026, 0.033, 0.115])), 0.02)
    d = smin(d, sd_ellipsoid(P, np.array([0.014, -0.012, -0.07]), np.array([0.02, 0.022, 0.1])), 0.016)
    # dirsek kemiği ucu ve ulna sırtı
    d = smin(d, sd_round_cone(P, np.array([0.016, -0.024, 0.04]), np.array([0.009, -0.019, -0.24]), 0.009, 0.006), 0.012)
    # damarlar: el sırtından ön kolun üst yüzüne çıkan ince kabartılar
    veins = [
        [(0.0175, 0.004, -0.255), (0.021, 0.008, -0.2), (0.026, 0.014, -0.14), (0.031, 0.012, -0.08)],
        [(-0.018, 0.008, -0.25), (-0.022, 0.006, -0.19), (-0.028, 0.0, -0.12), (-0.033, -0.004, -0.05)],
        [(0.02, 0.006, -0.2), (0.019, -0.004, -0.15), (0.022, -0.012, -0.1)],
    ]
    vd = None
    for path in veins:
        for a, b in zip(path[:-1], path[1:]):
            x = sd_round_cone(P, np.array(a), np.array(b), 0.0021, 0.0021)
            vd = x if vd is None else np.minimum(vd, x)
    d = smin(d, vd, 0.004)
    return d, veins


# ---------------------------------------------------------------- ağ üretimi
def mesh_from_sdf(fn, lo, hi, step):
    nx, ny, nz = (np.ceil((hi - lo) / step).astype(int) + 1)
    xs = lo[0] + np.arange(nx) * step
    ys = lo[1] + np.arange(ny) * step
    zs = lo[2] + np.arange(nz) * step
    G = np.stack(np.meshgrid(xs, ys, zs, indexing="ij"), axis=-1).reshape(-1, 3)
    d = np.empty(len(G))
    for s in range(0, len(G), 400000):
        d[s:s + 400000] = fn(G[s:s + 400000])
    vol = d.reshape(nx, ny, nz)
    # kutunun kenarı hep "dışarı": yüzey kesilmez, kapalı kalır
    vol[0, :, :] = vol[-1, :, :] = step
    vol[:, 0, :] = vol[:, -1, :] = step
    vol[:, :, 0] = vol[:, :, -1] = step
    verts, faces, _, _ = measure.marching_cubes(vol, 0.0, spacing=(step, step, step))
    verts += lo
    return verts, faces


def taubin(v, f, it=8, lam=0.5, mu=-0.53):
    n = len(v)
    # komşuluk (kenar listesi)
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    e = np.concatenate([e, e[:, ::-1]])
    deg = np.bincount(e[:, 0], minlength=n).astype(float)
    for _ in range(it):
        for w in (lam, mu):
            acc = np.zeros_like(v)
            np.add.at(acc, e[:, 0], v[e[:, 1]])
            v = v + w * (acc / np.maximum(deg, 1)[:, None] - v)
    return v


def project(fn, v, it=2):
    """Düzeltmeden sonra köşeleri yüzeye geri yaklaştır (hacim kaybını önler)."""
    h = 0.0004
    for _ in range(it):
        d = fn(v)
        g = grad(fn, v, h)
        v = v - g * d[:, None]
    return v


def grad(fn, v, h=0.0004):
    g = np.zeros_like(v)
    for k in range(3):
        o = np.zeros(3)
        o[k] = h
        g[:, k] = (fn(v + o) - fn(v - o)) / (2 * h)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)


def write_bin(name, v, n, c, f):
    # üçgen listesi (indekssiz değil; indeksli): köşe sayısı, indeks sayısı, köşe verisi, indeksler
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".bin")
    with open(path, "wb") as fh:
        fh.write(struct.pack("<II", len(v), f.size))
        fh.write(np.ascontiguousarray(np.hstack([v, n, c]).astype("<f4")).tobytes())
        fh.write(np.ascontiguousarray(f.astype("<u4")).tobytes())
    print("  %-14s %6d köşe %6d üçgen" % (name, len(v), len(f)))


def finish(name, fn, v, f, colors_fn):
    v = taubin(v, f)
    v = project(fn, v)
    n = grad(fn, v)
    c = colors_fn(v, n)
    # Godot: ön yüz saat yönü -> marching cubes üçgen sırası dışa bakan normale göre ters çevrilir
    fn_ = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    if np.mean(np.sum(fn_ * n[f[:, 0]], axis=1)) > 0:
        f = f[:, [0, 2, 1]]
    write_bin(name + "_r", v, n, c, f)
    # sol el: X aynası, üçgen sırası ters
    vm = v * np.array([-1, 1, 1])
    nm = n * np.array([-1, 1, 1])
    write_bin(name + "_l", vm, nm, c, f[:, [0, 2, 1]])


def hand_colors(pose):
    _, nails, knuckles = hand_sdf(np.zeros((1, 3)), pose)

    def fn(v, n):
        c = np.ones((len(v), 3)) * 0.8
        # avuç içi ve parmak içleri açık ve hafif pembe
        palmness = np.clip(-n[:, 0] * 1.4 - 0.2, 0, 1)
        c = c * (1 - palmness[:, None]) + np.array([0.92, 0.8, 0.76]) * palmness[:, None]
        # eklemlerde kızarıklık / kırışıklık gölgesi
        for p, r, k in knuckles:
            w = np.clip(1.0 - np.linalg.norm(v - p, axis=1) / (r * 1.6), 0, 1) ** 2
            c = c * (1 - w[:, None] * 0.25) + np.array([0.82, 0.6, 0.55]) * w[:, None] * 0.25
        # tırnaklar: sırt yüzde, yarı saydam pembe-beyaz, uçta beyaz kenar
        for p, nd, r in nails:
            dist = np.linalg.norm(v - p, axis=1)
            facing = np.clip(n @ nd, 0, 1)
            w = np.clip(1.0 - dist / (r * 0.95), 0, 1) * np.clip(facing * 2.0 - 0.6, 0, 1)
            w = np.clip(w * 2.2, 0, 1)
            c = c * (1 - w[:, None]) + np.array([0.96, 0.8, 0.76]) * w[:, None]
        return np.clip(c, 0, 1)
    return fn


def forearm_colors(veins):
    def fn(v, n):
        c = np.ones((len(v), 3)) * 0.8
        inner = np.clip(-n[:, 0] * 1.3 - 0.1, 0, 1)
        c = c * (1 - inner[:, None] * 0.6) + np.array([0.88, 0.76, 0.7]) * inner[:, None] * 0.6
        for path in veins:
            for a, b in zip(path[:-1], path[1:]):
                a = np.array(a)
                b = np.array(b)
                ba = b - a
                t = np.clip((v - a) @ ba / ba.dot(ba), 0, 1)
                dist = np.linalg.norm(v - (a + t[:, None] * ba), axis=1)
                w = np.clip(1.0 - dist / 0.0055, 0, 1) * 0.35
                c = c * (1 - w[:, None]) + np.array([0.55, 0.58, 0.62]) * w[:, None]
        return np.clip(c, 0, 1)
    return fn


def main():
    print("eller")
    for pose in POSES:
        fn = lambda P, pose=pose: hand_sdf(P, pose)[0]
        lo = np.array([-0.066, -0.066, -0.21])
        hi = np.array([0.066, 0.086, 0.095])
        v, f = mesh_from_sdf(fn, lo, hi, 0.0027)
        finish("hand_" + pose, fn, v, f, hand_colors(pose))
    print("ön kol")
    fn = lambda P: forearm_sdf(P)[0]
    _, veins = forearm_sdf(np.zeros((1, 3)))
    v, f = mesh_from_sdf(fn, np.array([-0.07, -0.07, -0.29]), np.array([0.07, 0.07, 0.13]), 0.0036)
    # dirsek ucu kamerada görünmez: arkadaki yarıyı at (z > 0.09)
    keep = np.all(v[f][:, :, 2] < 0.09, axis=1)
    f = f[keep]
    finish("forearm", fn, v, f, forearm_colors(veins))


if __name__ == "__main__":
    main()
