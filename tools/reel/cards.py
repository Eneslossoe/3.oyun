#!/usr/bin/env python3
"""Reels videosu için başlık katmanları (1080x1920, saydam PNG).

Oyunun kendi yazı tipleri (Cinzel, Marcellus; assets/fonts, OFL) woff2 olarak gelir ve Türkçe
harfler ayrı "ext" alt kümesindedir: harf harf uygun dosyaya düşülür.
Kullanım: python3 cards.py <çıktı_klasörü>  (make_reel.py çağırır)
"""
import os
import sys

from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FONT_DIR = os.path.join(ROOT, "assets", "fonts")
W, H = 1080, 1920
GOLD = (242, 196, 107)
CREAM = (250, 240, 220)


class Face:
    """Ana dosya + ek (latin-ext) dosya: her harf hangisinde varsa onunla çizilir."""

    def __init__(self, base, size, tmp):
        self.fonts = []
        for name in (base, base + "_ext"):
            ttf = os.path.join(tmp, name + ".ttf")
            if not os.path.exists(ttf):
                f = TTFont(os.path.join(FONT_DIR, name + ".woff2"))
                f.flavor = None
                f.save(ttf)
            cmap = set(TTFont(ttf).getBestCmap().keys())
            self.fonts.append((ImageFont.truetype(ttf, size), cmap))

    def font_for(self, ch):
        for f, cmap in self.fonts:
            if ord(ch) in cmap:
                return f
        return self.fonts[0][0]

    def runs(self, text):
        out = []
        for ch in text:
            f = self.font_for(ch)
            if out and out[-1][1] is f:
                out[-1][0] += ch
            else:
                out.append([ch, f])
        return out

    def width(self, text, tracking=0):
        return sum(f.getlength(s) for s, f in self.runs(text)) + tracking * max(0, len(text) - 1)

    def draw(self, d, xy, text, fill, tracking=0):
        x, y = xy
        for s, f in self.runs(text):
            if tracking:
                for ch in s:
                    d.text((x, y), ch, font=f, fill=fill)
                    x += f.getlength(ch) + tracking
            else:
                d.text((x, y), s, font=f, fill=fill)
                x += f.getlength(s)


def shadowed(layer_fn, blur=10, alpha=200, offset=(0, 5)):
    """Yazıyı koyu, yumuşak gölgeyle çiz (her zeminde okunur)."""
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    layer_fn(ImageDraw.Draw(sh), (0, 0, 0, alpha), offset)
    sh = sh.filter(ImageFilter.GaussianBlur(blur))
    fg = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    layer_fn(ImageDraw.Draw(fg), None, (0, 0))
    return Image.alpha_composite(sh, fg)


_GRAD = None


def top_gradient(h=760, a0=175):
    global _GRAD
    if _GRAD is None:
        col = Image.new("L", (1, H), 0)
        for y in range(h):
            col.putpixel((0, y), int(a0 * (1.0 - y / h) ** 1.6))
        _GRAD = Image.new("RGBA", (W, H), (8, 5, 3, 0))
        _GRAD.putalpha(col.resize((W, H)))
    return _GRAD


def caption(tmp, kicker, main, y=250, main_size=92):
    """Üstte küçük altın satır + büyük ana satır(lar)."""
    fk = Face("marcellus", 44, tmp)
    fm = Face("cinzel_700", main_size, tmp)
    lines = main.split("\n")
    # satır çok uzunsa küçült
    while max(fm.width(l, 2) for l in lines) > W - 120 and main_size > 50:
        main_size -= 4
        fm = Face("cinzel_700", main_size, tmp)

    def layer(d, col, off):
        ox, oy = off
        yy = y
        if kicker:
            kw = fk.width(kicker, 6)
            fk.draw(d, ((W - kw) / 2 + ox, yy + oy), kicker, col or GOLD, 6)
            yy += 70
            # ince altın çizgi
            if col is None:
                d.line([(W / 2 - 70, yy - 12), (W / 2 + 70, yy - 12)], fill=GOLD + (220,), width=3)
            yy += 8
        for l in lines:
            lw = fm.width(l, 2)
            fm.draw(d, ((W - lw) / 2 + ox, yy + oy), l, col or CREAM, 2)
            yy += int(main_size * 1.12)

    img = Image.alpha_composite(top_gradient(), shadowed(layer))
    return img


