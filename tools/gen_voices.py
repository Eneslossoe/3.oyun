#!/usr/bin/env python3
"""Karakter seslendirmeleri: oyundaki tüm konuşma cümlelerini toplar ve her karakter için
farklı bir sesle (MBROLA Türkçe tr1/tr2 + espeak-ng, ardından perde/gırtlak/oda işleme) OGG üretir.

Dosya adı: assets/voice/<ses>/<md5(ses|cümle)[:12]>.ogg — oyun (scripts/autoload/voice.gd) aynı
cümle bölme kuralını ve özeti kullanarak dosyayı bulur. Böylece birleştirilmiş repliklerin
("Sen! " + azar) her cümlesi ayrı ayrı seslendirilir.

Gerekenler: espeak-ng, mbrola + mbrola-tr1 + mbrola-tr2, ffmpeg (libvorbis), numpy, scipy.
Kullanım: python3 tools/gen_voices.py [--espeak-path DIR] [--only ses1,ses2] [--list]
"""
import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
import wave

import numpy as np
from scipy import signal

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "voice")

# ------------------------------------------------------------------ ses profilleri
# motor, espeak perdesi (0-99), hız (kelime/dk), r = gırtlak boyu (formant kaydırma), pürüz, oda, kazanç
VOICES = {
    "doctore":     dict(mb="tr1", p=26, s=126, r=0.88, rasp=0.45, room="hall_small", gain=1.0),
    "brennus":     dict(mb="tr1", p=34, s=138, r=0.92, rasp=0.2, room="room"),
    "sitalkes":    dict(mb="tr1", p=47, s=150, r=1.0, rasp=0.05, room="room"),
    "juba":        dict(mb="tr1", p=40, s=136, r=0.95, rasp=0.1, room="room"),
    "lykos":       dict(mb="tr1", p=60, s=164, r=1.07, rasp=0.0, room="room"),
    "dorkas":      dict(mb="tr1", p=52, s=148, r=1.02, rasp=0.15, room="room"),
    "lanista":     dict(mb="tr1", p=57, s=130, r=1.04, rasp=0.0, room="room", nasal=True),
    "medicus":     dict(mb="tr1", p=50, s=128, r=1.0, rasp=0.0, room="room"),
    "cook":        dict(mb="tr1", p=66, s=166, r=1.05, rasp=0.1, room="room"),
    "armorer":     dict(mb="tr1", p=32, s=132, r=0.91, rasp=0.25, room="room"),
    "guard":       dict(mb="tr1", p=40, s=148, r=0.95, rasp=0.25, room="room"),
    "praeco":      dict(mb="tr1", p=55, s=122, r=1.0, rasp=0.05, room="arena", gain=1.1),
    "philosopher": dict(mb="tr1", p=44, s=112, r=0.97, rasp=0.1, room="room", tremolo=True),
    "man1":        dict(mb="tr1", p=45, s=150, r=1.0, rasp=0.05, room="open"),
    "man2":        dict(mb="tr1", p=56, s=158, r=1.04, rasp=0.0, room="open"),
    "woman1":      dict(mb="tr2", p=50, s=152, r=1.0, rasp=0.0, room="open"),
    "woman2":      dict(mb="tr2", p=62, s=160, r=1.05, rasp=0.0, room="open"),
    "kid":         dict(mb="tr2", p=74, s=165, r=1.2, rasp=0.0, room="open"),
    "myrtale":     dict(mb="tr2", p=55, s=158, r=1.02, rasp=0.0, room="open"),
    "lydia":       dict(mb="tr2", p=44, s=142, r=0.97, rasp=0.0, room="open"),
    "nikandros":   dict(mb="tr1", p=50, s=138, r=1.01, rasp=0.0, room="open"),
    "hephaistion": dict(mb="tr1", p=30, s=134, r=0.9, rasp=0.3, room="open"),
}
COMRADES = ["brennus", "sitalkes", "juba", "lykos", "dorkas"]
TOWNS = ["man1", "man2", "woman1", "woman2"]
MERCHANTS = {"food": "myrtale", "healer": "nikandros", "armorer": "hephaistion", "wine": "lydia"}
# kişi adı -> ses (oyundaki Voice.NAME_VOICES ile aynı)
NAME_VOICES = {
    "Doktore": "doctore", "Brennus": "brennus", "Sitalkes": "sitalkes", "Juba": "juba",
    "Lykos": "lykos", "Dorkas": "dorkas", "Lanista Kallistratos": "lanista",
    "Hekim Asklepiades": "medicus", "Aşçı Phoebus": "cook", "Silahtar Gaius": "armorer",
    "Nöbetçi": "guard", "Kent Nöbetçisi": "guard", "Arena Nöbetçisi": "guard",
    "Praeco (Sunucu)": "praeco", "Filozof Kleon": "philosopher", "Efesli": "man1",
    "Fırıncı Myrtale": "myrtale", "Aktar Nikandros": "nikandros",
    "Demirci Hephaistion": "hephaistion", "Şarapçı Lydia": "lydia",
}

