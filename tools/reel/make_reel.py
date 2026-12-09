#!/usr/bin/env python3
"""Losso-i Ludus tanıtım videosu (Instagram Reels / TikTok / Shorts, 1080x1920, 30 fps).

1) Çekim: oyunun kendi sahneleri Godot Movie Maker ile kaydedilir (tools/reel/reel_shot.gd).
   Dikey sinematik çekimler 900x1600, arayüzlü dövüş ve menü 1600x900 kaydedilir.
     python3 tools/reel/make_reel.py record --godot <godot> --raw <klasör>
2) Kurgu: kayıtlardaki işaretlere göre (dövüşte rakibin lafı, ağır çekim, infaz, zafer) kesilir,
   başlıklar (tools/reel/cards.py) bindirilir, CC0 savaş müziği ve oyun sesi karıştırılır.
     python3 tools/reel/make_reel.py edit --raw <klasör> --out Losso-i-Ludus-Reels.mp4

Gereken: ffmpeg, xvfb-run (çekim için), Python: Pillow, fontTools, brotli.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
FPS = 30
W, H = 1080, 1920
MUSIC = os.path.join(ROOT, "assets", "audio", "music", "battle_final.ogg")
MUSIC_FROM = 36.0  # parçanın en dolu bölümü buradan başlıyor

PORTRAIT = ["duel", "hero", "arena_intro", "ludus_day", "ludus_night", "aerial", "town"]
LANDSCAPE = ["fight", "menu"]


# ------------------------------------------------------------------ çekim
def record(args):
    raw = os.path.abspath(args.raw)
    os.makedirs(raw, exist_ok=True)
    override = os.path.join(ROOT, "override.cfg")
    if os.path.exists(override):
        sys.exit("override.cfg zaten var: önce kaldırın")
    sizes = {s: (900, 1600) for s in PORTRAIT}
    sizes.update({s: (1600, 900) for s in LANDSCAPE})
    shots = args.shots.split(",") if args.shots else PORTRAIT + LANDSCAPE
    try:
        for s in shots:
            w, h = sizes[s]
            with open(override, "w") as f:
                f.write("[display]\n\nwindow/size/window_width_override=%d\nwindow/size/window_height_override=%d\n\n"
                        "[editor]\n\nmovie_writer/mjpeg_quality=0.94\n" % (w, h))
            for attempt in range(3):
                cmd = ["xvfb-run", "-a", "-s", "-screen 0 %dx%dx24" % (w + 100, h + 100), args.godot, "--path", ROOT,
                       "--rendering-driver", "opengl3", "--write-movie", os.path.join(raw, s + ".avi"),
                       "--fixed-fps", str(FPS), "--script", "res://tools/reel/reel_shot.gd", "--", s]
                with open(os.path.join(raw, s + ".log"), "w") as log:
                    rc = subprocess.call(cmd, stdout=log, stderr=subprocess.STDOUT, cwd=ROOT)
                print(s, "deneme", attempt + 1, "çıkış", rc)
                if rc == 0:
                    break
    finally:
        os.remove(override)


# ------------------------------------------------------------------ kurgu
def marks(raw, shot):
    """Çekim günlüğündeki [reel] işaretleri: {ad: [kare, ...]}, altyazılar ayrı."""
    m = {"subs": []}
    path = os.path.join(raw, shot + ".log")
    if not os.path.exists(path):
        return m
    for line in open(path, encoding="utf-8", errors="replace"):
        line = line.strip()
        if not line.startswith("[reel]"):
            continue
        s = re.match(r"\[reel\] sub frame=(\d+) (.*?): (.*)", line)
        if s:
            m["subs"].append((int(s.group(1)), s.group(2), s.group(3)))
            continue
        k = re.match(r"\[reel\] (\w+)=(\d+)", line) or re.match(r"\[reel\] (?:foe )?(\w+) frame=(\d+)", line)
        if k:
            m.setdefault(k.group(1), []).append(int(k.group(2)))
        mm = re.match(r"\[reel\] menu (\w+) frame=(\d+)", line)
        if mm:
            m.setdefault(mm.group(1), []).append(int(mm.group(2)))
    return m


def sec(frames):
    return frames / float(FPS)


def plan(raw):
    """Kurgu listesi: (çekim, yerleşim, kaynak başlangıcı sn, süre sn, başlık, oyun sesi kazancı)."""
    segs = []

    def start_of(shot, off=0.0):
        mk = marks(raw, shot)
        return sec(mk.get("start_frame", [0])[0]) + off

    segs.append(("duel", "portrait", start_of("duel", 0.2), 3.3, "c_duel", 0.0))
    segs.append(("arena_intro", "portrait", start_of("arena_intro", 1.2), 3.0, "c_crowd", 0.0))
    segs.append(("hero", "portrait", start_of("hero", 1.6), 2.8, "c_hero", 0.0))
    mk = marks(raw, "menu")
    if "_show_equip" in mk:
        segs.append(("menu", "framed", sec(mk["_show_glad"][0]) + 0.9, 1.4, "c_menu", 0.0))
        segs.append(("menu", "framed", sec(mk["_show_equip"][0]) + 0.9, 1.3, "c_menu", 0.0))
        segs.append(("menu", "framed", sec(mk["_show_shop"][0]) + 0.9, 1.3, "c_menu", 0.0))
    segs.append(("ludus_day", "portrait", start_of("ludus_day", 0.75), 2.4, "c_ludus", 0.0))
    segs.append(("aerial", "portrait", start_of("aerial", 1.0), 2.7, "c_aerial", 0.0))
    segs.append(("town", "portrait", start_of("town", 1.5), 2.7, "c_town", 0.0))
    segs.append(("ludus_night", "portrait", start_of("ludus_night", 1.8), 2.7, "c_night", 0.0))

    # dövüş: rakibin ilk lafı, ağır çekimli savunma ya da vuruşlar, infaz, zafer
    fm = marks(raw, "fight")
    taunt = [s for s in fm["subs"] if not s[1].startswith("Praeco") and s[1] != "Sen" and s[1] != "Doktore"]
    fight_end = 0.0  # aynı görüntü iki kez kullanılmasın
    if taunt:
        f0, _sp, text = taunt[0]
        d = max(3.2, 0.065 * len(text) + 1.0)
        # oyuncunun cevabı hemen ardından geliyorsa onu da al
        reply = [s for s in fm["subs"] if s[1] == "Sen" and f0 < s[0] <= f0 + 6 * FPS]
        if reply:
            d = min(6.5, max(d, sec(reply[0][0] - f0) + max(2.2, 0.075 * len(reply[0][2]) + 0.8)))
        ss0 = sec(f0) - 0.35
        lines = [x for x in fm["subs"] if f0 <= x[0] < f0 + d * FPS and not x[1].startswith("Praeco") and x[1] != "Doktore"]
        subs = []
        for k, (fr, spk, tx) in enumerate(lines):
            a0 = sec(fr) - ss0
            a1 = min(d - 0.1, a0 + max(1.8, 0.07 * len(tx) + 1.0))
            if k + 1 < len(lines):
                a1 = min(a1, sec(lines[k + 1][0]) - ss0 - 0.05)
            subs.append((a0, a1, "Sen" if spk == "Sen" else spk, tx))
        # sona sıkışan kısa satırı alma: kesit o satır başlamadan biter (ses yarıda kesilmesin)
        while len(subs) > 1 and subs[-1][1] - subs[-1][0] < 1.2:
            d = subs[-1][0] - 0.08
            subs.pop()
            subs[-1] = (subs[-1][0], min(subs[-1][1], d - 0.1), subs[-1][2], subs[-1][3])
        segs.append(("fight", "framed", ss0, d, "c_taunt", 1.0, subs))
        fight_end = ss0 + d
    t_fin = sec(fm["finisher"][0]) if "finisher" in fm else None
    slow = [sec(f) for f in fm.get("slowmo", []) if sec(f) - 1.4 >= fight_end - 1.0 and (t_fin is None or sec(f) < t_fin - 4.0)]
    hits = [sec(f) for f in fm.get("hit", []) if sec(f) > fight_end]
    if slow:
        c = slow[0]
    elif hits:
        # en yoğun 3.5 sn'lik vuruş penceresi
        c = max(hits, key=lambda h: sum(1 for x in hits if h <= x < h + 3.5)) + 0.6
    else:
        c = sec(fm["start_frame"][0]) + 20.0
    won = sec(fm["won_frame"][0]) if "won_frame" in fm else None
    fin0 = t_fin - 0.85 if t_fin is not None else None
    limit = fin0 if fin0 is not None else (won + 0.4 if won is not None else 1e9)
    c0 = max(fight_end, min(max(c - 1.4, fight_end), limit - 3.4))
    cd = min(3.4, limit - c0)
    if fin0 is not None and 0.0 < limit - (c0 + cd) < 0.6:
        cd = limit - c0  # infaza kesintisiz bağlansın
    if cd >= 1.2:
        segs.append(("fight", "crop", c0, cd, "c_combat", 1.0))
        fight_end = c0 + cd
    if fin0 is not None and won is not None and won > t_fin:
        # infaz ve zafer kesintisiz tek çekim: başlık "ZAFER!" yazısı belirince değişir
        fd = max(1.6, won + 0.1 - fin0)
        segs.append(("fight", "crop", fin0, fd, "c_finish", 1.0))
        segs.append(("fight", "crop", fin0 + fd, 2.6, "c_win", 1.0))
    else:
        if fin0 is not None:
            segs.append(("fight", "crop", fin0, 3.4, "c_finish", 1.0))
            fight_end = fin0 + 3.4
        if won is not None:
            segs.append(("fight", "framed", max(won + 0.4, fight_end), 2.6, "c_win", 1.0))
    if "_show_coop" in mk:
        # ödüller ekranı gelmeden kes
        c_end = sec(mk["_show_rewards"][0]) - 0.05 if "_show_rewards" in mk else 1e9
        c_st = sec(mk["_show_coop"][0]) + 0.55
        segs.append(("menu", "framed", c_st, min(2.4, c_end - c_st), "c_coop", 0.0))
    segs.append(("duel", "end", start_of("duel", 2.5), 3.6, "end_card", 0.0))
    # kare sınırlarına oturt (birleşimlerde kare atlanmasın / tekrarlanmasın)
    q = lambda x: round(x * FPS) / float(FPS)
    return [(sg[0], sg[1], q(sg[2]), q(sg[3])) + tuple(sg[4:]) for sg in segs]


_CARDS = None


def cards_mod():
    global _CARDS
    if _CARDS is None:
        sys.path.insert(0, HERE)
        import cards as _c
        _CARDS = _c
    return _CARDS


def run(cmd):
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        print(" ".join(cmd))
        print(r.stderr[-3000:])
        sys.exit(1)


def render_segment(raw, cards, i, seg, tmp, cont=False, join_prev=False, join_next=False):
    """cont: önceki kesitle aynı başlık sürüyor (başlık yeniden belirmesin).
    join_prev/join_next: görüntü önceki/sonraki kesitle kesintisiz (birleşim yerinde geçiş yok)."""
    shot, layout, ss, dur, card, gain = seg[:6]
    subs = seg[6] if len(seg) > 6 else []
    src = os.path.join(raw, shot + ".avi")
    out = os.path.join(tmp, "seg_%02d.mp4" % i)
    ss = max(0.0, ss)
    cap = os.path.join(cards, card + ".png")
    fade_in = 0.0 if i == 0 or cont or join_prev else 0.12
    if layout == "portrait":
        vf = "[0:v]scale=%d:%d:flags=lanczos,setsar=1[b];" % (W, H)
    elif layout == "framed":
        # yatay oyun görüntüsü (arayüz ve dokunmatik düğmelerle) dikey karede; arkası bulanık
        vf = ("[0:v]split[a][c];"
              "[a]scale=-2:%d,crop=%d:%d,gblur=sigma=28,eq=brightness=-0.12:saturation=1.1[bg];"
              "[c]scale=%d:-2:flags=lanczos[fg];"
              "[bg][fg]overlay=0:(H-h)/2+150,setsar=1[b];") % (H, W, H, W)
    elif layout == "crop":
        # aksiyon: ortadan 4:5 kesit, tam ekrana yakın
        vf = ("[0:v]split[a][c];"
              "[a]scale=-2:%d,crop=%d:%d,gblur=sigma=28,eq=brightness=-0.15[bg];"
              "[c]crop=ih*4/5:ih,scale=%d:%d:flags=lanczos[fg];"
              "[bg][fg]overlay=0:H-h-40,setsar=1[b];") % (H, W, H, W, int(W * 5 / 4))
    else:  # end: bulanık sahne üstünde kapanış kartı
        vf = ("[0:v]scale=%d:%d:flags=lanczos,gblur=sigma=14,setsar=1[b];") % (W, H)
    cap_fade = "fade=t=in:st=0.1:d=0.35:alpha=1" if layout != "end" else "fade=t=in:st=0:d=0.5:alpha=1"
    if cont:
        cap_fade = "null"
    vf += "[1:v]format=rgba,%s[cap];[b][cap]overlay=0:0" % cap_fade
    # diyalog altyazıları (çerçeveli görüntünün altında)
    sub_inputs = []
    for k, (a0, a1, spk, tx) in enumerate(subs):
        sp = os.path.join(tmp, "sub_%02d_%d.png" % (i, k))
        cards_mod().subtitle(os.path.join(cards, "_fonts"), spk, tx).save(sp)
        sub_inputs += ["-loop", "1", "-t", "%.3f" % dur, "-i", sp]
        vf += (",null[s%d];[%d:v]format=rgba,fade=t=in:st=%.2f:d=0.15:alpha=1,fade=t=out:st=%.2f:d=0.15:alpha=1[t%d];"
               "[s%d][t%d]overlay=0:1440:enable='between(t,%.2f,%.2f)'") % (k, 2 + k, a0, max(a0, a1 - 0.15), k, k, k, a0, a1)
    vf += ",format=yuv420p"
    if fade_in:
        vf += ",fade=t=in:st=0:d=%.2f" % fade_in
    if layout == "end":
        vf += ",fade=t=out:st=%.2f:d=0.6" % (dur - 0.6)
    vf += "[v]"
    if gain > 0:
        af = "[0:a]volume=%.2f" % gain
        if not join_prev:
            af += ",afade=t=in:d=0.04"
        if not join_next:
            af += ",afade=t=out:st=%.2f:d=0.06" % (dur - 0.06)
        af += ",aresample=48000[a]"
        amap = "[a]"
        extra = []
    else:
        af = None
        extra = ["-f", "lavfi", "-t", "%.3f" % dur, "-i", "anullsrc=r=48000:cl=stereo"]
        amap = "%d:a" % (2 + len(subs))
    cmd = ["ffmpeg", "-y", "-v", "error", "-ss", "%.3f" % ss, "-t", "%.3f" % dur, "-i", src,
           "-loop", "1", "-t", "%.3f" % dur, "-i", cap] + sub_inputs + extra
    fc = vf + (";" + af if af else "")
    cmd += ["-filter_complex", fc, "-map", "[v]", "-map", amap, "-r", str(FPS), "-t", "%.3f" % dur,
            "-c:v", "libx264", "-preset", "medium", "-crf", "15", "-pix_fmt", "yuv420p",
            "-c:a", "pcm_s16le", "-ar", "48000", "-ac", "2", out.replace(".mp4", ".mov")]
    run(cmd)
    return out.replace(".mp4", ".mov"), dur, gain


def edit(args):
    raw = os.path.abspath(args.raw)
    tmp = os.path.join(raw, "_edit")
    if os.path.exists(tmp):
        shutil.rmtree(tmp)
    os.makedirs(tmp)
    cards = os.path.join(tmp, "cards")
    subprocess.check_call([sys.executable, os.path.join(HERE, "cards.py"), cards])
    segs = plan(raw)
    parts = []
    t = 0.0
    duck = []
    for i, s in enumerate(segs):
        def joined(x, y):
            return x[0] == y[0] and x[1] == y[1] and abs(x[2] + x[3] - y[2]) < 0.02
        jp = i > 0 and joined(segs[i - 1], s)
        jn = i + 1 < len(segs) and joined(s, segs[i + 1])
        p, d, g = render_segment(raw, cards, i, s, tmp, i > 0 and segs[i - 1][4] == s[4], jp, jn)
        print("%5.2f  %-12s %-8s %.2f sn  %s" % (t, s[0], s[1], d, s[4]))
        if g > 0:
            duck.append((t, t + d))
        parts.append(p)
        t += d
    total = t
    lst = os.path.join(tmp, "list.txt")
    with open(lst, "w") as f:
        for p in parts:
            f.write("file '%s'\n" % p)
    body = os.path.join(tmp, "body.mov")
    run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", lst, "-c", "copy", body])
    # müzik: oyun sesinin olduğu yerde kısılır; sonda yavaşça biter
    vol = "+".join("between(t,%.2f,%.2f)" % (a - 0.15, b + 0.1) for a, b in duck) or "0"
    fc = ("[1:a]atrim=start=%.2f:duration=%.2f,asetpts=PTS-STARTPTS,aresample=48000,"
          "volume='if(%s,0.42,0.95)':eval=frame,afade=t=in:d=0.3,afade=t=out:st=%.2f:d=2.2[m];"
          "[0:a]volume=1.15[g];[m][g]amix=inputs=2:duration=first:normalize=0,"
          "loudnorm=I=-14:TP=-1.5:LRA=11[a]") % (MUSIC_FROM, total, vol, total - 2.2)
    out = os.path.abspath(args.out)
    run(["ffmpeg", "-y", "-v", "error", "-i", body, "-i", MUSIC, "-filter_complex", fc,
         "-map", "0:v", "-map", "[a]", "-c:v", "libx264", "-preset", "slow", "-crf", "19", "-maxrate", "10M", "-bufsize", "20M",
         "-profile:v", "high", "-level", "4.1", "-pix_fmt", "yuv420p", "-r", str(FPS),
         "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-movflags", "+faststart", out])
    print("video:", out, "süre %.1f sn" % total)


def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    r = sub.add_parser("record")
    r.add_argument("--godot", required=True)
    r.add_argument("--raw", required=True)
    r.add_argument("--shots", default="")
    e = sub.add_parser("edit")
    e.add_argument("--raw", required=True)
    e.add_argument("--out", required=True)
    a = ap.parse_args()
    record(a) if a.cmd == "record" else edit(a)


if __name__ == "__main__":
    main()
