#!/usr/bin/env python3
"""Ludus Ephesius — prosedürel ses üretimi.

Tüm efektler, ortam döngüleri ve müzik burada sentezlenir (numpy + scipy), ffmpeg ile
OGG Vorbis'e çevrilir. Dışarıdan hiçbir ses dosyası kullanılmaz.

    python3 tools/gen_audio.py            # hepsi
    python3 tools/gen_audio.py sfx music  # yalnızca seçilenler
"""
import os
import subprocess
import sys
import tempfile

import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
rng = np.random.default_rng(155)


# ---------------------------------------------------------------- yardımcılar
def N(d):
    return int(round(d * SR))


def tt(d):
    return np.arange(N(d)) / SR


def white(n):
    return rng.standard_normal(n)


def pink(n):
    X = np.fft.rfft(rng.standard_normal(n))
    f = np.arange(len(X), dtype=float)
    f[0] = 1.0
    X /= np.sqrt(f)
    y = np.fft.irfft(X, n)
    return y / (np.std(y) + 1e-9)


def brown(n):
    y = signal.lfilter([1.0], [1.0, -0.997], rng.standard_normal(n))
    y = hp(y, 20)
    return y / (np.std(y) + 1e-9)


def _sos(kind, f, order=2):
    return signal.butter(order, f, btype=kind, fs=SR, output="sos")


def lp(x, f, order=2):
    return signal.sosfilt(_sos("low", min(f, SR * 0.45), order), x)


def hp(x, f, order=2):
    return signal.sosfilt(_sos("high", f, order), x)


def bp(x, lo, hi, order=2):
    return signal.sosfilt(_sos("band", [lo, min(hi, SR * 0.45)], order), x)


def reson(x, f, q):
    b, a = signal.iirpeak(min(f, SR * 0.45), q, fs=SR)
    return signal.lfilter(b, a, x)


def tv_band(x, fc, bw=0.45, nper=512):
    """Zamanla değişen bant geçiren (STFT). fc: zaman dizisi (s) -> Hz fonksiyonu."""
    f, t, Z = signal.stft(x, SR, nperseg=nper)
    c = np.maximum(fc(t), 20.0)[None, :]
    g = np.exp(-0.5 * (np.log(np.maximum(f[:, None], 1.0) / c) / bw) ** 2)
    _, y = signal.istft(Z * g, SR, nperseg=nper)
    y = y[: len(x)]
    if len(y) < len(x):
        y = np.pad(y, (0, len(x) - len(y)))
    return y


def expdec(n, tau):
    return np.exp(-np.arange(n) / SR / tau)


def att(n, a):
    e = np.ones(n)
    k = min(n, max(1, N(a)))
    e[:k] = np.linspace(0, 1, k)
    return e


def fade_out(x, d=0.02):
    k = min(len(x), N(d))
    x = x.copy()
    x[-k:] *= np.linspace(1, 0, k)
    return x


def place(buf, x, at, gain=1.0):
    i = N(at)
    if i >= len(buf):
        return
    m = min(len(x), len(buf) - i)
    buf[i:i + m] += x[:m] * gain


def norm(x, peak=0.9):
    m = np.max(np.abs(x)) + 1e-9
    return x * (peak / m)


def smooth_noise(n, rate):
    """rate Hz civarında yavaşça değişen -1..1 gürültü."""
    k = max(2, int(n / SR * rate) + 2)
    pts = rng.uniform(-1, 1, k)
    xi = np.linspace(0, k - 1, n)
    return np.interp(xi, np.arange(k), pts)


def pan2(x, p):
    a = (p + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], axis=1)


def reverb_ir(rt60, stereo=True, damp=5000, pre=0.012):
    n = N(rt60 * 1.1)
    e = np.exp(-np.arange(n) / SR * 6.9 / rt60)
    chans = []
    for _ in range(2 if stereo else 1):
        r = lp(white(n), damp) * e
        r = np.concatenate([np.zeros(N(pre)), r])
        r[0] = 0
        chans.append(r / np.sqrt(np.sum(r ** 2)))
    return chans


def reverb(x, wet=0.25, rt60=1.6, damp=5000):
    """Mono veya stereo girdi -> stereo çıkış (uzunluk korunur değil: kuyruk eklenir)."""
    if x.ndim == 1:
        x = np.stack([x, x], axis=1)
    irs = reverb_ir(rt60, True, damp)
    n = len(x) + len(irs[0]) - 1
    out = np.zeros((n, 2))
    out[: len(x)] += x * (1 - wet * 0.5)
    for c in range(2):
        out[:, c] += signal.fftconvolve(x[:, c], irs[c])[:n] * wet
    return out


def reverb_mono(x, wet=0.2, rt60=0.8, damp=6000):
    ir = reverb_ir(rt60, False, damp)[0]
    y = np.zeros(len(x) + len(ir) - 1)
    y[: len(x)] += x
    y += signal.fftconvolve(x, ir)[: len(y)] * wet
    return y


def loop_fold(x, L):
    """Döngü sonundan taşan kuyrukları başa ekle (dikişsiz döngü)."""
    y = x[:L].copy()
    rest = x[L:]
    i = 0
    while i < len(rest):
        m = min(L, len(rest) - i)
        y[:m] += rest[i:i + m]
        i += m
    return y


def loop_xfade(x, L, X):
    """Sürekli katmanlar için: x uzunluğu >= L+X; sonu başa çapraz geçişle karıştırılır."""
    y = x[:L].copy()
    k = np.linspace(0, 1, X)
    fi = np.sin(k * np.pi / 2)
    fo = np.cos(k * np.pi / 2)
    if y.ndim == 2:
        fi = fi[:, None]
        fo = fo[:, None]
    y[:X] = x[:X] * fi + x[L:L + X] * fo
    return y


def write(path, x, q=4):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    x = np.clip(x, -1, 1)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as f:
        tmp = f.name
    wavfile.write(tmp, SR, (x * 32767).astype(np.int16))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(q), path], check=True)
    os.unlink(tmp)


def sfx(name, x, peak=0.9, rev=None):
    x = np.asarray(x, dtype=float)
    x = fade_out(x, min(0.06, len(x) / SR * 0.15))
    if rev:
        x = reverb_mono(x, *rev)
    x = x - np.mean(x)
    x = fade_out(norm(x, peak), 0.01)
    write(os.path.join(OUT, "sfx", name + ".ogg"), x, 4)
    print("  sfx", name, "%.2fs" % (len(x) / SR))


# ---------------------------------------------------------------- ses kaynakları
VOWELS = {
    "a": [(730, 90, 1.0), (1090, 110, 0.55), (2440, 160, 0.25)],
    "o": [(570, 80, 1.0), (840, 100, 0.6), (2410, 170, 0.15)],
    "u": [(320, 70, 1.0), (870, 100, 0.25), (2240, 170, 0.08)],
    "e": [(530, 80, 1.0), (1840, 120, 0.45), (2480, 170, 0.25)],
    "ah": [(650, 110, 1.0), (1200, 140, 0.5), (2600, 200, 0.2)],
    "n": [(260, 60, 1.0), (1000, 200, 0.08), (2300, 200, 0.05)],
}


def glottal(f0):
    """f0: örnek başına frekans dizisi -> eğimli testere (ses tellerine benzer)."""
    ph = np.cumsum(f0) / SR
    saw = 2 * (ph % 1.0) - 1.0
    # spektral eğim (~ -12 dB/oktav)
    return lp(saw, 900, 1)


def formant(src, vowel, gain=1.0):
    y = np.zeros_like(src)
    for f, bw, g in VOWELS[vowel]:
        y += reson(src, f, f / bw) * g
    return y * gain


def voice(f0, vowel="a", breath=0.15, env=None, jitter=0.012):
    n = len(f0)
    f = f0 * (1 + jitter * smooth_noise(n, 30))
    src = glottal(f) + breath * bp(white(n), 400, 5000) * 0.5
    y = formant(src, vowel)
    if env is not None:
        y *= env
    return y


def contour(n, pts):
    """pts: [(zaman_oranı, değer)] -> n uzunlukta doğrusal eğri."""
    xs = [p[0] * (n - 1) for p in pts]
    ys = [p[1] for p in pts]
    return np.interp(np.arange(n), xs, ys)


