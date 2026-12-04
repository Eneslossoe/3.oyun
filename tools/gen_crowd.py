#!/usr/bin/env python3
"""Arena kalabalığı — tamamen kodla sentezlenen insan sesleri.

Her ses tek tek "insanlardan" kurulur:
  * Alkış: her kişinin kendi el çırpma tınısı (rezonanslı gürültü patlaması) ve temposu var.
  * Parmak ıslığı: 1.5-3.5 kHz saf ton, hızlı kayma (kurt ıslığı, uzun ıslık, kesik ıslık),
    nefes gürültüsü ve titreme.
  * Bağırış: ses telleri kaynağı (titreşimli, pürüzlü) + formant süzgeci; "Hey!", "Hooo!",
    "Yaaa!", "Ooooh", "Buuu" gibi heceler ünlüler arası kayma ve "h"/"b" ünsüzleriyle.
  * Uğultu: onlarca kişinin hece hece konuşması (tonlama, duraklar, kahkaha).
Kişiler uzaklık bantlarına (yakın/orta/uzak) ve sağ/orta/sol konumlara dağıtılır; uzaktakiler
kısık ve boğuk. Açık hava amfi tiyatrosu için kısa yankı.

    python3 tools/gen_crowd.py          (ffmpeg gerekir)
"""
import os
import sys

import numpy as np
from scipy import signal

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_audio as A  # noqa: E402

SR = A.SR
R = np.random.default_rng(2155)

# ünlü formantları (erkek): (frekans, bant genişliği, kazanç)
VOW = {
    "a": [(750, 90, 1.0), (1150, 110, 0.6), (2500, 160, 0.28), (3500, 260, 0.1)],
    "e": [(530, 70, 1.0), (1850, 100, 0.5), (2500, 160, 0.3), (3500, 260, 0.1)],
    "i": [(300, 50, 1.0), (2250, 110, 0.4), (3000, 160, 0.3), (3700, 260, 0.1)],
    "o": [(560, 80, 1.0), (880, 90, 0.6), (2450, 160, 0.14), (3400, 260, 0.05)],
    "u": [(330, 60, 1.0), (820, 80, 0.35), (2250, 150, 0.08), (3300, 260, 0.04)],
}
SEX_SCALE = {"m": 1.0, "f": 1.16}
BANDS = {"near": (1.0, 9000), "mid": (0.55, 4500), "far": (0.3, 2200)}
PANS = (-0.7, 0.0, 0.7)


def N(d):
    return int(round(d * SR))


class Mix:
    """Ses kaynaklarını (ünlü, cinsiyet, uzaklık, yön) gruplarında toplar; süzgeçler sonunda
    grup başına bir kez uygulanır (doğrusal olduğundan sonuç aynı, çok daha hızlı)."""

    def __init__(self, dur):
        self.n = N(dur)
        self.g = {}
        self.direct = np.zeros((self.n, 2))

    def add_src(self, x, at, vowel, sex, band, pan):
        key = (vowel, sex, band, pan)
        if key not in self.g:
            self.g[key] = np.zeros(self.n)
        A.place(self.g[key], x, at)

    def add_direct(self, x, at, pan, gain=1.0):
        i = N(at)
        if i >= self.n:
            return
        m = min(len(x), self.n - i)
        st = A.pan2(x[:m] * gain, pan)
        self.direct[i:i + m] += st

    def render(self):
        out = self.direct.copy()
        for (vowel, sex, band, pan), src in self.g.items():
            y = np.zeros(self.n)
            sc = SEX_SCALE[sex]
            for f, bw, g in VOW[vowel]:
                ff = min(f * sc, SR * 0.45)
                b, a = signal.iirpeak(ff, ff / (bw * sc), fs=SR)
                y += signal.lfilter(b, a, src) * g
            gain, cut = BANDS[band]
            y = A.lp(y, cut, 2) * gain
            out += A.pan2(y, pan)
        return out


def pick_band(p_near=0.15, p_mid=0.45):
    r = R.random()
    return "near" if r < p_near else ("mid" if r < p_near + p_mid else "far")


