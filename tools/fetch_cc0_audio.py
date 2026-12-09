#!/usr/bin/env python3
"""Gerçek insan sesi efektleri (acı, inilti, efor, savaş narası, ölüm) ve arena savaş müzikleri.

Kaynak: OpenGameArt.org'daki CC0 (kamu malı) kayıtlar. Dosyalar indirilir, sessizlikten kırpılır,
alçak frekans gürültüsü süzülür, ses seviyeleri eşitlenir ve OGG olarak yazılır:
  assets/audio/sfx/<ad>_<n>.ogg   (oyunda Sfx.play("<ad>") bunlardan rastgele birini çalar)
  assets/audio/music/battle_*.ogg (arena dövüş müzikleri)
ve assets/audio/CREDITS.md güncellenir.

Gerekenler: curl, ffmpeg (libvorbis), numpy, scipy; .7z için py7zr.
Kullanım: python3 tools/fetch_cc0_audio.py <indirme_klasörü>
"""
import os
import re
import subprocess
import sys
import zipfile

import numpy as np
from scipy import signal

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX = os.path.join(ROOT, "assets", "audio", "sfx")
MUSIC = os.path.join(ROOT, "assets", "audio", "music")
OGA = "https://opengameart.org/sites/default/files/"
SR = 44100

# indirilecek dosya -> (OpenGameArt sayfası, yazar)
SOURCES = {
    "death%20pain%20grunts.wav": ("grunts-male-death-and-pain", "thebardofblasphemy"),
    "ManHurt.ogg": ("man-hurt-sounds", "Aharabada"),
    "5Hit_Sounds.zip": ("5-hit-sounds-dying", "TinyWorlds"),
    "painsounds.zip": ("pain-sounds-by-emopreben", "EmoPreben"),
    "slightscreams.7z": ("15-vocal-male-strainhurtpainjump-sounds", "qubodup"),
    "yelling%20sounds.zip": ("male-gruntyelling-sounds", "HaelDB"),
    "cynicbattleloop.ogg": ("cynic-battle-loop", "cynicmusic (döngü: Ferk)"),
    "determined_pursuit_loop.wav": ("determined-pursuit-epic-orchestra-loop", "Emma_MA"),
    "the_final_battle.ogg": ("the-final-battle", "skrjablin"),
    "war%20theme.ogg": ("war-theme", "Spring Spring"),
}

# oyundaki ses adı -> [(kaynak, parça)]; parça: uzun kayıtlarda sessizlikle ayrılan bölümün sırası
VOCALS = {
    # oyuncunun darbe yediğinde çıkardığı ses
    "hurt": [("ManHurt", 1), ("ManHurt", 2), ("ManHurt", 3), ("Painsounds v2 - Track 3 - Huuurh", None),
             ("Painsounds v2 - Track 4 - Arrggh ", None), ("hit3", None), ("hit4", None), ("hit5", None)],
    # NPC'nin darbe yediğinde çıkardığı ses
    "pain": [("death pain grunts", 9), ("death pain grunts", 10), ("death pain grunts", 11),
             ("death pain grunts", 17), ("slightscream-05", None), ("slightscream-07", None),
             ("slightscream-10", None), ("slightscream-15", None), ("hit1", None), ("hit2", None)],
    # ağır saldırı hazırlığında homurtu
    "grunt": [("3grunt1", None), ("3grunt3", None), ("3grunt4", None), ("3grunt5", None), ("3grunt6", None)],
    # saldırı / kalkan darbesi eforu
    "effort": [("slightscream-01", None), ("slightscream-03", None), ("slightscream-04", None),
               ("slightscream-12", None), ("slightscream-14", None)],
    # ölüm iniltisi
    "death": [("death pain grunts", 0), ("death pain grunts", 5), ("death pain grunts", 8),
              ("death pain grunts", 13), ("die1", None)],
    # savaş naraları: dört ayrı ses (her dövüşçü birini kullanır)
    "yell_a": [("yell1", None), ("yell2", None), ("yell4", None), ("yell5", None), ("yell10", None), ("yell11", None)],
    "yell_b": [("1yell3", None), ("1yell4", None), ("1yell8", None), ("1yell10", None), ("1yell13", None)],
    "yell_c": [("2yell2", None), ("2yell4", None), ("2yell7", None), ("2yell8", None), ("2yell10", None)],
    "yell_d": [("3yell1", None), ("3yell2", None), ("3yell6", None), ("3yell9", None), ("3yell12", None), ("3yell14", None)],
}
# eski sentez seslerden kalanlar (artık kullanılmıyor)
OLD = ["hurt_1", "hurt_2", "hurt_3", "pain_1", "pain_2", "pain_3", "pain_4", "grunt_1", "grunt_2", "effort_1", "effort_2"]