def end_card(tmp):
    """Kapanış kartı: koyu zemin, defne çelenkli miğfer, oyunun adı ve davet."""
    bg = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # ortası sıcak, kenarları koyu (yarı saydam: altındaki görüntü hafif sezilsin)
    vign = Image.new("L", (W, H), 0)
    dv = ImageDraw.Draw(vign)
    for i in range(40):
        r = 1.0 - i / 40
        dv.ellipse([W / 2 - 900 * r, H / 2 - 1300 * r, W / 2 + 900 * r, H / 2 + 1300 * r], fill=int(255 * (i / 40) ** 0.7))
    base = Image.new("RGBA", (W, H), (26, 12, 6, 255))
    warm = Image.new("RGBA", (W, H), (92, 36, 14, 255))
    bg = Image.composite(warm, base, vign.filter(ImageFilter.GaussianBlur(40)))
    bg.putalpha(232)
    laurel = Image.open(os.path.join(ROOT, "assets", "ui", "laurel.png")).convert("RGBA")
    helmet = Image.open(os.path.join(ROOT, "assets", "ui", "logo_helmet.png")).convert("RGBA")
    lw = 620
    laurel = laurel.resize((lw, int(laurel.height * lw / laurel.width)), Image.LANCZOS)
    hw = 330
    helmet = helmet.resize((hw, hw), Image.LANCZOS)
    ly = 470
    bg.alpha_composite(laurel, ((W - lw) // 2, ly))
    bg.alpha_composite(helmet, ((W - hw) // 2, ly + 40))
    f1 = Face("cinzel_700", 96, tmp)
    f2 = Face("cinzel_700", 210, tmp)
    f3 = Face("marcellus", 54, tmp)

    def layer(d, col, off):
        ox, oy = off
        t1 = "LOSSO-I"
        d_y = ly + laurel.height + 70
        f1.draw(d, ((W - f1.width(t1, 4)) / 2 + ox, d_y + oy), t1, col or GOLD, 4)
        t2 = "LUDUS"
        f2.draw(d, ((W - f2.width(t2, 6)) / 2 + ox, d_y + 105 + oy), t2, col or GOLD, 6)
        t3 = "ARENAYA ADIM AT"
        f3.draw(d, ((W - f3.width(t3, 10)) / 2 + ox, d_y + 370 + oy), t3, col or CREAM, 10)

    return Image.alpha_composite(bg, shadowed(layer, blur=12, alpha=230, offset=(0, 8)))


CAPTIONS = {
    "c_duel": ("ANTİK EFES", "KÖLEYDİN.\nŞİMDİ ARENADASIN."),
    "c_crowd": ("BİNLERCE SEYİRCİ", "ADINI\nHAYKIRSIN"),
    "c_hero": ("GLADYATÖRÜNÜ SEÇ", "MURMILLO MU,\nHOPLOMACHUS MU?"),
    "c_menu": ("EKİPMAN · MAĞAZA · ÖDÜLLER", "SİLAHINI KUŞAN"),
    "c_ludus": ("LUDUS KALLISTRATOS", "TER DÖK,\nGÜÇLEN"),
    "c_aerial": ("AÇIK DÜNYA", "ANTİK EFES'İ\nKEŞFET"),
    "c_town": ("CANLI BİR ŞEHİR", "PAZAR, TAPINAK,\nHALK"),
    "c_night": ("GECE VE GÜNDÜZ", "YAŞAYAN\nBİR DÜNYA"),
    "c_taunt": ("RAKİBİN KONUŞUR", "SANA\nMEYDAN OKUR"),
    "c_combat": ("YÖNLÜ DÖVÜŞ", "MÜKEMMEL\nSAVUNMA"),
    "c_finish": ("KANLI FİNAL", "İNFAZ ET!"),
    "c_win": ("ZAFER", "HALK SENİ\nALKIŞLASIN"),
    "c_coop": ("ÇOK OYUNCULU", "ARKADAŞINLA\nCO-OP SAVAŞ"),
}


def subtitle(tmp, speaker, text, width=960):
    """Diyalog altyazısı: altın konuşan adı + krem satır(lar), yarı saydam koyu zemin."""
    fs = Face("marcellus", 38, tmp)
    ft = Face("marcellus", 52, tmp)
    words, lines, cur = text.split(), [], ""
    for w_ in words:
        t = (cur + " " + w_).strip()
        if ft.width(t) > width - 60 and cur:
            lines.append(cur)
            cur = w_
        else:
            cur = t
    if cur:
        lines.append(cur)
    lh = 64
    h = 30 + 48 + lh * len(lines) + 26
    img = Image.new("RGBA", (W, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    x0 = (W - width) // 2
    d.rounded_rectangle([x0, 0, x0 + width, h - 1], radius=22, fill=(10, 6, 4, 165))
    name = speaker.upper()
    fs.draw(d, ((W - fs.width(name, 4)) / 2, 24), name, GOLD, 4)
    y = 30 + 48
    for l in lines:
        ft.draw(d, ((W - ft.width(l)) / 2, y), l, CREAM)
        y += lh
    return img


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "."
    os.makedirs(out, exist_ok=True)
    tmp = os.path.join(out, "_fonts")
    os.makedirs(tmp, exist_ok=True)
    for name, (k, m) in CAPTIONS.items():
        caption(tmp, k, m).save(os.path.join(out, name + ".png"))
    end_card(tmp).save(os.path.join(out, "end_card.png"))
    print("kartlar:", out)


if __name__ == "__main__":
    main()