def metal(freqs, decays, n, amps=None, phase_rand=True):
    t = np.arange(n) / SR
    y = np.zeros(n)
    for i, (f, d) in enumerate(zip(freqs, decays)):
        if f > SR * 0.45:
            continue
        a = 1.0 if amps is None else amps[i]
        y += a * np.sin(2 * np.pi * f * t + (rng.uniform(0, 6.28) if phase_rand else 0)) * np.exp(-t / d)
    return y


def thud(n, f_hi, f_lo, tau, drop=0.03):
    t = np.arange(n) / SR
    f = f_lo + (f_hi - f_lo) * np.exp(-t / drop)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / tau)


def wood_body(n, freqs=(220, 480, 960, 1700), taus=(0.09, 0.06, 0.04, 0.025), q=12):
    exc = np.zeros(n)
    k = N(0.004)
    exc[:k] = white(k) * np.linspace(1, 0, k)
    y = np.zeros(n)
    for f, ta in zip(freqs, taus):
        y += reson(exc, f, q) * 1.0
    return y * expdec(n, max(taus) * 1.5)


def grains(n, rate, lo, hi, tau=0.003, amp_env=None):
    """Rastgele kısa çıtırtılar (çakıl, ateş, çiğneme)."""
    imp = np.zeros(n)
    k = rng.poisson(rate * n / SR)
    idx = rng.integers(0, n, k)
    imp[idx] = rng.uniform(-1, 1, k) * rng.uniform(0.2, 1.0, k) ** 2
    ir = white(N(tau * 5)) * expdec(N(tau * 5), tau)
    y = signal.fftconvolve(imp, ir)[:n]
    y = bp(y, lo, hi)
    if amp_env is not None:
        y *= amp_env
    return y


def whoosh(dur, f0, f1, f2, peak=0.55, low=0.0):
    n = N(dur)
    x = white(n)
    t = np.arange(n) / SR

    def fc(ts):
        u = np.clip(ts / dur, 0, 1)
        return np.where(u < peak, f0 + (f1 - f0) * (u / peak), f1 + (f2 - f1) * ((u - peak) / (1 - peak)))

    y = tv_band(x, fc, 0.5)
    u = t / dur
    env = np.where(u < peak, (u / peak) ** 2, ((1 - u) / (1 - peak)) ** 1.5)
    y *= env
    if low > 0:
        y += lp(white(n), 250) * env * low
    return y


# ---------------------------------------------------------------- çalgılar
def pluck(f, dur=2.4, vel=1.0, bright=0.6, pos=0.2, decay=2.2):
    """Lir teli (modal sentez)."""
    n = N(dur)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for k in range(1, 18):
        fk = f * k * (1 + 0.0003 * k * k)
        if fk > 15000:
            break
        amp = (abs(np.sin(np.pi * k * pos)) + 0.05) / k ** (1.35 - 0.5 * bright)
        t60 = decay / (1 + 0.35 * (k - 1) ** 1.25)
        y += amp * np.sin(2 * np.pi * fk * t + rng.uniform(0, 6.28)) * np.exp(-t * 6.9 / t60)
    y *= att(n, 0.002)
    k = N(0.012)
    y[:k] += bp(white(k), 1500, 6000) * np.linspace(0.25, 0, k) * bright
    # gövde rezonansı
    y = y + 0.25 * reson(y, 240, 3) + 0.15 * reson(y, 560, 4)
    return fade_out(y * vel, 0.05)


def reed_line(notes, total, vib=5.2, bright=1.0, nasal=1.0, breath=0.05, drone=False):
    """Aulos (çift kamışlı nefesli). notes: [(başlangıç, süre, frekans, şiddet)]"""
    n = N(total)
    f = np.zeros(n)
    amp = np.zeros(n)
    vibd = np.zeros(n)
    last_f = notes[0][2] if notes else 220.0
    for (st, du, fr, v) in notes:
        i0 = N(st)
        i1 = min(n, N(st + du))
        if i0 >= n:
            continue
        m = i1 - i0
        g = min(m, N(0.035))
        seg = np.full(m, fr)
        if not drone:
            seg[:g] = np.linspace(last_f, fr, g) if abs(last_f - fr) / fr < 0.5 else fr
        f[i0:i1] = seg
        a = np.full(m, v)
        ka = min(m, N(0.04))
        kr = min(m, N(0.07))
        a[:ka] *= np.linspace(0.15, 1, ka)
        a[-kr:] *= np.linspace(1, 0.25 if not drone else 1.0, kr)
        amp[i0:i1] = np.maximum(amp[i0:i1], a)
        vd = np.clip((np.arange(m) / SR - 0.22) / 0.3, 0, 1) * 0.006
        vibd[i0:i1] = vd
        last_f = fr
    # boşlukları önceki frekansla doldur (faz sürekliliği)
    mask = f == 0
    if mask.any():
        idx = np.where(~mask, np.arange(n), 0)
        np.maximum.accumulate(idx, out=idx)
        f = f[idx]
        f[f == 0] = notes[0][2] if notes else 220.0
    amp = lp(amp, 30, 1)
    t = np.arange(n) / SR
    fv = f * (1 + vibd * np.sin(2 * np.pi * vib * t + 0.3 * smooth_noise(n, 2)))
    ph = 2 * np.pi * np.cumsum(fv) / SR
    y = np.zeros(n)
    for k in range(1, 16):
        w = (1.0 if k % 2 else 0.55) / k ** (1.0 / bright)
        y += w * np.sin(k * ph) * (fv * k < 15000)
    y = y * 0.6 + nasal * (reson(y, 1150, 2.5) * 0.7 + reson(y, 2700, 4) * 0.25)
    y += breath * bp(white(n), 1500, 6000) * 2.0
    return y * amp


def horn_note(f, dur, vel=1.0, scoop=True, rel=0.18):
    """Cornu / buccina (bronz boru)."""
    n = N(dur + rel)
    t = np.arange(n) / SR
    env = np.clip(t / 0.07, 0, 1) ** 1.5
    env *= np.where(t < dur, 1.0, np.exp(-(t - dur) / (rel / 3)))
    env *= 0.85 + 0.15 * np.clip(t / max(dur, 0.1), 0, 1)
    fr = f * (1 - (0.035 * np.exp(-t / 0.05) if scoop else 0)) * (1 + 0.003 * np.sin(2 * np.pi * 4.8 * t) * np.clip((t - 0.3) / 0.4, 0, 1))
    ph = 2 * np.pi * np.cumsum(fr) / SR
    y = np.zeros(n)
    b = np.clip(env * vel, 0, 1)
    for k in range(1, 22):
        if f * k > 14000:
            break
        y += (1 / k) * b ** (0.45 * (k - 1)) * np.sin(k * ph)
    y = lp(y, 5000) * env * vel
    y += reson(y, 600, 1.5) * 0.3
    return y


def drum(kind, vel=1.0):
    if kind == "low":
        n = N(0.6)
        y = thud(n, 130, 68, 0.32, 0.04) + 0.35 * thud(n, 200, 150, 0.12, 0.03)
        y += bp(white(n), 150, 1200) * expdec(n, 0.018) * 0.5
    elif kind == "deep":
        n = N(1.1)
        y = thud(n, 95, 45, 0.6, 0.06) + 0.25 * thud(n, 160, 90, 0.2, 0.05)
        y += bp(white(n), 100, 800) * expdec(n, 0.03) * 0.6
    elif kind == "mid":
        n = N(0.35)
        y = thud(n, 230, 160, 0.15, 0.02) * 0.9
        y += bp(white(n), 400, 2500) * expdec(n, 0.015) * 0.6
    else:  # tek (kenar)
        n = N(0.12)
        y = bp(white(n), 1800, 7000) * expdec(n, 0.018) * 0.8 + np.sin(2 * np.pi * 680 * tt(0.12)) * expdec(n, 0.03) * 0.4
    return y * vel


def jingle(vel=1.0):
    n = N(0.25)
    fs = rng.uniform(4500, 11000, 8)
    y = metal(fs, rng.uniform(0.04, 0.12, 8), n) + hp(white(n), 6000) * expdec(n, 0.03) * 0.8
    return y * vel * 0.5


def cymbal(vel=1.0, dur=2.5):
    n = N(dur)
    fs = rng.uniform(2500, 11000, 24)
    y = metal(fs, rng.uniform(0.4, 1.4, 24), n) * 0.5 + hp(white(n), 4000) * expdec(n, 0.5) * 1.2
    return y * vel * 0.4