# ---------------------------------------------------------------- ses telleri
def glottal_src(f0, bright=1.0, breath=0.12):
    """Örnek başına f0 -> titreşimli, pürüzlü ses telleri kaynağı + nefes."""
    n = len(f0)
    f = f0 * (1 + 0.012 * A.smooth_noise(n, 25) + 0.004 * R.standard_normal(n).cumsum() / np.sqrt(np.arange(1, n + 1)))
    ph = np.cumsum(f) / SR
    frac = ph % 1.0
    saw = 2 * frac - 1.0
    # parlaklık: bağırırken üst harmonikler güçlü
    src = A.lp(saw, 700 + 1600 * bright, 1)
    # pürüz (shimmer): periyot başına genlik oynaması
    cyc = np.floor(ph).astype(int)
    sh = 1 + 0.12 * R.standard_normal(cyc.max() + 2)
    src *= sh[cyc]
    # nefes: periyoda bağlı gürültü
    asp = A.bp(R.standard_normal(n), 900, 6000) * (0.5 + 0.5 * np.cos(2 * np.pi * frac))
    return src + asp * breath


def env_adsr(n, att, rel, sustain_shape=None):
    e = np.ones(n)
    a = max(1, min(n, N(att)))
    r = max(1, min(n - a, N(rel)))
    e[:a] = np.linspace(0, 1, a) ** 0.7
    e[n - r:] *= np.linspace(1, 0, r) ** 1.5
    if sustain_shape is not None:
        e *= sustain_shape
    return e


# hece tanımları: [(ünlü, süre oranı)], ünsüz, perde eğrisi (zaman oranı, çarpan)
WORDS = {
    "hey": ([("e", 0.65), ("i", 0.35)], "h", [(0, 0.92), (0.25, 1.12), (0.7, 1.05), (1, 0.8)]),
    "hoo": ([("o", 0.5), ("u", 0.5)], "h", [(0, 1.0), (0.3, 1.12), (1, 0.82)]),
    "yaa": ([("i", 0.12), ("e", 0.1), ("a", 0.78)], "", [(0, 0.95), (0.3, 1.15), (0.8, 1.1), (1, 0.85)]),
    "aah": ([("a", 1.0)], "", [(0, 0.95), (0.2, 1.12), (0.85, 1.06), (1, 0.85)]),
    "ooh": ([("o", 0.55), ("u", 0.45)], "", [(0, 1.15), (0.25, 1.2), (1, 0.75)]),
    "boo": ([("u", 1.0)], "b", [(0, 1.0), (0.4, 1.02), (1, 0.88)]),
    "ha": ([("a", 1.0)], "h", [(0, 1.05), (1, 0.9)]),
    "vay": ([("u", 0.12), ("a", 0.6), ("i", 0.28)], "", [(0, 0.95), (0.3, 1.18), (1, 0.85)]),
}


def say(mix, word, at, dur, f0, sex, band, pan, gain=1.0, bright=1.0, breath=0.12, att=0.04):
    """Bir kişinin tek kelimelik bağırışı (ünlüler arası kayma ile)."""
    vowels, cons, pc = WORDS[word]
    n = N(dur)
    if n < 64:
        return
    t = np.linspace(0, 1, n)
    xs = [p[0] for p in pc]
    ys = [p[1] for p in pc]
    f = f0 * np.interp(t, xs, ys) * (1 + R.uniform(0.008, 0.025) * np.sin(2 * np.pi * R.uniform(4.5, 6.5) * np.arange(n) / SR + R.uniform(0, 6)))
    src = glottal_src(f, bright, breath)
    e = env_adsr(n, att, min(dur * 0.3, 0.25)) * gain * (0.85 + 0.15 * A.smooth_noise(n, 3))
    src *= e
    # ünlüler arası yumuşak geçiş
    cum = 0.0
    edges = []
    for v, frac in vowels:
        edges.append((v, cum, cum + frac))
        cum += frac
    X = 0.06
    for v, s0, s1 in edges:
        w = np.clip((t - (s0 - X)) / (2 * X), 0, 1) * np.clip(((s1 + X) - t) / (2 * X), 0, 1)
        if s0 <= 0:
            w = np.clip(((s1 + X) - t) / (2 * X), 0, 1)
        if s1 >= 1:
            w = np.clip((t - (s0 - X)) / (2 * X), 0, 1) if s0 > 0 else np.ones(n)
        mix.add_src(src * w, at, v, sex, band, pan)
    # ünsüz
    if cons == "h":
        hn = N(0.07)
        h = A.bp(R.standard_normal(hn), 500, 5000) * np.linspace(0, 1, hn) ** 0.5 * gain * 0.5
        mix.add_src(h, max(0.0, at - 0.06), vowels[0][0], sex, band, pan)
    elif cons == "b":
        bn = N(0.03)
        b = A.lp(R.standard_normal(bn), 400) * np.exp(-np.arange(bn) / SR / 0.008) * gain * 1.2
        mix.add_src(b, max(0.0, at - 0.015), "u", sex, band, pan)