# ------------------------------------------------------------------ cümle bölme (voice.gd ile aynı)
def has_letter(s):
    return any(c.lower() != c.upper() for c in s)


def sentences(text):
    out, cur = [], ""
    n = len(text)
    for i, ch in enumerate(text):
        if ch == "\n":
            out.append(cur)
            cur = ""
            continue
        cur += ch
        if ch in ".!?…" and (i + 1 >= n or text[i + 1] in " \n\t"):
            out.append(cur)
            cur = ""
    out.append(cur)
    return [s.strip() for s in out if s.strip() and has_letter(s.strip())]


def key_of(voice, sent):
    return hashlib.md5((voice + "|" + sent).encode("utf-8")).hexdigest()[:12]

# ------------------------------------------------------------------ metin toplama
STR = r'"((?:[^"\\]|\\.)*)"'


def unescape(s):
    return s.replace('\\"', '"').replace("\\n", "\n").replace("\\t", "\t").replace("\\\\", "\\")


def read(p):
    with open(os.path.join(ROOT, p), encoding="utf-8") as f:
        return f.read()


def parse_consts(src):
    """const AD := <değer> bloklarındaki tüm dizgiler (sözlüklerde anahtar:değer çifti)."""
    consts = {}
    parts = re.split(r"\nconst (\w+)\s*:?=\s*", "\n" + src)
    for i in range(1, len(parts) - 1, 2):
        name, body = parts[i], parts[i + 1]
        body = body.split("\n\n")[0] if not body.lstrip().startswith(("[", "{")) else body
        pairs = re.findall(STR + r"\s*:\s*" + STR, body)
        if pairs:
            consts[name] = {unescape(k): unescape(v) for k, v in pairs}
        else:
            consts[name] = [unescape(s) for s in re.findall(STR, body)]
    return consts