# ---------------------------------------------------------------- müzik altyapısı
SCALES = {
    "phryg": [0, 1, 3, 5, 7, 8, 10],
    "dorian": [0, 2, 3, 5, 7, 9, 10],
    "aeol": [0, 2, 3, 5, 7, 8, 10],
    "mixo": [0, 2, 4, 5, 7, 9, 10],
    "hijaz": [0, 1, 4, 5, 7, 8, 10],
}
D4 = 293.66


def dfreq(deg, scale, base=D4):
    o, i = divmod(int(deg), 7)
    return base * 2 ** ((12 * o + SCALES[scale][i]) / 12)


def parse(mel):
    out = []
    for tok in mel.replace("|", " ").split():
        d, l = tok.split(":")
        out.append((None if d == "r" else float(d), float(l)))
    return out


class Song:
    def __init__(self, tempo, beats, scale, tail=4.0):
        self.bt = 60.0 / tempo
        self.L = N(beats * self.bt)
        self.scale = scale
        self.buf = np.zeros((self.L + N(tail), 2))
        self.sus = np.zeros((self.L + N(tail), 2))  # sürekli katman (çapraz geçişli döngü)

    def b2s(self, b):
        return b * self.bt

    def add(self, x, beat, pan=0.0, gain=1.0, sustained=False):
        tgt = self.sus if sustained else self.buf
        i = N(self.b2s(beat))
        if i >= len(tgt):
            return
        s = pan2(x, pan) * gain
        m = min(len(s), len(tgt) - i)
        tgt[i:i + m] += s[:m]

    def melody(self, mel, start_beat, octave_base=D4, pan=0.1, gain=1.0, vel=1.0, transpose=0, **kw):
        notes = []
        b = start_beat
        for d, l in parse(mel):
            if d is not None:
                notes.append((self.b2s(b), self.b2s(l) * 0.96, dfreq(d + transpose, self.scale, octave_base), vel))
            b += l
        if not notes:
            return b
        st = notes[0][0]
        rel = [(s - st, du, fr, v) for (s, du, fr, v) in notes]
        y = reed_line(rel, rel[-1][0] + rel[-1][1] + 0.3, **kw)
        self.add(y, st / self.bt, pan, gain)
        return b

    def horns(self, mel, start_beat, base=D4 / 2, pan=0.0, gain=1.0, vel=0.9, harmony=None):
        b = start_beat
        for d, l in parse(mel):
            if d is not None:
                y = horn_note(dfreq(d, self.scale, base), self.b2s(l) * 0.92, vel)
                if harmony is not None:
                    y = y + 0.6 * horn_note(dfreq(d + harmony, self.scale, base), self.b2s(l) * 0.92, vel * 0.85)
                self.add(y, b, pan, gain)
            b += l
        return b

    def render(self, wet=0.3, rt60=2.2, sus_xfade=1.5):
        L = self.L
        ev = reverb(self.buf, wet, rt60)
        ev = loop_fold(ev, L)
        if np.any(self.sus):
            s = reverb(self.sus, wet * 0.6, rt60)
            s = loop_xfade(s, L, N(sus_xfade))
            ev = ev + s
        return ev


def master(x, rms_db=-18.0, peak=0.85):
    """RMS'e göre seviye + yumuşak tepe sınırlayıcı (aşırı sıkıştırmadan)."""
    from scipy.ndimage import maximum_filter1d
    r = np.sqrt(np.mean(x ** 2)) + 1e-9
    x = x * (10 ** (rms_db / 20) / r)
    thr = peak * 0.9
    a = np.max(np.abs(x), axis=1) if x.ndim == 2 else np.abs(x)
    env = maximum_filter1d(a, N(0.008))
    env = signal.lfilter([1 - 0.9995], [1, -0.9995], env)  # ~45 ms bırakma
    env = np.maximum(env, maximum_filter1d(a, N(0.004)))
    g = np.minimum(1.0, thr / np.maximum(env, 1e-9))
    x = x * (g[:, None] if x.ndim == 2 else g)
    m = np.max(np.abs(x))
    if m > peak:
        x *= peak / m
    return x


def lyre_bar(song, beat, root, pattern, base, vel=0.6, pan=-0.3, step=0.5, bright=0.55, decay=2.0):
    for j, off in enumerate(pattern):
        if off is None:
            continue
        v = vel * (1.0 if j == 0 else 0.75)
        song.add(pluck(dfreq(root + off, song.scale, base), 2.2, v, bright, decay=decay), beat + j * step, pan, 1.0)


def drone(song, degs, base, gain=0.12):
    tot = song.L / SR + 2.0
    for k, d in enumerate(degs):
        y = reed_line([(0, tot, dfreq(d, song.scale, base), 1.0)], tot, vib=4.0, bright=0.7, nasal=0.6, breath=0.02, drone=True)
        song.add(y * (1 + 0.15 * smooth_noise(len(y), 0.2)), 0, (-0.2 if k % 2 else 0.2), gain, sustained=True)


# ---------------------------------------------------------------- müzik parçaları
def music_menu():
    s = Song(66, 64, "phryg")
    drone(s, [0, 4], D4 / 2, 0.1)
    roots = [0, 0, 0, 1, 0, 0, 2, 3, 1, 0, -2, 3, 1, 0, 1, 0]
    for b, r in enumerate(roots):
        pat = [-7, 0, 4, 7, 9, 7, 4, 2] if b >= 2 else [-7, None, 4, None, 7, None, 4, None]
        lyre_bar(s, b * 4, r, pat, D4 / 2, 0.55, -0.35)
        if b >= 2:
            s.add(drum("low", 0.8), b * 4, 0, 0.9)
            s.add(drum("tek", 0.35), b * 4 + 2.5, 0.1, 0.9)
            s.add(drum("low", 0.45), b * 4 + 3, 0, 0.9)
        else:
            s.add(drum("low", 0.5), b * 4, 0, 0.9)
    for b in (2, 10):
        s.add(cymbal(0.35), b * 4, 0.3)
    A = "4:2 3:1 2:1 | 1:1.5 2:0.5 1:1 0:1 | 1:2 2:1 3:1 | 4:4"
    Bm = "4:1 5:1 6:2 | 5:1 4:1 3:2 | 2:1 3:1 1:1 2:1 | 0:4"
    A2 = "7:2 6:1 5:1 | 4:1.5 5:0.5 4:1 3:1 | 2:1 1:1 2:1 3:1 | 1:2 0:2"
    s.melody(A, 8, gain=0.55)
    s.melody(Bm, 24, gain=0.55)
    s.melody(A2, 40, gain=0.55)
    return master(s.render(0.35, 2.6))


def music_ludus():
    s = Song(96, 96, "aeol")
    roots = [0, 0, -2, -1, 0, 0, -2, -1, 3, 3, -2, -2, 4, 4, 0, 0, 3, -2, 4, 0, 0, 0, -2, -1]
    for b, r in enumerate(roots):
        B = b * 4
        lyre_bar(s, B, r, [0, 4, 7, 4, 0, 4, 7, 4], D4 / 2, 0.45, -0.35, bright=0.45, decay=1.2)
        s.add(drum("low", 1.0), B, 0)
        s.add(drum("tek", 0.5), B + 1, 0.15)
        s.add(drum("tek", 0.35), B + 1.5, 0.15)
        s.add(drum("low", 0.75), B + 2, 0)
        s.add(drum("low", 0.55), B + 2.5, 0)
        if b % 4 == 3:
            for k in range(4):
                s.add(drum("mid", 0.4 + 0.12 * k), B + 3 + k * 0.25, -0.1)
        else:
            s.add(drum("tek", 0.55), B + 3, 0.15)
            s.add(drum("tek", 0.3), B + 3.5, 0.15)
        if b % 4 == 0:
            s.add(horn_note(dfreq(r, "aeol", D4 / 4), s.b2s(3.5), 0.55), B, 0, 0.45)
    M1 = "0:1 2:1 4:2 | 3:1 2:0.5 3:0.5 4:2 | 5:1 4:1 3:1 2:1 | 1:2 0:2"
    M2 = "3:1.5 4:0.5 5:2 | 4:1 3:1 2:2 | 5:1.5 6:0.5 7:2 | 6:1 5:1 4:2"
    M3 = "4:2 6:1 4:1 | 3:1 2:1 1:2 | 0:1 1:1 2:1 4:1 | 0:4"
    s.melody(M1, 16, gain=0.5)
    s.melody(M2, 32, gain=0.5)
    s.melody(M3, 48, gain=0.5)
    for k, r in enumerate([3, -2, 4, 0]):
        s.horns("%d:1 %d:1 %d:2" % (r, r + 4, r + 7), 64 + k * 4, D4 / 2, 0.1, 0.55)
    s.melody(M1, 80, gain=0.5)
    s.add(cymbal(0.3), 0, 0.3)
    s.add(cymbal(0.3), 64, 0.3)
    return master(s.render(0.28, 2.0))