def rand_voice(excited=True):
    sex = "m" if R.random() < 0.68 else "f"
    if excited:
        f0 = R.uniform(150, 270) if sex == "m" else R.uniform(290, 430)
    else:
        f0 = R.uniform(95, 150) if sex == "m" else R.uniform(180, 250)
    return sex, f0


def group_shout(mix, word, at, n_people, dur, spread=0.12, gain=1.0, bands=(0.2, 0.5), bright=1.0):
    for _ in range(n_people):
        sex, f0 = rand_voice(True)
        b = pick_band(*bands)
        say(mix, word, at + R.uniform(0, spread), dur * R.uniform(0.8, 1.2), f0, sex, b, PANS[R.integers(3)],
            gain * R.uniform(0.6, 1.0), bright * R.uniform(0.8, 1.2))


# ---------------------------------------------------------------- alkış
CLAPS = []


def _make_claps():
    for _ in range(48):
        n = N(0.05)
        fc = R.uniform(800, 2600)
        q = R.uniform(1.0, 2.6)
        x = R.standard_normal(n)
        x = A.bp(x, fc / (1 + 1 / q), min(fc * (1 + 1 / q), SR * 0.45), 2)
        x += 0.5 * A.reson(R.standard_normal(n), fc * R.uniform(0.7, 1.3), R.uniform(3, 8))
        tau = R.uniform(0.004, 0.011)
        e = np.exp(-np.arange(n) / SR / tau)
        e[:N(0.0008)] *= np.linspace(0, 1, N(0.0008))
        x *= e
        CLAPS.append(x / (np.max(np.abs(x)) + 1e-9))


def applause(mix, at, dur, people, env_pts=((0, 0.6), (0.1, 1), (0.6, 0.9), (1, 0)), gain=1.0, bands=(0.15, 0.45), rate=(3.5, 6.0)):
    """people kişi el çırpar; kişi başına tempo, tını, başlama/bitiş zamanı."""
    if not CLAPS:
        _make_claps()
    total = mix.n
    trains = {}
    E_t = np.array([p[0] for p in env_pts])
    E_v = np.array([p[1] for p in env_pts])
    for _ in range(people):
        tpl = int(R.integers(len(CLAPS)))
        band = pick_band(*bands)
        pan = PANS[R.integers(3)]
        key = (tpl, band, pan)
        if key not in trains:
            trains[key] = np.zeros(total)
        r = R.uniform(*rate)
        start = at + R.uniform(0, 0.25) + R.exponential(0.08)
        # kişiler kuyrukta tek tek bırakır
        stop = at + dur * R.uniform(0.55, 1.0)
        tm = start
        g0 = R.uniform(0.5, 1.0)
        while tm < stop:
            i = N(tm)
            if i >= total:
                break
            rel = (tm - at) / max(dur, 1e-3)
            trains[key][i] += g0 * np.interp(rel, E_t, E_v) * R.uniform(0.7, 1.0)
            tm += (1.0 / r) * R.uniform(0.9, 1.1)
    for (tpl, band, pan), tr in trains.items():
        y = signal.fftconvolve(tr, CLAPS[tpl])[:total]
        g, cut = BANDS[band]
        y = A.lp(y, cut, 2) * g * gain
        mix.direct += A.pan2(y, pan)


