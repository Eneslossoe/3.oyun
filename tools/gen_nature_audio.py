#!/usr/bin/env python3
"""Doğa ve yüzey sesleri (hepsi sentez, dışarıdan kayıt yok).

Ayak sesleri (yüzeye göre, topuk + parmak ucu iki vuruşlu): toprak, kuru çimen, taş, kum,
sığ su, orman tabanı (çam iğnesi, çıtırdayan dal). Hayvanlar (tek seferlik, sahnede bir yönden
gelir): karga, martı, güvercin, horoz, uzak köpek, ishakkuşu (cüce baykuş) ve alaca baykuş,
kurbağa, suya düşen balık/kurbağa, keçi çanları, koyun/keçi meleme, ağaçkakan, şahin.
Ortam döngüleri: Ege ağustos böcekleri, gece cırcır böcekleri (ağaç cırcırı trili + tarla
cırcırı), gölette kurbağa korosu, gölet suyu, gündüz kuş yatağı, gece esintisi.

    python3 tools/gen_nature_audio.py            # hepsi
    python3 tools/gen_nature_audio.py steps amb  # yalnızca seçilenler (steps, animals, amb)
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_audio as A  # noqa: E402

SR = A.SR
rng = np.random.default_rng(5050)
A.rng = rng  # yardımcıların gürültüsü de bu tohumdan


def sine(f):
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def distant(y, amount=0.6):
    """Uzaklık: tizler söner, ortam yankısı artar (0: yakın, 1: çok uzak)."""
    y = A.lp(y, 7000 - 4600 * amount)
    return A.reverb_mono(y, 0.1 + 0.3 * amount, 0.9 + 1.2 * amount, 5000 - 2500 * amount)


def heel_toe(part, gap):
    """İnsan adımı: önce topuk (daha güçlü), sonra ayak tabanı/parmak ucu."""
    return A.sum_at([(part(1.0), 0.0), (part(rng.uniform(0.45, 0.65)), gap)])


# ---------------------------------------------------------------- ayak sesleri
def step_dirt():
    def part(g):
        m = A.N(0.17)
        e = A.att(m, 0.004) * A.expdec(m, 0.045)
        grit = A.grains(m, 1100, 500, 5000, 0.002) * e * 1.6
        thump = A.thud(m, 110, 65, 0.035) * 0.6
        dust = A.bp(A.white(m), 250, 1800) * e * 0.35
        return (grit + thump + dust) * g
    return heel_toe(part, rng.uniform(0.06, 0.09))


def step_grass():
    def part(g):
        m = A.N(0.2)
        e = A.att(m, 0.007) * A.expdec(m, 0.06)
        swish = A.bp(A.white(m), 1600, 7500) * e * 0.3
        crunch = A.grains(m, 2600, 1300, 8500, 0.0012) * A.att(m, 0.004) * A.expdec(m, 0.05) * 2.0
        thump = A.thud(m, 90, 55, 0.035) * 0.5
        return (swish + crunch + thump) * g
    return heel_toe(part, rng.uniform(0.07, 0.1))


def step_stone():
    def part(g):
        m = A.N(0.15)
        e = A.att(m, 0.001) * A.expdec(m, 0.016)
        slap = A.bp(A.white(m), 900, 5000) * e * 0.75  # deri taban taşa çarpar
        body = A.thud(m, 240, 130, 0.02) * 0.55
        grit = A.grains(m, 500, 2500, 9500, 0.0008) * A.expdec(m, 0.04) * 1.1
        scuff = A.bp(A.white(m), 2500, 8500) * A.att(m, 0.012) * A.expdec(m, 0.03) * 0.22
        return (slap + body + grit + scuff) * g
    return A.reverb_mono(heel_toe(part, rng.uniform(0.05, 0.08)), 0.07, 0.3, 7000)


def step_sand():
    def part(g):
        m = A.N(0.22)
        e = A.att(m, 0.009) * A.expdec(m, 0.07)
        shff = A.bp(A.white(m), 350, 3200) * e * 0.45
        grit = A.grains(m, 3200, 600, 5200, 0.0015) * e * 1.5
        thump = A.thud(m, 100, 60, 0.04) * 0.5
        return (shff + grit + thump) * g
    return heel_toe(part, rng.uniform(0.08, 0.11))


def step_leaves():
    def part(g):
        m = A.N(0.24)
        e = A.att(m, 0.006) * A.expdec(m, 0.075)
        rustle = A.bp(A.white(m), 2000, 9000) * e * 0.22
        crackle = A.grains(m, 1300, 1500, 9000, 0.001) * e * 2.6
        thump = A.thud(m, 85, 55, 0.045) * 0.45
        return (rustle + crackle + thump) * g
    y = heel_toe(part, rng.uniform(0.08, 0.11))
    if rng.random() < 0.6:  # ayak altında kırılan kuru dal
        m = A.N(0.05)
        snap = A.bp(A.white(m), 1500, 6500) * A.expdec(m, 0.005) + A.wood_body(m, (900, 1900, 3100), (0.012, 0.009, 0.006), 9) * 0.3
        A.place(y, snap, rng.uniform(0.0, 0.07), rng.uniform(0.4, 0.8))
    return y


def step_water():
    n = A.N(0.55)
    y = np.zeros(n)
    e = A.att(n, 0.004) * A.expdec(n, 0.08)
    y += A.bp(A.white(n), 350, 4500) * e * 0.5  # çarpma
    y += A.lp(A.white(n), 800) * A.att(n, 0.03) * A.expdec(n, 0.14) * 0.45  # çalkantı
    for _ in range(rng.integers(6, 12)):  # kabarcıklar: yükselen kısa ıslıklar
        d = rng.uniform(0.012, 0.04)
        m = A.N(d)
        f0 = rng.uniform(600, 2400)
        b = sine(f0 * (1 + 0.7 * np.linspace(0, 1, m))) * A.expdec(m, d * 0.4)
        A.place(y, b, rng.uniform(0.02, 0.33), rng.uniform(0.08, 0.3))
    y += A.grains(n, 90, 2500, 9000, 0.002) * A.expdec(n, 0.2) * 1.2  # damlalar
    return y


# ---------------------------------------------------------------- hayvanlar
def caw(d, f0):
    m = A.N(d)
    f = A.contour(m, [(0, f0 * 0.9), (0.15, f0 * 1.05), (1, f0 * 0.82)]) * (1 + 0.05 * A.smooth_noise(m, 90))
    src = A.glottal(f) * (1 + 0.6 * np.sin(np.pi * np.cumsum(f) / SR))  # alt harmonik pürüz
    src += 0.5 * A.bp(A.white(m), 800, 4000)
    y = A.reson(src, 1150, 4) + 0.8 * A.reson(src, 1850, 5) + 0.35 * A.reson(src, 3000, 6)
    env = A.att(m, 0.02) * np.clip((1 - np.linspace(0, 1, m)) * 3, 0, 1) ** 0.7
    return y * env


def crow():
    parts, t = [], 0.0
    base = rng.uniform(420, 540)
    for _ in range(rng.integers(2, 5)):
        d = rng.uniform(0.28, 0.45)
        parts.append((caw(d, base * rng.uniform(0.95, 1.05)), t))
        t += d + rng.uniform(0.18, 0.4)
    return distant(A.sum_at(parts), 0.45)


def gull_note(d, f0, f1):
    m = A.N(d)
    f = A.contour(m, [(0, f0), (0.3, f1), (1, f0 * 0.95)]) * (1 + 0.02 * A.smooth_noise(m, 50))
    src = A.glottal(f) + 0.2 * A.bp(A.white(m), 1000, 5000)
    y = A.reson(src, 1500, 4) + 0.7 * A.reson(src, 2600, 5) + 0.3 * A.reson(src, 3900, 6)
    return y * A.att(m, 0.02) * np.clip((1 - np.linspace(0, 1, m)) * 2.5, 0, 1)


def gull():
    if rng.random() < 0.5:  # uzun çağrı: alçalan "ha-ha-ha"
        parts, t = [], 0.0
        k = rng.integers(4, 8)
        for i in range(k):
            f0 = 1000 - i * 45
            d = 0.16 if i else 0.4
            parts.append((gull_note(d, f0, f0 * 1.45), t))
            t += d + 0.07
        y = A.sum_at(parts)
    else:  # tek "kiyav"
        y = gull_note(rng.uniform(0.3, 0.45), rng.uniform(850, 1000), rng.uniform(1500, 1750))
    return distant(y, 0.55)


def pigeon():
    parts, t = [], 0.0
    for d, f0, f1 in [(0.22, 230, 265), (0.42, 265, 300), (0.32, 290, 225)]:
        m = A.N(d)
        k = rng.uniform(0.94, 1.06)
        f = A.contour(m, [(0, f0 * k), (0.5, f1 * k), (1, f0 * k * 0.97)])
        y = sine(f) + 0.25 * sine(2 * f)
        y *= np.sin(np.pi * np.arange(m) / m) ** 1.5 * (1 + 0.3 * np.sin(2 * np.pi * 28 * A.tt(d)))
        parts.append((y, t))
        t += d + 0.05
    return A.reverb_mono(A.lp(A.sum_at(parts), 1100), 0.12, 0.6, 3000)


def rooster():
    parts, t = [], 0.0
    syl = [(0.12, 560), (0.1, 640), (0.14, 700), (1.0, 680)]
    for i, (d, f0) in enumerate(syl):
        m = A.N(d)
        if i < 3:
            f = A.contour(m, [(0, f0 * 0.9), (0.5, f0 * 1.05), (1, f0)])
        else:
            f = A.contour(m, [(0, f0), (0.15, f0 * 1.12), (0.7, f0), (1, f0 * 0.7)])
        f = f * (1 + 0.03 * A.smooth_noise(m, 40))
        src = A.glottal(f) + 0.3 * A.bp(A.white(m), 1000, 5000)
        y = A.reson(src, 1100, 5) + 0.9 * A.reson(src, 2300, 6) + 0.4 * A.reson(src, 3400, 7)
        env = A.att(m, 0.015) * (np.ones(m) if i < 3 else np.clip((1 - np.linspace(0, 1, m)) * 2.5, 0, 1))
        parts.append((y * env, t))
        t += d + 0.03
    return distant(A.sum_at(parts), 0.75)


def bark(f0):
    d = rng.uniform(0.13, 0.22)
    m = A.N(d)
    f = A.contour(m, [(0, f0 * 0.85), (0.2, f0 * 1.1), (1, f0 * 0.75)])
    src = A.glottal(f) + 0.6 * A.bp(A.white(m), 300, 3000)
    return A.formant(src, "a") * A.att(m, 0.004) * A.expdec(m, d * 0.45)


def dog():
    parts, t = [], 0.0
    f0 = rng.uniform(260, 420)
    for _ in range(rng.integers(2, 6)):
        parts.append((bark(f0 * rng.uniform(0.95, 1.05)), t))
        t += rng.uniform(0.25, 0.55)
    return distant(A.sum_at(parts), 0.9)


def scops_owl():
    d = 0.22
    m = A.N(d)
    f = A.contour(m, [(0, 1150), (0.25, 1235), (1, 1185)]) * rng.uniform(0.96, 1.04)
    y = sine(f) + 0.08 * sine(2 * f)
    return distant(y * np.sin(np.pi * np.arange(m) / m) ** 0.8 * A.att(m, 0.03), 0.5)


def tawny_owl():
    parts = []
    for d, gap, f0 in [(0.4, 0.0, 400), (0.15, 0.9, 380), (0.8, 1.3, 390)]:
        m = A.N(d)
        f = A.contour(m, [(0, f0 * 0.95), (0.25, f0 * 1.05), (1, f0 * 0.9)])
        trem = 1 + (0.25 * np.sin(2 * np.pi * 9 * A.tt(d)) if d > 0.5 else 0)
        y = (sine(f) + 0.12 * sine(2 * f)) * np.sin(np.pi * np.arange(m) / m) * trem
        parts.append((y, gap))
    return distant(A.lp(A.sum_at(parts), 1500), 0.6)


def frog_call(d=None):
    d = d or rng.uniform(0.6, 1.1)
    m = A.N(d)
    rate = A.contour(m, [(0, rng.uniform(16, 22)), (1, rng.uniform(10, 13))])
    gate = A.lp((np.sin(2 * np.pi * np.cumsum(rate) / SR) > 0.2).astype(float), 220)
    f0 = A.contour(m, [(0, 215), (1, 170)]) * rng.uniform(0.9, 1.1)
    src = A.glottal(f0) + 0.3 * A.bp(A.white(m), 500, 3000)
    y = A.reson(src, 760, 4) + 0.7 * A.reson(src, 1450, 5) + 0.3 * A.reson(src, 2500, 6)
    return y * gate * A.att(m, 0.02) * (1 - np.linspace(0, 1, m) * 0.5)


def plop():
    d = 0.4
    m = A.N(d)
    f = A.contour(m, [(0, 380), (0.12, 950), (1, 1050)]) * rng.uniform(0.85, 1.2)
    b = sine(f) * A.att(m, 0.003) * A.expdec(m, 0.035)
    sp = A.bp(A.white(m), 1000, 6000) * A.att(m, 0.002) * A.expdec(m, 0.03) * 0.25
    drops = A.grains(m, 60, 2000, 8000, 0.002) * A.expdec(m, 0.12) * 1.5
    return A.reverb_mono(b * 0.8 + sp + drops, 0.1, 0.5, 5000)


def bell_hit(f):
    m = A.N(1.2)
    y = A.metal(f * np.array([1, 1.58, 2.36, 3.1, 4.4]), [0.5, 0.35, 0.25, 0.15, 0.1], m, [1, 0.6, 0.45, 0.25, 0.15])
    return y * A.att(m, 0.001)


def goat_bells():
    L = 3.6
    y = np.zeros(A.N(L + 1.3))
    for _ in range(rng.integers(2, 5)):
        f = rng.uniform(550, 1150)
        t = rng.uniform(0, 0.8)
        while t < L:
            A.place(y, bell_hit(f), t, rng.uniform(0.2, 1.0))
            t += rng.uniform(0.15, 0.9)
    return distant(y, 0.85)


def bleat():
    d = rng.uniform(0.6, 0.95)
    m = A.N(d)
    f0 = rng.uniform(330, 460)
    trem = 1 + 0.06 * np.sin(2 * np.pi * rng.uniform(7, 9) * A.tt(d))
    f = A.contour(m, [(0, f0 * 0.9), (0.2, f0), (1, f0 * 0.92)]) * trem
    env = A.att(m, 0.04) * np.clip((1 - np.linspace(0, 1, m)) * 3, 0, 1) * (0.8 + 0.2 * np.sin(2 * np.pi * 8 * A.tt(d)))
    return distant(A.voice(f, "e", 0.3, env, 0.02), 0.8)


def woodpecker():
    y = np.zeros(A.N(1.8))
    t = 0.0
    k = rng.integers(12, 21)
    rate = rng.uniform(15, 20)
    for i in range(k):
        m = A.N(0.05)
        tok = A.wood_body(m, (700, 1400, 2300, 3300), (0.02, 0.015, 0.01, 0.008), 10)
        A.place(y, tok, t, 1.0 - 0.45 * i / k)
        t += 1.0 / rate * (1 + 0.2 * i / k)
    return distant(y, 0.6)


def hawk():
    d = rng.uniform(0.7, 1.0)
    m = A.N(d)
    f = A.contour(m, [(0, 2100), (0.15, 2700), (1, 1700)]) * (1 + 0.01 * A.smooth_noise(m, 60))
    y = sine(f) + 0.35 * sine(2 * f) + 0.1 * A.bp(A.white(m), 1500, 5000)
    return distant(y * A.att(m, 0.05) * np.clip((1 - np.linspace(0, 1, m)) * 2, 0, 1), 0.6)


# ---------------------------------------------------------------- ortam döngüleri
def cicada_lyristes(n):
    """Sürekli, güçlü vızıltı: hızlı tımbal tıkırtıları + birkaç saniyelik kabarıp sönme."""
    t = np.arange(n) / SR
    car = A.bp(A.white(n), rng.uniform(4300, 5000), rng.uniform(6600, 7800), 4)
    click = 0.55 + 0.45 * np.sign(np.sin(2 * np.pi * rng.uniform(260, 380) * t))
    phrase = np.clip(A.smooth_noise(n, rng.uniform(0.15, 0.35)) * 1.6 + 0.6, 0, 1)
    gate = np.clip(A.smooth_noise(n, 0.05) * 3 + 1.5, 0, 1)  # arada susar
    return car * click * phrase * gate


def cicada_orni(n):
    """Kesik kesik 'çık-çık-çık' (saniyede ~10 hece)."""
    t = np.arange(n) / SR
    car = A.bp(A.white(n), rng.uniform(3400, 4000), rng.uniform(5400, 6200), 4)
    rate = rng.uniform(8, 12)
    syl = np.clip(np.sin(2 * np.pi * rate * t + rng.uniform(0, 6)) * 3 - 1.2, 0, 1) ** 1.5
    phrase = np.clip(A.smooth_noise(n, 0.2) * 2 + 0.8, 0, 1)
    return car * syl * phrase


def gen_cicadas(L=40.0):
    n = A.N(L + 2.5)
    out = np.zeros((n, 2))
    for i in range(9):
        far = rng.uniform(0, 1)
        x = cicada_lyristes(n) if i % 3 != 2 else cicada_orni(n)
        if far > 0.5:
            x = A.lp(x, 5500)
        out += A.pan2(x * (0.35 - 0.22 * far), rng.uniform(-0.95, 0.95))
    out += A.pan2(A.bp(A.white(n), 4500, 7500) * 0.02, 0)  # uzaktaki koro
    A.amb_write("cicadas", out, L, 0.55)


def gen_crickets(L=40.0):
    n = A.N(L + 2.5)
    t = np.arange(n) / SR
    out = np.zeros((n, 2))
    # ağaç cırcırı: yumuşak, sürekli "rrrrr" (2.6-3 kHz, saniyede ~55 vuruş), uzun cümleler
    for _ in range(6):
        f = rng.uniform(2550, 3050)
        pr = rng.uniform(48, 60)
        tone = np.sin(2 * np.pi * f * t) * (0.5 + 0.5 * np.sin(2 * np.pi * pr * t)) ** 2
        on = np.clip(A.smooth_noise(n, rng.uniform(0.1, 0.2)) * 3 + 1.2, 0, 1)
        g = rng.uniform(0.05, 0.2)
        out += A.pan2(tone * on * g, rng.uniform(-0.9, 0.9))
    # tarla cırcırı: 3-4 vuruşluk cıvıltılar (4.3-5 kHz)
    for _ in range(5):
        f = rng.uniform(4300, 5000)
        per = rng.uniform(0.32, 0.55)
        burst_n = A.N(0.018)
        burst = np.sin(2 * np.pi * f * np.arange(burst_n) / SR) * np.sin(np.pi * np.arange(burst_n) / burst_n)
        g = np.zeros(n)
        k = rng.uniform(0, per)
        pulses = rng.integers(3, 5)
        while k < L + 2.4:
            for j in range(pulses):
                A.place(g, burst, k + j * 0.032, 0.5)
            k += per * rng.uniform(0.96, 1.04)
        on = np.clip(A.smooth_noise(n, 0.07) * 3 + 1.4, 0, 1)
        out += A.pan2(g * on * rng.uniform(0.25, 0.7), rng.uniform(-0.9, 0.9))
    out += A.pan2(A.bp(A.pink(n), 2400, 5000) * 0.015, 0)
    A.amb_write("crickets", out, L, 0.5)


def gen_frogs(L=36.0):
    n = A.N(L + 2.5)
    out = np.zeros((n, 2))
    for _ in range(5):  # her kurbağa kendi temposunda, arada uzun susar
        t = rng.uniform(0, 4)
        g = rng.uniform(0.3, 1.0)
        p = rng.uniform(-0.8, 0.8)
        x = np.zeros(n)
        while t < L:
            for _ in range(rng.integers(1, 4)):
                c = frog_call()
                A.place(x, c, t, g)
                t += len(c) / SR + rng.uniform(0.3, 1.2)
            t += rng.uniform(2.0, 7.0)
        out += A.pan2(x, p)
    out += A.pan2(A.lp(A.white(n), 600) * 0.01, 0)
    out = out + A.reverb(out, 0.2, 1.2, 4000)[:n] * 0.4
    A.amb_write("frogs", out, L, 0.5)


def gen_pond(L=30.0):
    n = A.N(L + 2.5)
    out = np.zeros((n, 2))
    for c in range(2):
        lap = A.bp(A.white(n), 180, 1400) * np.clip(A.smooth_noise(n, 0.9) + 0.3, 0, 1) ** 2 * 0.35
        lap += A.bp(A.white(n), 1500, 6000) * np.clip(A.smooth_noise(n, 1.4), 0, 1) ** 3 * 0.08
        out[:, c] += lap
    for _ in range(int(L / 3)):  # minik damla ve kabarcıklar
        x = np.zeros(n)
        d = rng.uniform(0.01, 0.03)
        m = A.N(d)
        b = sine(rng.uniform(800, 2400) * (1 + 0.6 * np.linspace(0, 1, m))) * A.expdec(m, d * 0.4)
        A.place(x, b, rng.uniform(0, L), rng.uniform(0.05, 0.15))
        out += A.pan2(x, rng.uniform(-0.7, 0.7))
    for _ in range(3):  # sazların hışırtısı
        x = A.bp(A.white(n), 2500, 8000) * np.clip(A.smooth_noise(n, 0.3) * 2 - 0.5, 0, 1) * 0.06
        out += A.pan2(x, rng.uniform(-0.8, 0.8))
    A.amb_write("pond", out, L, 0.45)


def bird_phrase():
    k = rng.integers(0, 4)
    if k == 3:  # serçe cıvıltısı
        parts = []
        for j in range(rng.integers(3, 7)):
            d = rng.uniform(0.05, 0.1)
            m = A.N(d)
            f0 = rng.uniform(3000, 4500)
            parts.append((sine(A.contour(m, [(0, f0), (0.4, f0 * 1.2), (1, f0 * 0.85)])) * np.sin(np.pi * np.arange(m) / m) ** 2, j * 0.13))
        return A.sum_at(parts)
    return A.bird_call(k)


def gen_day_bed(L=40.0):
    """Gündüz yatağı: hafif esinti + seyrek, uzak kuşlar (böcekler ayrı katman)."""
    n = A.N(L + 2.5)
    out = np.zeros((n, 2))
    wind = A.bp(A.pink(n), 140, 900) * (0.5 + 0.5 * A.smooth_noise(n, 0.12)) * 0.22
    out += A.pan2(wind, 0)
    for _ in range(22):
        x = np.zeros(n)
        b = bird_phrase()
        if rng.random() < 0.6:
            b = A.lp(b, 3800)
        A.place(x, b, rng.uniform(0, L), rng.uniform(0.04, 0.14))
        out += A.pan2(x, rng.uniform(-0.9, 0.9))
    out = out + A.reverb(out, 0.15, 1.2, 5000)[:n] * 0.4
    A.amb_write("day", out, L, 0.5)


def gen_night_bed(L=40.0):
    """Gece yatağı: çok hafif esinti ve uzak, belli belirsiz böcek korosu."""
    n = A.N(L + 2.5)
    t = np.arange(n) / SR
    out = np.zeros((n, 2))
    out += A.pan2(A.bp(A.pink(n), 110, 550) * (0.5 + 0.5 * A.smooth_noise(n, 0.1)) * 0.2, 0)
    for _ in range(4):
        f = rng.uniform(2500, 3100)
        tone = np.sin(2 * np.pi * f * t) * (0.5 + 0.5 * np.sin(2 * np.pi * rng.uniform(45, 60) * t)) ** 2
        out += A.pan2(A.lp(tone, 3000) * 0.02 * np.clip(A.smooth_noise(n, 0.08) + 0.7, 0, 1), rng.uniform(-0.8, 0.8))
    A.amb_write("night", out, L, 0.35)


def gen_steps():
    print("ayak sesleri")
    for name, fn, peak in [("dirt", step_dirt, 0.8), ("grass", step_grass, 0.75), ("stone", step_stone, 0.8),
                           ("sand", step_sand, 0.75), ("leaves", step_leaves, 0.8), ("water", step_water, 0.8)]:
        for i in range(1, 5):
            A.sfx("step_%s_%d" % (name, i), fn(), peak)


def gen_animals():
    print("hayvanlar")
    for i in range(1, 4):
        A.sfx("crow_%d" % i, crow(), 0.8)
        A.sfx("gull_%d" % i, gull(), 0.8)
        A.sfx("dog_%d" % i, dog(), 0.75)
        A.sfx("frog_%d" % i, A.reverb_mono(frog_call(), 0.15, 0.8, 4000), 0.75)
        A.sfx("goatbell_%d" % i, goat_bells(), 0.7)
    for i in range(1, 3):
        A.sfx("pigeon_%d" % i, pigeon(), 0.75)
        A.sfx("plop_%d" % i, plop(), 0.75)
        A.sfx("bleat_%d" % i, bleat(), 0.75)
        A.sfx("scops_%d" % i, scops_owl(), 0.7)
        A.sfx("hawk_%d" % i, hawk(), 0.7)
    A.sfx("rooster_1", rooster(), 0.8)
    A.sfx("rooster_2", rooster(), 0.8)
    A.sfx("owl_1", tawny_owl(), 0.7)
    A.sfx("woodpecker_1", woodpecker(), 0.75)
    A.sfx("woodpecker_2", woodpecker(), 0.75)


def gen_amb():
    print("ortam döngüleri")
    gen_cicadas()
    gen_crickets()
    gen_frogs()
    gen_pond()
    gen_day_bed()
    gen_night_bed()


if __name__ == "__main__":
    which = set(sys.argv[1:]) or {"steps", "animals", "amb"}
    if "steps" in which:
        gen_steps()
    if "animals" in which:
        gen_animals()
    if "amb" in which:
        gen_amb()