def music_town():
    s = Song(112, 96, "mixo")
    roots = [0, -1, 0, -1, 0, -1, 0, 0, 0, 3, -1, 0, 0, -1, 0, 0, 0, 3, -1, 0, 3, -1, 0, -1]
    for b, r in enumerate(roots):
        B = b * 4
        lyre_bar(s, B, r, [0, 2, 4, 2, 7, 4, 2, 4], D4 / 2, 0.42, -0.4, bright=0.75, decay=1.4)
        s.add(drum("low", 0.85), B, 0)
        s.add(drum("tek", 0.4), B + 0.75, 0.2)
        s.add(drum("tek", 0.5), B + 1.5, 0.2)
        s.add(drum("low", 0.6), B + 2, 0)
        s.add(drum("tek", 0.4), B + 2.75, 0.2)
        s.add(drum("tek", 0.5), B + 3.5, 0.2)
        for o in (0.5, 1.5, 2.5, 3.5):
            s.add(jingle(0.5), B + o, 0.45)
    T1 = "4:0.5 5:0.5 4:0.5 3:0.5 2:1 0:1 | 1:0.5 2:0.5 3:0.5 4:0.5 3:1 1:1 | 2:0.5 3:0.5 4:0.5 6:0.5 7:1 4:1 | 3:0.5 2:0.5 1:0.5 2:0.5 0:2"
    T2 = "7:1 6:0.5 5:0.5 4:1 2:1 | 3:1 4:0.5 3:0.5 2:1 0:1 | 6:1 5:0.5 4:0.5 3:1 1:1 | 2:1 1:0.5 -1:0.5 0:2"
    s.melody(T1, 16, gain=0.45, vib=6.0, bright=1.2)
    s.melody(T2, 32, gain=0.45, vib=6.0, bright=1.2)
    s.melody(T1, 48, gain=0.45, vib=6.0, bright=1.2, transpose=7)
    s.melody(T2, 64, gain=0.45, vib=6.0, bright=1.2)
    return master(s.render(0.22, 1.6), -18.0)


def music_arena():
    s = Song(132, 128, "hijaz")
    groups = [[0, 1, 0, 0], [0, 0, 1, 0], [-1, -1, 1, 0], [0, 1, 0, 0], [0, 0, 1, 0], [-1, -1, 1, 0], [0, 1, 0, 0], [0, 0, 1, 0]]
    roots = [r for g in groups for r in g]
    for b, r in enumerate(roots):
        B = b * 4
        lyre_bar(s, B, r, [0, 7, 4, 7, 0, 7, 4, 7], D4 / 2, 0.35, -0.4, bright=0.8, decay=0.9)
        s.add(drum("deep", 1.0 if b % 2 == 0 else 0.75), B, 0)
        for k in range(16):
            acc = 0.45 if k % 4 == 0 else (0.25 if k % 2 == 0 else 0.15)
            s.add(drum("tek", acc), B + k * 0.25, 0.2 if k % 2 else -0.2)
        s.add(drum("low", 0.8), B + 1.5, 0)
        s.add(drum("low", 0.9), B + 2, 0)
        s.add(drum("mid", 0.6), B + 2.5, -0.15)
        s.add(drum("low", 0.85), B + 3, 0)
        s.add(drum("mid", 0.55), B + 3.5, 0.15)
        if b % 8 == 0:
            s.add(cymbal(0.55, 3.0), B, 0.25)
    fan = "0:2 4:1 7:1 | 7:3 r:1 | 4:2 5:1 4:1 | 1:2 0:2"
    H1 = "0:0.5 1:0.5 2:0.5 3:0.5 4:1 3:0.5 2:0.5 | 1:1 2:0.5 1:0.5 0:2 | 4:0.5 5:0.5 6:0.5 5:0.5 4:1 2:1 | 3:0.5 2:0.5 1:0.5 2:0.5 0:2"
    H2 = "7:1 6:0.5 5:0.5 4:1 4:0.5 5:0.5 | 6:1 5:0.5 4:0.5 3:2 | 2:0.5 3:0.5 4:0.5 3:0.5 2:0.5 1:0.5 2:1 | 1:2 0:2"
    s.horns(fan, 0, D4 / 2, 0.0, 0.6, harmony=-3)
    s.melody(H1, 16, gain=0.5, vib=6.5, bright=1.3)
    s.melody(H2, 32, gain=0.5, vib=6.5, bright=1.3)
    s.horns(fan, 48, D4 / 2, 0.0, 0.6, harmony=-3)
    s.melody(H1, 64, gain=0.5, vib=6.5, bright=1.3, transpose=7)
    s.melody(H2, 80, gain=0.5, vib=6.5, bright=1.3)
    s.horns(fan, 96, D4 / 2, 0.0, 0.6, harmony=-3)
    s.melody(H1, 112, gain=0.5, vib=6.5, bright=1.3)
    return master(s.render(0.25, 2.4), -15.5)


def music_victory():
    s = Song(100, 16, "mixo", tail=3.5)
    s.horns("0:1 2:0.5 4:0.5 7:2 | 6:1 7:1 9:2 | 7:1 4:1 7:1 9:1 | 7:4", 0, D4 / 2, 0.0, 0.7, harmony=-2)
    for b in range(4):
        s.add(drum("deep", 0.9), b * 4, 0)
        s.add(drum("low", 0.7), b * 4 + 2, 0)
        lyre_bar(s, b * 4, [0, 3, -1, 0][b], [0, 2, 4, 7, 4, 7, 9, 7], D4 / 2, 0.4, -0.4, bright=0.8, decay=1.5)
    for k in range(8):
        s.add(drum("mid", 0.3 + k * 0.07), 11 + k * 0.125, 0)
    s.add(cymbal(0.7, 3.0), 12, 0.2)
    s.add(drum("deep", 1.0), 12, 0)
    y = reverb(s.buf, 0.3, 2.4)
    return master(y, -15.0)


# ---------------------------------------------------------------- kalabalık
def crowd(dur, nvoices, f_lo, f_hi, env, excite=1.0, noise_amt=0.6, syll=0.0, vowels=("a", "o", "e")):
    """Çok sesli kalabalık. env: zaman oranı -> genlik eğrisi noktaları."""
    n = N(dur)
    groups = {v: np.zeros(n) for v in vowels}
    t = np.arange(n) / SR
    E = contour(n, env)
    for _ in range(nvoices):
        f0 = rng.uniform(f_lo, f_hi)
        c = f0 * (1 + 0.12 * excite * smooth_noise(n, rng.uniform(0.5, 2.0)) + 0.03 * smooth_noise(n, 8))
        src = glottal(c)
        st = rng.uniform(-0.1, 0.25) * dur
        ve = np.clip((t - st) / (0.15 + rng.uniform(0, 0.3)), 0, 1) * (0.5 + 0.5 * rng.uniform())
        ve *= 0.7 + 0.3 * smooth_noise(n, rng.uniform(1, 4))
        if syll > 0:
            ph = np.cumsum(np.full(n, rng.uniform(3, 6))) / SR + rng.uniform()
            ve *= np.clip(np.sin(2 * np.pi * ph) * 1.5 + syll, 0, 1)
        groups[vowels[rng.integers(len(vowels))]] += src * ve
    y = np.zeros(n)
    for v, g in groups.items():
        y += formant(g, v)
    y /= np.sqrt(nvoices)
    y += bp(pink(n), 300, 4000) * noise_amt * 0.8
    return y * E