# ---------------------------------------------------------------- ıslık
def whistle(kind, f_base=None):
    """Parmak ıslığı. kind: wolf | long | rise | blast | trill"""
    f_base = f_base or R.uniform(1900, 2900)
    if kind == "wolf":
        segs = [(0.28, [(0, 0.45), (0.7, 1.08), (1, 1.12)]), (0.08, None), (0.55, [(0, 1.05), (0.25, 1.1), (1, 0.48)])]
    elif kind == "long":
        L = R.uniform(0.8, 1.4)
        segs = [(L, [(0, 0.7), (0.06, 1.05), (0.85, 1.0), (1, 0.82)])]
    elif kind == "rise":
        segs = [(R.uniform(0.5, 0.8), [(0, 0.55), (0.75, 1.15), (1, 1.18)])]
    elif kind == "blast":
        segs = []
        for _ in range(R.integers(2, 4)):
            segs += [(R.uniform(0.12, 0.2), [(0, 0.85), (0.2, 1.05), (1, 1.0)]), (R.uniform(0.07, 0.12), None)]
    else:  # trill
        L = R.uniform(0.7, 1.1)
        segs = [(L, "trill")]
    out = []
    for d, shape in segs:
        n = N(d)
        if shape is None:
            out.append(np.zeros(n))
            continue
        t = np.linspace(0, 1, n)
        if shape == "trill":
            f = f_base * (1.0 + 0.18 * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * R.uniform(9, 13) * np.arange(n) / SR))))
            f = A.lp(f, 60, 1)
        else:
            f = f_base * np.interp(t, [p[0] for p in shape], [p[1] for p in shape])
        f = f * (1 + 0.006 * np.sin(2 * np.pi * R.uniform(5, 8) * np.arange(n) / SR) + 0.004 * A.smooth_noise(n, 20))
        ph = 2 * np.pi * np.cumsum(f) / SR
        tone = np.sin(ph) + 0.06 * np.sin(2 * ph + 0.5) + 0.02 * np.sin(3 * ph)
        # dar bantlı nefes gürültüsü (taşıyıcı etrafında) + geniş hava sesi
        breath = A.lp(R.standard_normal(n), 300, 2) * np.sin(ph) * 0.5 + A.bp(R.standard_normal(n), 2000, 8000) * 0.05
        e = np.ones(n)
        a = N(0.025)
        e[:a] = np.linspace(0, 1, a) ** 2
        r = min(n - a, N(0.05))
        e[n - r:] = np.linspace(1, 0, r) ** 1.3
        e *= 0.9 + 0.1 * A.smooth_noise(n, 12)
        out.append((tone + breath) * e)
    return np.concatenate(out)


# ---------------------------------------------------------------- konuşma uğultusu
def babble(mix, dur, talkers, bands=(0.05, 0.4), laugh_p=0.08):
    for _ in range(talkers):
        sex, f0 = rand_voice(False)
        band = pick_band(*bands)
        pan = PANS[R.integers(3)]
        tm = R.uniform(-1.0, 1.5)
        g = R.uniform(0.35, 0.8)
        while tm < dur:
            # bir cümle
            nsyl = int(R.integers(4, 16))
            rate = R.uniform(4.0, 6.5)
            laugh = R.random() < laugh_p
            for k in range(nsyl):
                sd = 1.0 / rate * R.uniform(0.75, 1.25)
                if tm >= 0:
                    decl = 1.0 - 0.18 * k / nsyl  # cümle sonuna doğru perde düşer
                    if laugh:
                        say(mix, "ha", tm, sd * 0.8, f0 * 1.35 * decl, sex, band, pan, g * 0.9, 0.9, 0.35, 0.01)
                    else:
                        v = ["a", "e", "i", "o", "u", "a", "e"][R.integers(7)]
                        word = {"a": "ha", "e": "hey", "i": "hey", "o": "hoo", "u": "hoo"}[v] if R.random() < 0.3 else None
                        if word:
                            say(mix, word, tm, sd * 0.9, f0 * decl * R.uniform(0.95, 1.1), sex, band, pan, g * 0.8, 0.5, 0.1, 0.015)
                        else:
                            _syll(mix, v, tm, sd * 0.85, f0 * decl * R.uniform(0.95, 1.08), sex, band, pan, g)
                tm += sd
            tm += R.uniform(0.3, 2.0)


def _syll(mix, v, at, dur, f0, sex, band, pan, g):
    n = N(dur)
    t = np.linspace(0, 1, n)
    f = f0 * (1.03 - 0.06 * t)
    src = glottal_src(f, 0.35, 0.08) * env_adsr(n, 0.02, dur * 0.35) * g
    mix.add_src(src, at, v, sex, band, pan)
    # ünsüz tıkırtısı/sızıltısı (s, t, k...): kalabalıkta tıslamaya dönmesin diye kısık
    if R.random() < 0.3 and band != "far":
        cn = N(R.uniform(0.02, 0.05))
        lo = R.uniform(1500, 3500)
        c = A.bp(R.standard_normal(cn), lo, min(lo * 2.5, 9000)) * np.hanning(cn) * g * 0.1
        mix.add_direct(A.lp(c, BANDS[band][1]) * BANDS[band][0], max(0.0, at - cn / SR), pan)