def collect():
    lines = parse_consts(read("scripts/data/lines.gd"))
    db = read("scripts/data/db.gd")
    want = {}  # ses -> set(metin)

    def add(voices, texts):
        if isinstance(voices, str):
            voices = [voices]
        if isinstance(texts, str):
            texts = [texts]
        for v in voices:
            for t in texts:
                want.setdefault(v, set()).add(t)

    L = lines
    for k in L:
        if k.startswith("DOCTORE_"):
            add("doctore", L[k])
    for k in ["COMRADE_LINES", "COMRADE_SPAR_OFFER", "COMRADE_YIELD", "COMRADE_WIN"]:
        add(COMRADES, L[k])
    for k in ["COMRADE_DIALOGUES", "COMRADE_MEAL_DIALOGUES", "COMRADE_TIRO_DIALOGUES", "COMRADE_ACK",
              "COMRADE_GREET_MORNING", "COMRADE_GREET_DAY", "COMRADE_GREET_EVENING", "COMRADE_PLAYER_HURT", "COMRADE_PLAYER_WIN",
              "COMRADE_PLAYER_LOST"]:
        add(COMRADES, L[k])
    add(TOWNS, L["TOWNSFOLK_LINES"])
    add(TOWNS, L["TOWNSFOLK_CHATTER"])
    add(TOWNS, L["TOWNSFOLK_TALKS"])
    for kind, v in MERCHANTS.items():
        add(v, L.get("CALLS_" + kind.upper(), []))
    add("kid", L["KID_LINES"])
    add("guard", L["GUARD_BLOCK"] + L["GUARD_PASS"] + L["ARENA_GUARD"])
    add("cook", L["COOK_LINES"])
    add("medicus", L["MEDICUS_LINES"])
    add("lanista", L["LANISTA_LINES"])
    add("philosopher", L["PHILOSOPHER_LINES"])
    add("praeco", L["ARENA_ANNOUNCE"])
    mg = L["MERCHANT_GREET"]
    for kind, v in MERCHANTS.items():
        if kind in mg:
            add(v, mg[kind])
    add("medicus", mg.get("healer", ""))
    # arena: rakip tanıtımları ("korkunç <tür> <ad>!") ve adlar
    m = re.search(r"const ENEMY_NAMES\s*:?=\s*\[(.*?)\]", db, re.S)
    enames = [unescape(s) for s in re.findall(STR, m.group(1))] if m else []
    mt = re.search(r"const ENEMY_TYPES\s*:?=\s*\[(.*?)\n\]", db, re.S)
    etypes = re.findall(r'"tr"\s*:\s*' + STR, mt.group(1)) if mt else []
    for t in etypes:
        for n in enames:
            add("praeco", "korkunç %s %s!" % (unescape(t), n))
            add("praeco", "korkunç %s %s (Şampiyon)!" % (unescape(t), n))
    # Doktore'nin "%s! Bu tiro..." gibi adlı repliklerinde ad cümlesi
    for n in ["Brennus", "Sitalkes", "Juba", "Lykos", "Dorkas"]:
        add("doctore", n + "!")

    # betiklerdeki satır içi repliklerin konuşmacıları
    call = re.compile(r'(Game\.say|hud\.dialog|hud\.shop)\(\s*"([^"]*)"\s*,\s*' + STR)
    for root, _, files in os.walk(os.path.join(ROOT, "scripts")):
        for fn in files:
            if not fn.endswith(".gd"):
                continue
            rel = os.path.relpath(os.path.join(root, fn), ROOT)
            src = read(rel)
            for m in call.finditer(src):
                name, text = m.group(2), unescape(m.group(3))
                if name in NAME_VOICES:
                    add(NAME_VOICES[name], text)
            # adı değişkenden gelen satıcı/okul arkadaşı replikleri
            for m in re.finditer(r'hud\.(?:dialog|shop)\(\s*(nm|f\.display_name|f2\.display_name)\s*,\s*' + STR, src):
                add(list(MERCHANTS.values()) if m.group(1) == "nm" else COMRADES, unescape(m.group(2)))
            # NPC betiklerinde say([...]) / show_bubble([...]) / say("...")
            who = {"comrade.gd": COMRADES, "doctore.gd": ["doctore"], "townsfolk.gd": ["kid"]}.get(fn)
            if who:
                for m in re.finditer(r'(?<![.\w])(say|show_bubble)\((\[[^\]]*\]|' + STR + ')', src):
                    for s in re.findall(STR, m.group(2)):
                        add(who, unescape(s))
            # Doktore'nin değişkene atanan replikleri (greet/txt)
            if fn == "ludus.gd":
                for m in re.finditer(r'\b(greet|txt)\s*:?=\s*' + STR, src):
                    add("doctore", unescape(m.group(2)))
                for m in re.finditer(r'\bline\s*\+=\s*' + STR, src):
                    add("lanista", unescape(m.group(1)))
                for m in re.finditer(r'\bdoctore\.say\(\s*' + STR, src):
                    add("doctore", unescape(m.group(1)))
            # "Sen! Orada..." + azar gibi birleştirilmiş Doktore başlangıçları
            for m in re.finditer(r'Game\.say\("Doktore",\s*' + STR + r'\s*\+', src):
                add("doctore", unescape(m.group(1)))
            for m in re.finditer(r'\+\s*' + STR + r',\s*\[\]\)', src):
                if "Doktore" in src[max(0, m.start() - 200):m.start()]:
                    add("doctore", unescape(m.group(1)))
    # birleşik metinleri cümlelere böl; %s / %d içerenleri at
    out = {}
    for v, texts in want.items():
        ss = set()
        for t in texts:
            for s in sentences(t):
                if "%" in s or s.lower().startswith("zzz"):
                    continue
                ss.add(s)
        out[v] = sorted(ss)
    return out