# ---------------------------------------------------------------- SFX
def gen_sfx():
    print("SFX")
    # arayüz tıkı (tahta)
    n = N(0.08)
    exc = np.zeros(n)
    exc[:N(0.002)] = 1
    sfx("ui_click", reson(exc, 1900, 9) * expdec(n, 0.02) + 0.5 * reson(exc, 3400, 12) * expdec(n, 0.012), 0.5)

    # sikke
    n = N(0.7)
    y = np.zeros(n)
    for k, at in enumerate([0.0, 0.07, 0.15]):
        f = rng.uniform(2300, 3300)
        x = metal(f * np.array([1, 2.76, 5.4, 8.93]), [0.25, 0.15, 0.08, 0.05], N(0.5), [1, 0.6, 0.35, 0.2])
        place(y, x * att(len(x), 0.001), at, 1 - 0.25 * k)
    sfx("coin", y, 0.7)

    # lir: görev / nitelik / seviye
    sfx("task_done", reverb(sum_at([(pluck(D4, 1.8, 0.8, 0.7), 0), (pluck(D4 * 1.5, 1.8, 0.8, 0.7), 0.12), (pluck(D4 * 2, 2.0, 0.9, 0.7), 0.24)]), 0.25, 1.5)[:, 0], 0.8)
    sfx("stat_up", reverb(sum_at([(pluck(D4 * 1.5, 1.6, 0.8, 0.7), 0), (pluck(D4 * 2, 1.8, 0.9, 0.7), 0.1)]), 0.25, 1.4)[:, 0], 0.75)
    arp = [(pluck(D4 * 2 ** (s / 12), 2.0, 0.85, 0.75), i * 0.08) for i, s in enumerate([0, 4, 7, 12, 16, 19])]
    hn = horn_note(D4, 1.3, 0.8) + 0.7 * horn_note(D4 * 1.5, 1.3, 0.75)
    lv = sum_at(arp + [(hn * 0.6, 0.35), (cymbal(0.4, 2.0), 0.35)])
    sfx("level_up", reverb(lv, 0.3, 2.0)[:, 0], 0.85)

    # adımlar (kum/çakıl)
    for i in range(1, 5):
        n = N(0.16)
        e = att(n, 0.004) * expdec(n, 0.045)
        y = grains(n, 900, 500, 5000, 0.002) * e * 1.5 + thud(n, 110, 70, 0.03) * 0.6 + bp(white(n), 200, 1500) * e * 0.4
        sfx("step_%d" % i, y, 0.8)
    n = N(0.35)
    sfx("land", thud(n, 120, 55, 0.09) + grains(n, 1500, 400, 4000, 0.002) * expdec(n, 0.08) * 1.5, 0.85)
    n = N(0.3)
    hup = voice(contour(N(0.14), [(0, 150), (1, 130)]), "ah", 0.6, att(N(0.14), 0.01) * expdec(N(0.14), 0.05))
    y = np.zeros(n)
    place(y, hup, 0, 0.6)
    place(y, bp(white(n), 800, 4000) * expdec(n, 0.06) * 0.3, 0)
    sfx("jump", y, 0.6)
    y = whoosh(0.32, 300, 900, 400, 0.4)
    y[: N(0.25)] += grains(N(0.25), 1200, 500, 4000, 0.002) * expdec(N(0.25), 0.07) * 1.2
    sfx("dodge", y, 0.75)

    # savurmalar
    for i, (d, a, b, c) in enumerate([(0.26, 350, 1900, 700), (0.24, 450, 2200, 900), (0.28, 300, 1600, 600)], 1):
        sfx("swing_%d" % i, whoosh(d, a, b, c, 0.55), 0.8)
    for i, (d, a, b, c) in enumerate([(0.45, 220, 1300, 450), (0.5, 200, 1100, 400)], 1):
        sfx("swing_heavy_%d" % i, whoosh(d, a, b, c, 0.6, 0.6), 0.85)
    sfx("whoosh", whoosh(0.55, 250, 1000, 300, 0.5), 0.7)

    # kalkana darbe
    for i in range(1, 4):
        n = N(0.45)
        wb = wood_body(n, (rng.uniform(170, 230), rng.uniform(420, 520), rng.uniform(880, 1050), 1700), (0.1, 0.07, 0.045, 0.03), 10)
        mt = metal(rng.uniform(1200, 1500) * np.array([1, 1.62, 2.3, 3.1, 4.4]), [0.12, 0.09, 0.07, 0.05, 0.03], n, [0.5, 0.4, 0.3, 0.2, 0.1])
        y = wb * 1.0 + mt * 0.25 + thud(n, 120, 70, 0.06) * 0.6
        sfx("block_%d" % i, y, 0.9, (0.15, 0.5))
    # savuşturma: çelik çeliğe
    for i in range(1, 3):
        n = N(1.8)
        f = rng.uniform(1000, 1250)
        mt = metal(f * np.array([1, 1.48, 2.03, 2.71, 3.6, 4.4, 5.9]), [0.9, 0.7, 0.55, 0.4, 0.3, 0.22, 0.15], n, [1, 0.8, 0.7, 0.5, 0.4, 0.3, 0.2])
        sh = hp(white(N(0.2)), 4000) * expdec(N(0.2), 0.05) * 0.7
        y = mt * att(n, 0.001)
        place(y, sh, 0, 1.0)
        sfx("parry_%d" % i, y, 0.9, (0.25, 0.9))
    # kalkan kırılması
    n = N(0.9)
    y = wood_body(n, (150, 340, 700, 1400), (0.15, 0.1, 0.07, 0.05), 6) * 1.2
    y += grains(n, 400, 1500, 9000, 0.002) * expdec(n, 0.12) * 2.0
    y += metal([900, 1400, 2100], [0.3, 0.2, 0.15], n, [0.4, 0.3, 0.2]) * 0.4 + thud(n, 100, 45, 0.15)
    sfx("guard_break", y, 0.95, (0.2, 0.8))
    n = N(0.3)
    y = thud(n, 280, 220, 0.04) * 0.7 + bp(white(n), 600, 4000) * contour(n, [(0, 0), (0.1, 1), (1, 0)]) * 0.3
    sfx("shield_up", y, 0.7)

    # ete darbe
    for i in range(1, 4):
        n = N(0.3)
        y = thud(n, rng.uniform(120, 160), 60, 0.06) * 1.0
        y += bp(white(n), 700, 3500) * expdec(n, 0.02) * 0.9
        y += bp(white(n), 300, 1200) * expdec(n, 0.07) * smooth_noise(n, 60) * 0.4
        sfx("flesh_hit_%d" % i, y, 0.9)
    n = N(0.8)
    y = thud(n, 90, 45, 0.18) * 1.0 + grains(n, 2000, 400, 5000, 0.002) * expdec(n, 0.2) * 1.4
    for at in (0.05, 0.12, 0.2):
        place(y, metal(rng.uniform(1800, 3000) * np.array([1, 2.4, 3.9]), [0.06, 0.04, 0.03], N(0.2), [0.3, 0.2, 0.1]), at)
    sfx("fall", y, 0.9)

    # ahşap kazık / dönen direk
    for i in range(1, 4):
        n = N(0.35)
        y = wood_body(n, (rng.uniform(260, 340), rng.uniform(700, 800), rng.uniform(1400, 1600), 2600), (0.12, 0.08, 0.05, 0.03), 14)
        y += thud(n, 180, 110, 0.05) * 0.5
        sfx("wood_hit_%d" % i, y, 0.9)
    n = N(1.0)
    rate = contour(n, [(0, 25), (0.3, 55), (0.7, 40), (1, 20)])
    ph = np.cumsum(rate) / SR
    imp = np.zeros(n)
    imp[1:][np.diff(np.floor(ph)) > 0] = 1
    imp *= rng.uniform(0.5, 1, n)
    y = reson(imp, 480, 20) + 0.7 * reson(imp, 1150, 25) + 0.4 * reson(imp, 2300, 30)
    y *= contour(n, [(0, 0), (0.15, 1), (0.85, 1), (1, 0)])
    sfx("wood_creak", y, 0.7)

    # insan sesleri
    for i, (f0a, f0b, vw, d) in enumerate([(200, 120, "a", 0.42), (180, 110, "ah", 0.36), (220, 140, "a", 0.5)], 1):
        n = N(d)
        env = att(n, 0.008) * contour(n, [(0, 1), (0.6, 0.8), (1, 0)])
        y = voice(contour(n, [(0, f0a), (0.25, f0a * 0.95), (1, f0b)]), vw, 0.35, env)
        sfx("hurt_%d" % i, y, 0.85)
    for i, (f0a, f0b, d) in enumerate([(120, 160, 0.45), (110, 145, 0.5)], 1):
        n = N(d)
        env = contour(n, [(0, 0), (0.1, 1), (0.7, 1), (1, 0)])
        a = voice(contour(n, [(0, f0a), (1, f0b)]), "n", 0.3, env) * 0.7
        b = voice(contour(n, [(0, f0a), (1, f0b)]), "ah", 0.4, env * contour(n, [(0, 0), (0.4, 0), (0.6, 1), (1, 1)]))
        sfx("effort_%d" % i, a + b, 0.8)
    for i, (f0, vw) in enumerate([(105, "o"), (95, "u")], 1):
        n = N(0.28)
        y = voice(contour(n, [(0, f0 * 1.1), (1, f0 * 0.85)]), vw, 0.3, att(n, 0.01) * expdec(n, 0.12))
        sfx("grunt_%d" % i, y, 0.75)
    # nefes nefese
    y = np.zeros(N(2.2))
    for k, (at, d, inhale) in enumerate([(0, 0.45, False), (0.5, 0.38, True), (1.0, 0.45, False), (1.5, 0.4, True)]):
        n = N(d)
        e = contour(n, [(0, 0), (0.3, 1), (1, 0)]) * (0.7 if inhale else 1.0)
        src = bp(white(n), 300, 6000)
        b = formant(src, "ah" if not inhale else "e") * e
        b += voice(np.full(n, 115.0), "ah", 0.0, e * 0.12) if not inhale else 0
        place(y, b, at)
    sfx("exhausted", y, 0.7)

    # boru (cornu)
    seq = [(D4 / 2, 0.9, 0), (D4 * 0.75, 0.55, 0.95), (D4, 1.6, 1.55)]
    y = sum_at([(horn_note(f, d, 1.0), at) for f, d, at in seq])
    sfx("horn", reverb(y, 0.35, 2.8)[:, 0], 0.9)
    sfx("horn_short", reverb(horn_note(D4 * 0.75, 0.8, 0.9), 0.3, 2.0)[:, 0], 0.85)

    # kalabalık
    sfx("cheer_small", reverb_mono(crowd(2.0, 22, 160, 300, [(0, 0), (0.15, 1), (0.6, 0.8), (1, 0)], 1.0, 0.4), 0.3, 1.2), 0.8)
    sfx("cheer", reverb_mono(crowd(3.2, 55, 170, 330, [(0, 0), (0.1, 1), (0.6, 0.85), (1, 0)], 1.2, 0.6), 0.35, 1.6), 0.85)
    sfx("crowd_roar", reverb_mono(crowd(4.5, 90, 190, 380, [(0, 0), (0.08, 1), (0.5, 0.95), (1, 0)], 1.5, 0.9), 0.4, 2.0), 0.9)
    y = crowd(1.0, 40, 150, 250, [(0, 0), (0.08, 1), (0.35, 0.7), (1, 0)], 0.6, 0.3, 0, ("a", "e"))
    sfx("crowd_shout", reverb_mono(y, 0.35, 1.6), 0.85)
    n = N(1.5)
    y = crowd(1.5, 40, 180, 280, [(0, 0), (0.25, 1), (1, 0)], 0.4, 0.2, 0, ("o", "u"))
    y += formant(bp(white(n), 300, 5000), "o") * contour(n, [(0, 0), (0.2, 1), (1, 0)]) * 0.5
    sfx("crowd_gasp", reverb_mono(y, 0.35, 1.6), 0.8)

    # su
    n = N(1.4)
    y = bp(white(n), 800, 6000) * contour(n, [(0, 0), (0.05, 1), (0.7, 0.6), (1, 0)]) * 0.4
    for _ in range(70):
        d = rng.uniform(0.008, 0.03)
        m = N(d)
        f0 = rng.uniform(350, 1400)
        ch = np.sin(2 * np.pi * np.cumsum(contour(m, [(0, f0), (1, f0 * rng.uniform(1.4, 2.2))])) / SR) * expdec(m, d / 2)
        place(y, ch, rng.uniform(0, 1.15), rng.uniform(0.2, 0.7))
    sfx("water", y, 0.75)

    # yemek: çiğneme
    y = np.zeros(N(1.2))
    for k in range(4):
        n = N(0.18)
        c = grains(n, 2500, 1200, 8000, 0.0015) * contour(n, [(0, 0), (0.2, 1), (1, 0)]) * 1.5
        place(y, c + bp(white(n), 200, 900) * contour(n, [(0, 0), (0.3, 1), (1, 0)]) * 0.15, 0.05 + k * 0.28)
    sfx("eat", y, 0.6)
    # içmek: yudum
    y = np.zeros(N(1.6))
    for k in range(3):
        n = N(0.12)
        g = np.sin(2 * np.pi * np.cumsum(contour(n, [(0, 260), (1, 120)])) / SR) * contour(n, [(0, 0), (0.2, 1), (1, 0)])
        g += bp(white(n), 400, 2000) * expdec(n, 0.02) * 0.3
        place(y, g, 0.05 + k * 0.33)
    n = N(0.45)
    place(y, formant(bp(white(n), 300, 5000), "ah") * contour(n, [(0, 0), (0.2, 1), (1, 0)]) * 0.5, 1.1)
    sfx("drink", y, 0.6)
    # sargı bezi
    n = N(0.9)
    y = bp(white(n), 1200, 7000) * np.clip(smooth_noise(n, 40) + 0.2, 0, 1) * contour(n, [(0, 0), (0.1, 1), (0.45, 1), (0.5, 0.2), (0.6, 0.6), (1, 0)])
    sfx("bandage", y, 0.6)

    # at: kişneme + burun çekme
    n = N(1.3)
    f0 = contour(n, [(0, 420), (0.12, 900), (0.3, 780), (1, 330)])
    flutter = 1 + 0.12 * np.sin(2 * np.pi * np.cumsum(contour(n, [(0, 9), (1, 14)])) / SR) * contour(n, [(0, 0), (0.25, 0.2), (0.5, 1), (1, 1)])
    y = voice(f0 * flutter, "a", 0.5, contour(n, [(0, 0), (0.05, 1), (0.7, 0.8), (1, 0)]), 0.03)
    y = hp(y, 250)
    sfx("horse_1", y, 0.75)
    n = N(0.9)
    sn = bp(white(n), 300, 2500) * contour(n, [(0, 0), (0.05, 1), (0.25, 0.3), (0.35, 0.9), (0.6, 0)]) * np.clip(smooth_noise(n, 80) * 0.5 + 0.8, 0, 1)
    nk = voice(np.full(n, 110.0), "o", 0.3, np.clip(np.sin(2 * np.pi * 9 * tt(0.9)), 0, 1) * contour(n, [(0, 0), (0.5, 0), (0.6, 1), (1, 0)])) * 0.6
    sfx("horse_2", sn + nk, 0.7)

    # değirmen taşı / ağır taş
    n = N(2.2)
    rot = 0.6 + 0.4 * np.sin(2 * np.pi * 1.4 * tt(2.2))
    y = lp(brown(n), 260) * 0.8 * rot + grains(n, 3000, 800, 4000, 0.002) * rot * 0.9
    y *= contour(n, [(0, 0), (0.1, 1), (0.9, 1), (1, 0)])
    sfx("stone_grind", y, 0.75)
    n = N(0.9)
    y = thud(n, 80, 38, 0.22) * 1.2 + grains(n, 1800, 300, 3500, 0.003) * expdec(n, 0.15) * 1.3 + lp(white(n), 400) * expdec(n, 0.08) * 0.5
    sfx("stone_drop", y, 0.95)