MUSIC_OUT = {
    "battle_1": "cynicbattleloop.ogg",
    "battle_2": "determined_pursuit_loop.wav",
    "battle_final": "the_final_battle.ogg",
    "battle_show": "war%20theme.ogg",
}


def fetch(dl):
    os.makedirs(dl, exist_ok=True)
    for f in SOURCES:
        p = os.path.join(dl, f)
        if not os.path.exists(p) or os.path.getsize(p) == 0:
            print("indir", f)
            subprocess.run(["curl", "-s", "-L", "-m", "600", "-o", p, OGA + f], check=True)
        if f.endswith(".zip"):
            with zipfile.ZipFile(p) as z:
                for m in z.namelist():
                    if ".." in m or m.startswith("/"):
                        continue
                    z.extract(m, os.path.join(dl, "x"))
        elif f.endswith(".7z"):
            import py7zr
            with py7zr.SevenZipFile(p) as z:
                z.extractall(os.path.join(dl, "x"))


def load(p, sr=SR, mono=True):
    cmd = ["ffmpeg", "-v", "quiet", "-i", p]
    if mono:
        cmd += ["-ac", "1"]
    cmd += ["-ar", str(sr), "-f", "f32le", "-"]
    r = subprocess.run(cmd, capture_output=True, check=True)
    return np.frombuffer(r.stdout, dtype=np.float32).astype(np.float64)


def find(dl, stem):
    pref = {".wav": 0, ".flac": 0, ".ogg": 1, ".mp3": 2}
    hits = []
    for dp, _, fs in os.walk(dl):
        for f in fs:
            base, ext = os.path.splitext(f)
            if ext.lower() in pref and base.replace("%20", " ") == stem:
                hits.append((pref[ext.lower()], os.path.join(dp, f)))
    if not hits:
        raise FileNotFoundError(stem)
    # aynı ses hem mp3 hem ogg olarak varsa kayıpsıza en yakın olanı al
    return sorted(hits)[0][1]


def envelope(x, win=0.02):
    n = max(1, int(win * SR))
    return np.sqrt(np.convolve(x ** 2, np.ones(n) / n, "same") + 1e-12)


def segments(x, thr_db=-38.0, min_gap=0.18, min_len=0.12):
    """Uzun kayıtları aralarındaki sessizlikten bölümlere ayırır."""
    e = envelope(x)
    on = 20 * np.log10(e / e.max()) > thr_db
    segs, i, L = [], 0, len(x)
    while i < L:
        if not on[i]:
            i += 1
            continue
        j = i
        while j < L:
            k = j
            while k < L and on[k]:
                k += 1
            g = k
            while g < L and not on[g]:
                g += 1
            if g < L and (g - k) < min_gap * SR:
                j = g
                continue
            j = k
            break
        if (j - i) > min_len * SR:
            segs.append((max(0, i - int(0.03 * SR)), min(L, j + int(0.08 * SR))))
        i = j + 1
    return segs


def trim(x, thr_db=-42.0):
    e = envelope(x, 0.01)
    on = np.where(20 * np.log10(e / e.max()) > thr_db)[0]
    if len(on) == 0:
        return x
    a = max(0, on[0] - int(0.012 * SR))
    b = min(len(x), on[-1] + int(0.06 * SR))
    return x[a:b]


def polish(x):
    sos = signal.butter(2, 75, "highpass", fs=SR, output="sos")
    x = signal.sosfiltfilt(sos, x)
    x = trim(x)
    # yumuşak giriş / çıkış (tık sesi olmasın)
    fi, fo = int(0.006 * SR), int(0.05 * SR)
    x[:fi] *= np.linspace(0, 1, fi)
    x[-fo:] *= np.linspace(1, 0, fo) ** 1.5
    # seviye: sesli kısmın RMS'i ~ -14 dBFS, tepe 0.92'yi aşmasın (yumuşak sınırlayıcı)
    e = envelope(x, 0.05)
    loud = np.percentile(e, 90)
    x = x * (10 ** (-14 / 20) / max(loud, 1e-6))
    # yumuşak dizli sınırlayıcı: 0.7'nin üstü 0.92'ye doğru eğilir
    a = np.abs(x)
    over = a > 0.7
    x[over] = np.sign(x[over]) * (0.7 + 0.22 * np.tanh((a[over] - 0.7) / 0.22))
    return x


