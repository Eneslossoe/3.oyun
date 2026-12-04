#!/usr/bin/env python3
"""Ek ortam döngüleri: gerçek konuşma kayıtlarından çarşı kalabalığı ve orman (kuş + rüzgâr + yaprak).

Çarşı: oyunun seslendirme kayıtları (assets/voice/*/*.ogg) üst üste, farklı perdelerde, farklı
uzaklıklarda (alçak geçiren süzgeç + kısık) serpiştirilir; üstüne sikke şıngırtısı, uzak çekiç
ve hafif taş revak yankısı. Orman: karatavuk benzeri melodik ıslıklar, baştankara "çi-çu",
ispinoz trili, üveyik ötüşü, yaprak hışırtılı rüzgâr esintileri.

Kullanım: python3 tools/gen_ambience.py [market] [forest]   (ffmpeg gerekir)
"""
import glob
import os
import subprocess
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_audio as A  # noqa: E402

SR = A.SR
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
rng = np.random.default_rng(1550)


def load_ogg(path):
    raw = subprocess.run(["ffmpeg", "-v", "quiet", "-i", path, "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).astype(np.float64)


def pitch(x, f):
    """Basit yeniden örnekleme (perde + tempo birlikte kayar: farklı kişi izlenimi)."""
    n = int(len(x) / f)
    return np.interp(np.arange(n) * f, np.arange(len(x)), x)


def gen_market():
    print("market (gerçek seslerden kalabalık)")
    files = sorted(glob.glob(os.path.join(ROOT, "assets/voice/*/*.ogg")))
    # bağıran Doktore/arena satırlarından kaçın; sakin konuşmalar
    files = [f for f in files if "/doctore/" not in f and "/lanista/" not in f]
    rng.shuffle(files)
    clips = []
    for f in files[:160]:
        x = load_ogg(f)
        if len(x) > SR * 0.6:
            clips.append(x / (np.max(np.abs(x)) + 1e-6))
    print("  klip", len(clips))
    L = 40.0
    n = A.N(L + 2.5)
    out = np.zeros((n, 2))
    # katmanlar: uzak uğultu (çok ses, boğuk) -> yakın konuşmalar (az, net)
    layers = [(22, 0.12, 0.25, 1400, 0.0), (12, 0.2, 0.4, 2400, 0.7), (5, 0.3, 0.6, 4200, 0.9)]
    for count, g_lo, g_hi, lp_f, pan_w in layers:
        for _ in range(count):
            t = rng.uniform(-2.0, 0.0)
            buf = np.zeros(n)
            while t < L + 2.5:
                c = clips[rng.integers(len(clips))]
                c = pitch(c, rng.uniform(0.86, 1.14))
                A.place(buf, c * rng.uniform(g_lo, g_hi), max(t, 0.0), 1.0)
                t += len(c) / SR + rng.uniform(0.3, 2.5)
            buf = A.lp(buf, lp_f)
            out += A.pan2(buf, rng.uniform(-pan_w, pan_w))
    # sikke, tartı, uzak demirci
    for _ in range(16):
        x = np.zeros(n)
        f = rng.uniform(2300, 3300)
        A.place(x, A.metal(f * np.array([1, 2.76, 5.4]), [0.2, 0.12, 0.07], A.N(0.4), [1, 0.5, 0.3]), rng.uniform(0, L), 0.05)
        out += A.pan2(x, rng.uniform(-0.8, 0.8))
    for _ in range(8):
        x = np.zeros(n)
        base = rng.uniform(0, L - 2)
        for j in range(3):
            A.place(x, A.metal([1600, 2600, 4100], [0.15, 0.1, 0.06], A.N(0.3), [1, 0.6, 0.3]), base + j * 0.45, 0.035)
        out += A.pan2(A.lp(x, 2500), 0.75)
    out += A.pan2(A.bp(A.pink(n), 200, 1800) * 0.03, 0)
    out = out + A.reverb(out, 0.22, 1.1, 4500)[:n] * 0.6
    A.amb_write("market", out, L, 0.6)


def blackbird(dur_scale=1.0):
    """Melodik ıslık cümlesi: 4-8 nota, notalar arası kaymalı, hafif vibrato."""
    parts = []
    t = 0.0
    base = rng.uniform(1600, 2400)
    for k in range(rng.integers(4, 9)):
        d = rng.uniform(0.06, 0.22) * dur_scale
        m = A.N(d)
        f0 = base * rng.choice([1.0, 1.12, 1.26, 1.33, 1.5, 0.89])
        f1 = f0 * rng.uniform(0.85, 1.2)
        fr = A.contour(m, [(0, f0), (0.7, f1), (1, f1 * 0.97)]) * (1 + 0.015 * np.sin(2 * np.pi * 30 * A.tt(d)))
        env = np.sin(np.pi * np.arange(m) / m) ** 1.5
        y = np.sin(2 * np.pi * np.cumsum(fr) / SR) + 0.15 * np.sin(4 * np.pi * np.cumsum(fr) / SR)
        parts.append((y * env, t))
        t += d + rng.uniform(0.02, 0.09)
    return A.sum_at(parts)


def great_tit():
    """İki heceli 'çi-çu' tekrarı."""
    parts = []
    hi, lo = rng.uniform(5200, 6200), rng.uniform(3800, 4500)
    t = 0.0
    for k in range(rng.integers(3, 6)):
        for f, d in ((hi, 0.07), (lo, 0.1)):
            m = A.N(d)
            fr = A.contour(m, [(0, f * 1.04), (1, f * 0.96)])
            parts.append((np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.sin(np.pi * np.arange(m) / m), t))
            t += d + 0.03
        t += 0.06
    return A.sum_at(parts)


def chaffinch():
    """Hızlanan, alçalan tril + sonunda süs."""
    parts = []
    t = 0.0
    f = rng.uniform(5000, 6000)
    for k in range(14):
        d = 0.05 - k * 0.0018
        m = A.N(d)
        fr = A.contour(m, [(0, f), (1, f * 0.8)])
        parts.append((np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.sin(np.pi * np.arange(m) / m) ** 2 * 0.8, t))
        t += d + 0.012
        f *= 0.985
    d = 0.22
    m = A.N(d)
    fr = A.contour(m, [(0, 3200), (0.4, 5400), (1, 2600)])
    parts.append((np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.sin(np.pi * np.arange(m) / m), t + 0.02))
    return A.sum_at(parts)


def dove():
    """Üveyik: boğuk 'uu-UU-uu' (alçak perde)."""
    parts = []
    t = 0.0
    for f, d, g in ((520, 0.25, 0.7), (580, 0.45, 1.0), (500, 0.3, 0.7), (520, 0.25, 0.6), (500, 0.3, 0.6)):
        m = A.N(d)
        fr = A.contour(m, [(0, f * 0.95), (0.3, f), (1, f * 0.9)])
        y = np.sin(2 * np.pi * np.cumsum(fr) / SR) + 0.3 * np.sin(4 * np.pi * np.cumsum(fr) / SR)
        parts.append((y * np.sin(np.pi * np.arange(m) / m) ** 2 * g, t))
        t += d + 0.12
    return A.lp(A.sum_at(parts), 1500)


def gen_forest():
    print("forest (kuşlar, rüzgâr, yaprak hışırtısı)")
    L = 40.0
    n = A.N(L + 2.5)
    out = np.zeros((n, 2))
    # rüzgâr: alçak uğultu + esintilerle kabaran yaprak hışırtısı
    gust = np.clip(A.smooth_noise(n, 0.12) * 1.3 + 0.35, 0, 1) ** 1.6
    for c in range(2):
        low = A.bp(A.pink(n), 90, 450) * (0.4 + 0.6 * gust) * 0.35
        leaves = A.bp(A.white(n), 1800, 7500) * gust * 0.16
        leaves *= 0.6 + 0.4 * np.clip(A.smooth_noise(n, 6.0) + 0.5, 0, 1)
        out[:, c] += low + leaves
    singers = [(blackbird, 16, 0.10, 0.32), (great_tit, 9, 0.06, 0.18), (chaffinch, 8, 0.06, 0.2),
               (dove, 5, 0.1, 0.25), (lambda: A.bird_call(rng.integers(0, 3)), 14, 0.04, 0.12)]
    for fn, count, g_lo, g_hi, *_ in singers:
        for _ in range(count):
            x = np.zeros(n)
            y = fn()
            g = rng.uniform(g_lo, g_hi)
            if g < (g_lo + g_hi) * 0.5:
                y = A.lp(y, 3500)  # uzak kuş: boğuk
            A.place(x, y, rng.uniform(0, L), g)
            out += A.pan2(x, rng.uniform(-0.9, 0.9))
    out = out + A.reverb(out, 0.18, 1.4, 6000)[:n] * 0.5
    A.amb_write("forest", out, L, 0.6)


if __name__ == "__main__":
    which = set(sys.argv[1:]) or {"market", "forest"}
    if "market" in which:
        gen_market()
    if "forest" in which:
        gen_forest()