def sum_at(items):
    """[(sinyal, zaman)] -> tek sinyal."""
    L = max(N(at) + len(x) for x, at in items)
    y = np.zeros(L)
    for x, at in items:
        place(y, x, at)
    return y


# ---------------------------------------------------------------- ortam döngüleri
def amb_write(name, x, L, peak=0.7):
    x = loop_xfade(x, N(L), N(2.0))
    x = x - np.mean(x, axis=0)
    write(os.path.join(OUT, "amb", name + ".ogg"), norm(x, peak), 3)
    print("  amb", name)


def bird_call(kind):
    if kind == 0:  # cıvıltı dizisi
        parts = []
        for k in range(rng.integers(3, 7)):
            d = rng.uniform(0.04, 0.09)
            m = N(d)
            f0 = rng.uniform(2800, 4200)
            fr = contour(m, [(0, f0), (0.5, f0 * 1.35), (1, f0 * 0.9)])
            parts.append((np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.sin(np.pi * np.arange(m) / m) ** 2, k * (d + 0.03)))
        return sum_at(parts)
    elif kind == 1:  # ıslık
        d = rng.uniform(0.3, 0.6)
        m = N(d)
        f0 = rng.uniform(1800, 2600)
        fr = contour(m, [(0, f0), (0.4, f0 * 1.25), (1, f0 * 1.1)]) * (1 + 0.02 * np.sin(2 * np.pi * 25 * tt(d)))
        return np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.sin(np.pi * np.arange(m) / m)
    else:  # trill
        d = rng.uniform(0.4, 0.8)
        m = N(d)
        f0 = rng.uniform(3500, 5000)
        fr = f0 * (1 + 0.08 * np.sign(np.sin(2 * np.pi * 22 * tt(d))))
        return np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.sin(np.pi * np.arange(m) / m) * 0.7