# ------------------------------------------------------------------ seslendirme
TR_FIX = [
    (r"07:00'de", "saat yedide"), (r"12'de", "on ikide"), (r"18'de", "on sekizde"),
    (r"\b3\. seviye", "üçüncü seviye"), (r"\b3\.", "üçüncü"), (r"MISSIO", "missio"),
]


def tr_lower(s):
    return s.replace("I", "ı").replace("İ", "i").lower()


def speakable(s):
    t = re.sub(r"\([^)]*\)", " ", s)
    for a, b in TR_FIX:
        t = re.sub(a, b, t)
    t = t.replace("'", "’").replace("’", "")  # Doktore'nin -> Doktorenin (espeak kesme işaretinde duraksar)
    t = t.replace('"', "").replace("“", "").replace("”", "")
    # tamamı büyük harfli kelimeleri küçült (espeak harf harf okumasın)
    t = re.sub(r"\b[A-ZÇĞİÖŞÜ]{2,}\b", lambda m: tr_lower(m.group(0)), t)
    t = re.sub(r"\s+", " ", t).strip()
    return t if has_letter(t) else ""


def espeak(text, prof, path, wav):
    s = int(round(prof["s"] / prof["r"]))
    p = int(round(min(99, max(0, prof["p"]))))
    cmd = ["espeak-ng", "-v", "mb-" + prof["mb"], "-s", str(s), "-p", str(p), "-w", wav, text]
    if path:
        cmd[1:1] = ["--path=" + path]
    r = subprocess.run(cmd, capture_output=True, text=True)
    return r.stderr


def load_wav(p):
    with wave.open(p) as w:
        sr = w.getframerate()
        x = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768.0
    return x, sr


IRS = {}


def ir(kind, sr):
    key = (kind, sr)
    if key in IRS:
        return IRS[key]
    rng = np.random.default_rng(hash(kind) & 0xFFFF)
    dur, decay, mix = {"room": (0.35, 0.09, 0.10), "open": (0.25, 0.05, 0.05),
                       "hall_small": (0.6, 0.16, 0.14), "arena": (1.8, 0.55, 0.32)}[kind]
    n = int(dur * sr)
    t = np.arange(n) / sr
    h = rng.standard_normal(n) * np.exp(-t / decay)
    b, a = signal.butter(2, 3200 / (sr / 2), "low")
    h = signal.lfilter(b, a, h)
    h /= np.sqrt(np.sum(h ** 2)) + 1e-9
    IRS[key] = (h, mix)
    return IRS[key]


def process(x, sr, prof, out_sr=22050):
    r = prof["r"]
    # gırtlak boyu: hızlandır/yavaşlat (perde + formant birlikte kayar)
    n_out = max(16, int(len(x) * out_sr / (sr * r)))
    y = signal.resample(x, n_out).astype(np.float32)
    sr = out_sr
    # sessizlikleri kırp
    env = np.abs(y)
    idx = np.where(env > 0.01)[0]
    if len(idx):
        y = y[max(0, idx[0] - int(0.02 * sr)):min(len(y), idx[-1] + int(0.06 * sr))]
    b, a = signal.butter(2, 85 / (sr / 2), "high")
    y = signal.lfilter(b, a, y)
    if prof.get("nasal"):
        b, a = signal.iirpeak(1100 / (sr / 2), 3.0)
        y = y + 0.6 * signal.lfilter(b, a, y)
    rasp = prof.get("rasp", 0.0)
    if rasp > 0:
        # pürüz: hafif doyum + zarfla modüle edilmiş gürültü (hırıltı)
        g = 1.0 + rasp * 5.0
        sat = np.tanh(y * g) / np.tanh(g)
        e = signal.lfilter([0.02], [1, -0.98], np.abs(y))
        rng = np.random.default_rng(len(y))
        noise = rng.standard_normal(len(y)).astype(np.float32)
        b, a = signal.butter(2, [900 / (sr / 2), 4000 / (sr / 2)], "band")
        noise = signal.lfilter(b, a, noise) * e * rasp * 2.2
        y = (1 - rasp * 0.5) * y + rasp * 0.5 * sat + noise
        # göğüs tınısı
        b, a = signal.iirpeak(180 / (sr / 2), 1.2)
        y = y + rasp * 0.5 * signal.lfilter(b, a, y)
    if prof.get("tremolo"):
        t = np.arange(len(y)) / sr
        y = y * (1.0 + 0.07 * np.sin(2 * np.pi * 5.2 * t))
    # varlık (presence) ve yumuşak alçak geçiren
    b, a = signal.iirpeak(2600 / (sr / 2), 1.0)
    y = y + 0.25 * signal.lfilter(b, a, y)
    b, a = signal.butter(2, 7500 / (sr / 2), "low")
    y = signal.lfilter(b, a, y)
    # oda
    h, mix = ir(prof.get("room", "room"), sr)
    wet = signal.fftconvolve(y, h)[: len(y) + int(0.4 * sr)]
    y = np.concatenate([y, np.zeros(len(wet) - len(y))])
    y = (1 - mix) * y + mix * wet
    # ses düzeyi: RMS hedefi + tepe sınırlama
    act = y[np.abs(y) > 0.02]
    rms = np.sqrt(np.mean(act ** 2)) if len(act) else 0.1
    y = y * (0.16 / max(rms, 1e-4)) * prof.get("gain", 1.0)
    pk = np.max(np.abs(y))
    if pk > 0.92:
        y = np.tanh(y / pk * 1.4) / np.tanh(1.4) * 0.92
    # kuyruğu kes, kısa yumuşatma
    idx = np.where(np.abs(y) > 0.004)[0]
    if len(idx):
        y = y[: idx[-1] + 1]
    f = int(0.008 * sr)
    y[:f] *= np.linspace(0, 1, f)
    y[-f:] *= np.linspace(1, 0, f)
    return y.astype(np.float32), sr