def write_ogg(x, path, sr=SR, q=5, channels=1):
    raw = np.clip(x, -1, 1).astype(np.float32).tobytes()
    subprocess.run(["ffmpeg", "-v", "quiet", "-y", "-f", "f32le", "-ar", str(sr), "-ac", str(channels), "-i", "-",
                    "-c:a", "libvorbis", "-q:a", str(q), path], input=raw, check=True)


def make_vocals(dl):
    cache = {}
    for name, picks in VOCALS.items():
        for i, (stem, seg) in enumerate(picks, 1):
            if stem not in cache:
                x = load(find(dl, stem))
                cache[stem] = (x, segments(x) if len(x) > 2.2 * SR else [(0, len(x))])
            x, segs = cache[stem]
            a, b = segs[seg if seg is not None else 0]
            y = polish(x[a:b].copy())
            write_ogg(y, os.path.join(SFX, "%s_%d.ogg" % (name, i)))
            print("  %s_%d  <- %s %s  %.2fs" % (name, i, stem, "" if seg is None else "#%d" % seg, len(y) / SR))
    for o in OLD:
        n = int(o.rsplit("_", 1)[1])
        base = o.rsplit("_", 1)[0]
        if n > len(VOCALS.get(base, [])):
            for ext in ("", ".import"):
                p = os.path.join(SFX, o + ".ogg" + ext)
                if os.path.exists(p):
                    os.remove(p)


def make_music(dl):
    for out, src in MUSIC_OUT.items():
        p = os.path.join(MUSIC, out + ".ogg")
        # ses yüksekliğini eşitle (yaklaşık -14 LUFS), 44.1 kHz stereo OGG
        subprocess.run(["ffmpeg", "-v", "quiet", "-y", "-i", os.path.join(dl, src), "-af",
                        "loudnorm=I=-14:TP=-1.5:LRA=11", "-ar", "44100", "-ac", "2",
                        "-c:a", "libvorbis", "-q:a", "3", p], check=True)
        print("  %s <- %s" % (out, src))


def credits():
    lines = ["# Ses kaynakları", "",
             "Aşağıdaki kayıtlar [OpenGameArt.org](https://opengameart.org) üzerinden alınmıştır; lisans: **CC0** "
             "(kamu malı, atıf gerekmez). `tools/fetch_cc0_audio.py` ile indirilip kırpılmış ve seviyeleri "
             "eşitlenmiştir. Diğer tüm efektler, ortam sesleri ve müzikler (`tools/gen_audio.py`, "
             "`tools/gen_nature_audio.py`) proje içinde üretilmiştir.", "",
             "| Dosya | Kullanım | Yazar | Kaynak |", "|---|---|---|---|"]
    use = {
        "death%20pain%20grunts.wav": "pain_*, death_*", "ManHurt.ogg": "hurt_*",
        "5Hit_Sounds.zip": "hurt_*, pain_*, death_*", "painsounds.zip": "hurt_*",
        "slightscreams.7z": "pain_*, effort_*", "yelling%20sounds.zip": "grunt_*, yell_*",
        "cynicbattleloop.ogg": "music/battle_1", "determined_pursuit_loop.wav": "music/battle_2",
        "the_final_battle.ogg": "music/battle_final", "war%20theme.ogg": "music/battle_show",
    }
    for f, (page, author) in SOURCES.items():
        lines.append("| %s | %s | %s | https://opengameart.org/content/%s |" % (f.replace("%20", " "), use[f], author, page))
    with open(os.path.join(ROOT, "assets", "audio", "CREDITS.md"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    dl = os.path.abspath(sys.argv[1])
    fetch(dl)
    print("sesler:")
    make_vocals(dl)
    print("müzik:")
    make_music(dl)
    credits()


if __name__ == "__main__":
    main()