def gen_amb():
    print("AMB")
    L = 40.0
    n = N(L + 2.5)
    t = np.arange(n) / SR
    # gündüz: ağustos böcekleri (Ege yazı), kuşlar, hafif rüzgar
    day = np.zeros((n, 2))
    wind = bp(pink(n), 150, 900) * (0.5 + 0.5 * smooth_noise(n, 0.15)) * 0.25
    day += pan2(wind, 0)
    for c in range(3):
        car = bp(white(n), 4200 + c * 600, 6500 + c * 500)
        pulse = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * rng.uniform(150, 220) * t))
        swell = np.clip(smooth_noise(n, rng.uniform(0.08, 0.15)) * 1.4 + 0.3, 0, 1) ** 2
        day += pan2(car * pulse * swell * 0.22, rng.uniform(-0.8, 0.8))
    for _ in range(26):
        b = bird_call(rng.integers(0, 3))
        x = np.zeros(n)
        place(x, b, rng.uniform(0, L), rng.uniform(0.05, 0.18))
        day += pan2(x, rng.uniform(-0.9, 0.9))
    amb_write("day", day, L, 0.6)

    # gece: cırcır böcekleri, baykuş, hafif rüzgar
    night = np.zeros((n, 2))
    night += pan2(bp(pink(n), 120, 600) * (0.5 + 0.5 * smooth_noise(n, 0.1)) * 0.2, 0)
    for c in range(4):
        f = rng.uniform(3800, 4800)
        per = rng.uniform(0.45, 0.8)
        g = np.zeros(n)
        burst = np.sin(2 * np.pi * f * tt(0.016)) * np.sin(np.pi * np.arange(N(0.016)) / N(0.016))
        k = rng.uniform(0, per)
        while k < L + 2.4:
            for j in range(3):
                place(g, burst, k + j * 0.03, 0.5)
            k += per * rng.uniform(0.95, 1.05)
        night += pan2(g * rng.uniform(0.4, 1.0), rng.uniform(-0.9, 0.9))
    for at in (6.0, 23.0, 34.0):
        x = np.zeros(n)
        for j, (d, gap) in enumerate([(0.35, 0.0), (0.15, 0.6), (0.4, 0.85)]):
            m = N(d)
            h = np.sin(2 * np.pi * np.cumsum(contour(m, [(0, 380), (0.3, 410), (1, 360)])) / SR) * np.sin(np.pi * np.arange(m) / m)
            place(x, h, at + gap, 0.3)
        night += pan2(lp(x, 1500), rng.uniform(-0.6, 0.6))
    amb_write("night", night, L, 0.5)

    # rüzgar
    w = np.zeros((n, 2))
    for c in range(2):
        g = tv_band(pink(n), lambda ts: 350 + 250 * np.interp(ts, np.linspace(0, L + 3, 30), rng.uniform(-1, 1, 30)), 0.6, 2048)
        w[:, c] = g * (0.4 + 0.6 * np.clip(smooth_noise(n, 0.12) + 0.4, 0, 1))
    amb_write("wind", w, L, 0.6)

    # çarşı: konuşma uğultusu + sikke şıngırtısı + uzak çekiç
    mk = np.zeros((n, 2))
    for side in (-0.6, 0.0, 0.6):
        b = crowd(L + 2.5, 10, 100, 230, [(0, 1), (1, 1)], 0.8, 0.1, 0.2)
        mk += pan2(lp(b, 3500) * 0.6, side)
    for _ in range(14):
        x = np.zeros(n)
        f = rng.uniform(2300, 3300)
        place(x, metal(f * np.array([1, 2.76, 5.4]), [0.2, 0.12, 0.07], N(0.4), [1, 0.5, 0.3]), rng.uniform(0, L), 0.08)
        mk += pan2(x, rng.uniform(-0.8, 0.8))
    for _ in range(10):
        x = np.zeros(n)
        base = rng.uniform(0, L - 2)
        for j in range(3):
            place(x, metal([1600, 2600, 4100], [0.15, 0.1, 0.06], N(0.3), [1, 0.6, 0.3]) + thud(N(0.3), 200, 150, 0.03), base + j * 0.45, 0.06)
        mk += pan2(lp(x, 3000), 0.7)
    mk += pan2(bp(pink(n), 200, 2000) * 0.08, 0)
    amb_write("market", mk, L, 0.6)

    # arena kalabalığı (sürekli uğultu + dalgalanma)
    cr = np.zeros((n, 2))
    for side in (-0.7, 0.0, 0.7):
        b = crowd(L + 2.5, 26, 140, 280, [(0, 1), (1, 1)], 0.9, 0.5, 0.3)
        sw = 0.7 + 0.3 * np.clip(smooth_noise(n, 0.08) + 0.3, 0, 1)
        cr += pan2(b * sw, side)
    cr = reverb(cr, 0.35, 2.2)[:n]
    amb_write("crowd", cr, L, 0.6)

    # ateş (mangal)
    L2 = 20.0
    n2 = N(L2 + 2.5)
    fire = lp(brown(n2), 300) * 0.5 * (0.7 + 0.3 * smooth_noise(n2, 0.5))
    fire += grains(n2, 25, 1200, 7000, 0.0015) * 3.0 + grains(n2, 4, 600, 4000, 0.004) * 4.0
    fire += bp(pink(n2), 400, 2500) * 0.08 * (0.5 + 0.5 * smooth_noise(n2, 1.0))
    st = np.stack([fire, fire * 0.9 + grains(n2, 10, 1500, 7000, 0.0015) * 1.5], axis=1)
    amb_write("fire", st, L2, 0.55)


def gen_music():
    print("MUSIC")
    for name, fn in [("menu", music_menu), ("ludus", music_ludus), ("town", music_town), ("arena", music_arena), ("victory", music_victory)]:
        y = fn()
        write(os.path.join(OUT, "music", name + ".ogg"), y, 4)
        print("  music", name, "%.1fs" % (len(y) / SR))


def gen_sfx_extra():
    """Sonradan eklenen efektler (kendi rastgele üreteciyle; eski seslerin tohumunu bozmaz)."""
    print("SFX (ek)")
    r = np.random.default_rng(2155)
    # yumruk: tok bir gövde darbesi + deri şaplağı
    for i in range(1, 4):
        n = N(0.28)
        y = thud(n, r.uniform(95, 125), 50, 0.05) * 1.1
        slap = bp(white(n), r.uniform(1200, 1600), r.uniform(4200, 5200)) * expdec(n, 0.008)
        y += slap * 0.8
        y += bp(white(n), 250, 900) * expdec(n, 0.045) * 0.35
        sfx("punch_%d" % i, y, 0.9)
    # yumruk savurma: kısa, keskin hışırtı
    for i, (d, a, b, c) in enumerate([(0.16, 600, 2600, 1100), (0.15, 700, 3000, 1300)], 1):
        sfx("swing_fist_%d" % i, whoosh(d, a, b, c, 0.4), 0.6)
    # teçhizat kuşanma: deri kayış gıcırtısı + tahta tıkırtısı
    n = N(0.7)
    y = np.zeros(n)
    cr = grains(N(0.35), 260, 900, 3500, 0.004) * contour(N(0.35), [(0, 0), (0.2, 1), (1, 0)]) * 1.4
    place(y, cr, 0.0, 1.0)
    for at, f in ((0.32, 380), (0.45, 520)):
        kn = wood_body(N(0.22), (f, f * 2.3, f * 4.1, 2600), (0.06, 0.04, 0.03, 0.02), 12)
        place(y, kn, at, 0.8)
    sfx("equip", y, 0.75)