def write_ogg(y, sr, path):
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        tmp = tf.name
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes((np.clip(y, -1, 1) * 32767).astype(np.int16).tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "0",
                    "-ac", "1", "-ar", "16000", path], check=True)
    os.unlink(tmp)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--espeak-path", default=os.environ.get("ESPEAK_PATH", ""),
                    help="yamalı espeak-ng-data dizininin üst klasörü (tr1 için & -> e eşlemesi)")
    ap.add_argument("--only", default="")
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--force", action="store_true")
    a = ap.parse_args()
    data = collect()
    total = sum(len(v) for v in data.values())
    if a.list:
        for v, ss in sorted(data.items()):
            print("==", v, len(ss))
            for s in ss:
                print("   ", s, "->", speakable(s))
        print("toplam", total)
        return
    only = set(a.only.split(",")) if a.only else None
    manifest = {}
    warn = set()
    done = 0
    keep = set()
    for v, ss in sorted(data.items()):
        prof = VOICES[v]
        d = os.path.join(OUT, v)
        os.makedirs(d, exist_ok=True)
        for s in ss:
            k = key_of(v, s)
            keep.add(os.path.join(d, k + ".ogg"))
            manifest.setdefault(v, {})[k] = s
            if only and v not in only:
                continue
            dst = os.path.join(d, k + ".ogg")
            if os.path.exists(dst) and not a.force:
                continue
            t = speakable(s)
            if not t:
                continue
            with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
                tmp = tf.name
            err = espeak(t, prof, a.espeak_path, tmp)
            for w in re.findall(r"Warning: (\S+) unknown", err):
                warn.add(w)
            x, sr = load_wav(tmp)
            os.unlink(tmp)
            if len(x) < 100:
                continue
            y, osr = process(x, sr, prof)
            write_ogg(y, osr, dst)
            done += 1
            if done % 50 == 0:
                print("...", done, "/", total, flush=True)
    # artık kullanılmayan dosyaları sil
    for v in os.listdir(OUT) if os.path.isdir(OUT) else []:
        d = os.path.join(OUT, v)
        if not os.path.isdir(d):
            continue
        for fn in os.listdir(d):
            p = os.path.join(d, fn)
            if fn.endswith(".ogg") and p not in keep and not only:
                os.unlink(p)
                imp = p + ".import"
                if os.path.exists(imp):
                    os.unlink(imp)
    with open(os.path.join(ROOT, "tools", "voice_manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=1, sort_keys=True)
    print("üretilen:", done, "toplam cümle:", total)
    if warn:
        print("bilinmeyen difonlar:", sorted(warn))


if __name__ == "__main__":
    main()