# ---------------------------------------------------------------- birleşik efektler
def finish(mix, wet=0.22, rt=1.3):
    y = mix.render()
    y = A.reverb(y, wet, rt, 6000)
    return y


def write_sfx(name, y, peak=0.9):
    y = y - np.mean(y, axis=0)
    # sessiz kuyruğu kırp (-55 dB altı)
    lvl = np.max(np.abs(y), axis=1)
    loud = np.where(lvl > np.max(lvl) * 0.0018)[0]
    if len(loud):
        y = y[:min(len(y), loud[-1] + N(0.05))]
    n = len(y)
    k = min(n, N(0.08))
    y[-k:] *= np.linspace(1, 0, k)[:, None]
    A.write(os.path.join(A.OUT, "sfx", name + ".ogg"), A.norm(y, peak), 5)
    print("  sfx", name, "%.2fs" % (n / SR))


def scatter_whistles(mix, at0, at1, count, gain=0.5):
    for _ in range(count):
        w = whistle(["wolf", "long", "rise", "blast", "trill"][R.integers(5)])
        band = pick_band(0.25, 0.5)
        mix.add_direct(A.lp(w, BANDS[band][1]) * BANDS[band][0] * gain, R.uniform(at0, at1), PANS[R.integers(3)])


def gen():
    print("Kalabalık sesleri")
    # tek ıslıklar (3B olarak tribünde bir noktadan çalınır)
    for i, kind in enumerate(["wolf", "long", "rise", "blast", "trill", "wolf"], 1):
        m = Mix(2.2)
        m.add_direct(whistle(kind), 0.02, 0.0)
        y = A.reverb(m.direct, 0.12, 1.1, 7000)
        write_sfx("whistle_%d" % i, y, 0.8)

    # tek tek / küçük grup bağırışlar
    for i, (w, ppl, d) in enumerate([("hey", 3, 0.5), ("hoo", 2, 0.9), ("yaa", 3, 1.0), ("hey", 5, 0.45), ("vay", 2, 0.8), ("aah", 4, 1.1)], 1):
        m = Mix(2.2)
        group_shout(m, w, 0.08, ppl, d, 0.1, 1.0, (0.7, 0.3))
        write_sfx("crowd_shout_%d" % i, finish(m, 0.18, 1.2), 0.85)

    # alkış
    for i, (ppl, d) in enumerate([(70, 3.5), (120, 4.5), (40, 2.6)], 1):
        m = Mix(d + 0.6)
        applause(m, 0.05, d, ppl)
        write_sfx("applause_%d" % i, finish(m, 0.2, 1.2), 0.85)

    # küçük coşku: "Hey!" + birkaç alkış
    for i in range(1, 4):
        m = Mix(2.6)
        w = ["hey", "ooh", "yaa"][i - 1]
        group_shout(m, w, 0.05, 22, 0.55 if w == "hey" else 0.9, 0.18, 1.0, (0.15, 0.45))
        applause(m, 0.25, 1.8, 25, gain=0.6)
        if i != 2:
            scatter_whistles(m, 0.2, 1.0, 1, 0.45)
        write_sfx("cheer_small_%d" % i, finish(m), 0.85)

    # coşku: bağıran kalabalık + alkış + ıslıklar
    for i in range(1, 4):
        m = Mix(4.4)
        w = ["yaa", "hey", "aah"][i - 1]
        group_shout(m, w, 0.05, 55, 1.6 if w != "hey" else 0.6, 0.3, 1.0, (0.12, 0.45), 1.1)
        if w == "hey":
            group_shout(m, "yaa", 0.5, 30, 1.6, 0.4, 0.8, (0.1, 0.4))
        applause(m, 0.3, 3.4, 70, gain=0.75)
        scatter_whistles(m, 0.2, 2.2, 3, 0.5)
        write_sfx("cheer_%d" % i, finish(m), 0.88)

    # gürleme: devasa kalabalık
    for i in range(1, 3):
        m = Mix(6.0)
        group_shout(m, "yaa", 0.05, 70, 2.6, 0.4, 1.0, (0.1, 0.4), 1.25)
        group_shout(m, "aah", 0.3, 60, 2.8, 0.5, 0.9, (0.1, 0.4), 1.2)
        group_shout(m, "hey", 2.2, 30, 0.6, 0.3, 0.8, (0.15, 0.4))
        applause(m, 0.4, 5.0, 140, gain=0.8)
        scatter_whistles(m, 0.3, 4.0, 6, 0.55)
        write_sfx("crowd_roar_%d" % i, finish(m, 0.25, 1.5), 0.9)

    # şaşkınlık: "Ooooh"
    for i in range(1, 3):
        m = Mix(2.6)
        group_shout(m, "ooh", 0.04, 60, 1.4, 0.15, 1.0, (0.15, 0.45), 0.7)
        write_sfx("crowd_gasp_%d" % i, finish(m), 0.85)

    # yuhalama
    for i in range(1, 3):
        m = Mix(3.6)
        for k in range(55):
            sex, f0 = rand_voice(True)
            say(m, "boo", 0.05 + R.uniform(0, 0.4), R.uniform(1.8, 2.8), f0 * 0.72, sex, pick_band(0.15, 0.45), PANS[R.integers(3)], R.uniform(0.6, 1.0), 0.6)
        scatter_whistles(m, 0.4, 2.0, 3, 0.4)
        write_sfx("boo_%d" % i, finish(m), 0.85)

    # tezahürat: "Hey! Hey! Hey! Hey!" + uyumlu alkış
    m = Mix(4.4)
    beat = 0.62
    for k in range(6):
        group_shout(m, "hey", 0.1 + k * beat, 40, 0.32, 0.05, 1.0 if k % 2 == 0 else 0.85, (0.12, 0.45))
        if not CLAPS:
            _make_claps()
        for _ in range(45):
            c = CLAPS[R.integers(len(CLAPS))]
            band = pick_band(0.15, 0.45)
            m.add_direct(A.lp(c, BANDS[band][1]) * BANDS[band][0] * 0.6, 0.1 + k * beat + beat * 0.5 + R.uniform(-0.02, 0.03), PANS[R.integers(3)])
    write_sfx("crowd_chant_1", finish(m), 0.88)

    # ortam: sürekli uğultu (konuşma, kahkaha, ara sıra uzak alkış ve ıslık)
    L = 30.0
    m = Mix(L + 2.5)
    babble(m, L + 2.5, 75, (0.03, 0.37))
    for _ in range(8):
        applause(m, R.uniform(0, L), R.uniform(1.0, 2.5), int(R.integers(2, 8)), gain=0.35, bands=(0.0, 0.3))
    for _ in range(4):
        w = whistle(["long", "rise", "blast"][R.integers(3)])
        m.add_direct(A.lp(w, 2200) * 0.12, R.uniform(0, L), PANS[R.integers(3)])
    for _ in range(6):
        group_shout(m, ["hey", "hoo", "vay"][R.integers(3)], R.uniform(0, L), int(R.integers(1, 3)), 0.6, 0.1, 0.35, (0.0, 0.35))
    y = A.reverb(m.render(), 0.2, 1.3, 5000)
    A.amb_write("crowd", y, L, 0.6)

    # ortam: coşkulu kalabalık katmanı (dövüş sırasında, heyecana göre sesi açılır)
    L = 20.0
    m = Mix(L + 2.5)
    tm = 0.0
    while tm < L + 1.0:
        w = ["yaa", "aah", "hey", "hoo", "yaa"][R.integers(5)]
        group_shout(m, w, tm, int(R.integers(6, 16)), R.uniform(0.6, 1.8) if w != "hey" else 0.5, 0.4, 0.7, (0.05, 0.4))
        tm += R.uniform(0.25, 0.7)
    babble(m, L + 2.5, 30, (0.0, 0.3), 0.15)
    applause(m, 0.0, L + 2.5, 60, ((0, 0.6), (0.3, 1.0), (0.5, 0.7), (0.8, 1.0), (1, 0.8)), 0.45, (0.05, 0.4))
    scatter_whistles(m, 0.0, L, 10, 0.35)
    y = A.reverb(m.render(), 0.25, 1.4, 5000)
    A.amb_write("crowd_hype", y, L, 0.6)


if __name__ == "__main__":
    gen()