def gen_sfx_chores():
    """Ahır ve günlük işler: tımar fırçası, çiğneme, at burnu solukları, toynak vuruşu."""
    print("SFX (işler)")
    r = np.random.default_rng(3155)
    # tımar fırçası: sert kılların deriye sürtünmesi; ileri vuruşta güçlü, dönüşte hafif
    for i in range(1, 5):
        d = r.uniform(0.42, 0.62)
        n = N(d)
        env = contour(n, [(0, 0), (0.12, 1.0), (0.7, 0.8), (1, 0)])
        hiss = bp(white(n), r.uniform(1800, 2400), r.uniform(6500, 8000)) * env
        bristle = grains(n, r.uniform(700, 1100), 2500, 7500, 0.002) * env * 0.9
        hide = bp(brown(n), 120, 600) * env * 0.5
        y = hiss * 0.7 + bristle + hide
        sfx("brush_%d" % i, y, 0.55)
    # çiğneme: yumuşak, ağız kapalı ezme + hafif çıtırtı
    for i in range(1, 4):
        n = N(0.9)
        y = np.zeros(n)
        for k in range(3):
            at = k * 0.28 + r.uniform(0, 0.04)
            m = N(0.2)
            e = contour(m, [(0, 0), (0.2, 1), (1, 0)])
            mush = lp(white(m), r.uniform(500, 800)) * e
            crack = grains(m, r.uniform(80, 160), 1500, 4500, 0.002) * e * 0.5
            place(y, mush + crack, at, 1.0)
        sfx("chew_%d" % i, y, 0.5)
    # at soluğu: burun deliklerinden titreşimli hava (horlama/fırlatma)
    for i in range(1, 3):
        d = r.uniform(0.6, 0.9)
        n = N(d)
        flutter = 1.0 + 0.6 * np.sin(2 * np.pi * r.uniform(28, 40) * tt(d))
        env = contour(n, [(0, 0), (0.08, 1.0), (0.5, 0.7), (1, 0)])
        air = bp(white(n), 250, 2600) * env * flutter
        air = reson(air, r.uniform(380, 460), 4) * 0.6 + reson(air, r.uniform(900, 1100), 5) * 0.4
        sfx("snort_%d" % i, air, 0.6, rev=(0.15, 0.6, 3000))
    # toynak: samanlı toprağa vuruş
    for i in range(1, 3):
        n = N(0.35)
        y = thud(n, r.uniform(120, 160), 60, 0.04)
        y += grains(n, 300, 1500, 5000, 0.003) * expdec(n, 0.06) * 0.6
        sfx("hoof_%d" % i, y, 0.7)


def gen_sfx_combat():
    """Dövüş hissi: kesik, saplama, tunç çınlaması, kemik, acı, öldürücü darbe, kalp atışı."""
    print("SFX (dövüş)")
    r = np.random.default_rng(4155)
    # kılıç ete: keskin ağız sesi + ıslak ezilme + gövde tokluğu + kan fışkırma hışırtısı
    for i in range(1, 4):
        n = N(0.5)
        edge = hp(white(n), r.uniform(2400, 3200)) * expdec(n, 0.006) * 0.9
        wet = bp(white(n), r.uniform(350, 450), r.uniform(2200, 2800))
        wet = reson(wet, r.uniform(380, 520), 2.5) * 0.6 + wet * 0.5
        wet *= expdec(n, r.uniform(0.07, 0.1)) * (0.6 + 0.4 * smooth_noise(n, 90))
        body = thud(n, r.uniform(120, 150), 55, 0.07) * 0.9
        spray = hp(white(n), 3500) * contour(n, [(0, 0), (0.06, 1), (0.3, 0.25), (1, 0)]) * 0.22
        y = edge + wet + body + spray
        sfx("slash_flesh_%d" % i, y, 0.92, (0.08, 0.35))
    # saplama: tok giriş, ıslak sürtünme, kısa emme sesiyle çekiş
    for i in range(1, 3):
        n = N(0.6)
        y = thud(n, r.uniform(150, 180), 60, 0.06) * 1.0
        y += bp(white(n), 300, 1800) * contour(n, [(0, 0), (0.03, 1), (0.25, 0.5), (0.4, 0.0), (1, 0)]) * smooth_noise(n, 70) * 0.8
        pull = bp(white(N(0.18)), 500, 2500) * contour(N(0.18), [(0, 0), (0.3, 1), (1, 0)]) * 0.45
        place(y, reson(pull, 700, 3) * 0.7 + pull * 0.3, 0.32)
        sfx("stab_%d" % i, y, 0.9, (0.08, 0.35))
    # tunç kalkan / miğfer: uyumsuz kısmi tonlarla çınlama, sert tık ve gövde
    for i in range(1, 4):
        n = N(1.4)
        f = r.uniform(520, 760)
        ratios = np.array([1, 1.58, 2.24, 2.92, 3.81, 5.13, 6.4])
        mt = metal(f * ratios, [0.55, 0.42, 0.33, 0.24, 0.17, 0.11, 0.07], n, [1, 0.75, 0.6, 0.45, 0.32, 0.2, 0.12])
        click = hp(white(N(0.05)), 3000) * expdec(N(0.05), 0.004)
        y = mt * att(n, 0.0008) * 0.8 + thud(n, 160, 80, 0.05) * 0.5
        place(y, click, 0, 1.0)
        sfx("clang_%d" % i, y, 0.88, (0.2, 0.9))
    # kemik / kafa: kuru çatırtı + tok vuruş
    for i in range(1, 3):
        n = N(0.3)
        y = thud(n, r.uniform(210, 250), 90, 0.03) * 0.9
        y += hp(white(n), 1500) * expdec(n, 0.004) * 1.1
        y += grains(n, 900, 1200, 7000, 0.0015) * expdec(n, 0.025) * 1.5
        sfx("bone_%d" % i, y, 0.85)
    # rakibin acı sesleri (kalın erkek sesleri)
    for i, (f0a, f0b, vw, d) in enumerate([(150, 92, "ah", 0.38), (135, 85, "a", 0.42), (165, 100, "e", 0.3), (128, 80, "o", 0.45)], 1):
        n = N(d)
        env = att(n, 0.006) * contour(n, [(0, 1), (0.35, 0.85), (1, 0)])
        y = voice(contour(n, [(0, f0a), (0.2, f0a * 0.97), (1, f0b)]), vw, 0.45, env, jitter=0.03)
        sfx("pain_%d" % i, y, 0.8, (0.06, 0.3))
    # öldürücü darbe: derin gümleme + çatırtı (kalabalıktan önce)
    n = N(1.6)
    y = thud(n, 95, 32, 0.4) * 1.2
    y += lp(brown(n), 160) * expdec(n, 0.35) * 0.8
    y += grains(n, 700, 500, 5000, 0.002) * expdec(n, 0.08) * 1.2
    y += hp(white(n), 2500) * expdec(n, 0.01) * 0.6
    sfx("kill_hit", y, 0.95, (0.3, 1.6))
    # kalp atışı (düşük can): lub-dub
    n = N(0.9)
    y = np.zeros(n)
    place(y, thud(N(0.25), 70, 40, 0.07), 0.0, 1.0)
    place(y, thud(N(0.22), 85, 48, 0.05), 0.24, 0.7)
    y = lp(y, 220)
    sfx("heartbeat", y, 0.8)
    # yere ağır düşüş + toz
    for i in range(1, 3):
        n = N(0.9)
        y = thud(n, r.uniform(80, 100), 38, 0.22) * 1.1
        y += grains(n, 1600, 300, 4500, 0.002) * contour(n, [(0, 0), (0.05, 1), (0.5, 0.3), (1, 0)]) * 1.0
        y += lp(white(n), 900) * contour(n, [(0, 0), (0.08, 0.6), (0.6, 0.15), (1, 0)]) * 0.5
        sfx("body_fall_%d" % i, y, 0.9, (0.15, 0.7))


if __name__ == "__main__":
    which = set(sys.argv[1:]) or {"sfx", "amb", "music", "extra", "chores", "combat"}
    if "sfx" in which:
        gen_sfx()
    if "extra" in which or "sfx" in which:
        gen_sfx_extra()
    if "amb" in which:
        gen_amb()
    if "music" in which:
        gen_music()
    if "chores" in which:
        gen_sfx_chores()
    if "combat" in which:
        gen_sfx_combat()
