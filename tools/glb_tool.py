#!/usr/bin/env python3
"""GLB yardımcı aracı: dokuları küçültür (mobil için) veya animasyon dosyalarından görselleri çıkarır.

Kullanım:
  glb_tool.py shrink  in.glb out.glb [max_px] [jpeg_quality]
  glb_tool.py strip   in.glb out.glb        # görselleri/malzemeleri siler (sadece animasyon için)
"""
import io
import json
import struct
import sys


def read_glb(path):
    b = open(path, "rb").read()
    magic, ver, length = struct.unpack("<4sII", b[:12])
    assert magic == b"glTF", "not a glb"
    off = 12
    js, bin_ = None, b""
    while off < len(b):
        cl, ct = struct.unpack("<II", b[off:off + 8])
        chunk = b[off + 8:off + 8 + cl]
        if ct == 0x4E4F534A:
            js = json.loads(chunk)
        elif ct == 0x004E4942:
            bin_ = chunk
        off += 8 + cl
    return js, bin_


def write_glb(path, js, views_data):
    # views_data: list of bytes per bufferView (index-aligned)
    blob = bytearray()
    for i, data in enumerate(views_data):
        while len(blob) % 4:
            blob += b"\0"
        js["bufferViews"][i]["byteOffset"] = len(blob)
        js["bufferViews"][i]["byteLength"] = len(data)
        blob += data
    while len(blob) % 4:
        blob += b"\0"
    js["buffers"] = [{"byteLength": len(blob)}]
    jb = json.dumps(js, separators=(",", ":")).encode()
    while len(jb) % 4:
        jb += b" "
    total = 12 + 8 + len(jb) + 8 + len(blob)
    out = struct.pack("<4sII", b"glTF", 2, total)
    out += struct.pack("<II", len(jb), 0x4E4F534A) + jb
    out += struct.pack("<II", len(blob), 0x004E4942) + bytes(blob)
    open(path, "wb").write(out)


def views(js, bin_):
    res = []
    for v in js.get("bufferViews", []):
        o = v.get("byteOffset", 0)
        res.append(bin_[o:o + v["byteLength"]])
    return res


def compact(js, data):
    """Kullanılmayan bufferView'ları at, indeksleri yeniden numarala."""
    used = set()
    for a in js.get("accessors", []):
        if "bufferView" in a:
            used.add(a["bufferView"])
        sp = a.get("sparse")
        if sp:
            used.add(sp["indices"]["bufferView"])
            used.add(sp["values"]["bufferView"])
    for im in js.get("images", []):
        if "bufferView" in im:
            used.add(im["bufferView"])
    order = sorted(used)
    remap = {old: new for new, old in enumerate(order)}
    js["bufferViews"] = [js["bufferViews"][i] for i in order]
    data = [data[i] for i in order]
    for a in js.get("accessors", []):
        if "bufferView" in a:
            a["bufferView"] = remap[a["bufferView"]]
        sp = a.get("sparse")
        if sp:
            sp["indices"]["bufferView"] = remap[sp["indices"]["bufferView"]]
            sp["values"]["bufferView"] = remap[sp["values"]["bufferView"]]
    for im in js.get("images", []):
        if "bufferView" in im:
            im["bufferView"] = remap[im["bufferView"]]
    return js, data


def shrink(src, dst, max_px=1024, q=85):
    from PIL import Image
    js, bin_ = read_glb(src)
    data = views(js, bin_)
    for im in js.get("images", []):
        bv = im["bufferView"]
        img = Image.open(io.BytesIO(data[bv]))
        has_alpha = img.mode in ("RGBA", "LA") and img.getextrema()[-1][0] < 250
        w, h = img.size
        s = min(1.0, max_px / max(w, h))
        if s < 1.0:
            img = img.resize((max(1, int(w * s)), max(1, int(h * s))), Image.LANCZOS)
        buf = io.BytesIO()
        if has_alpha:
            img.save(buf, "PNG", optimize=True)
            im["mimeType"] = "image/png"
        else:
            img.convert("RGB").save(buf, "JPEG", quality=q, optimize=True)
            im["mimeType"] = "image/jpeg"
        data[bv] = buf.getvalue()
    write_glb(dst, js, data)


def strip(src, dst):
    js, bin_ = read_glb(src)
    data = views(js, bin_)
    js.pop("images", None)
    js.pop("textures", None)
    js.pop("samplers", None)
    js["materials"] = [{"name": "M"}]
    for m in js.get("meshes", []):
        for p in m["primitives"]:
            p["material"] = 0
            a = p.get("attributes", {})
            for k in list(a.keys()):
                if k.startswith("TEXCOORD") or k.startswith("COLOR") or k == "TANGENT":
                    del a[k]
    # kullanılmayan accessor'ları sıfırlamak karmaşık; sadece bufferView'ları sıkıştır
    used_acc = set()
    for m in js.get("meshes", []):
        for p in m["primitives"]:
            used_acc.update(p.get("attributes", {}).values())
            if "indices" in p:
                used_acc.add(p["indices"])
            for t in p.get("targets", []):
                used_acc.update(t.values())
    for s in js.get("skins", []):
        if "inverseBindMatrices" in s:
            used_acc.add(s["inverseBindMatrices"])
    for an in js.get("animations", []):
        for sm in an["samplers"]:
            used_acc.add(sm["input"])
            used_acc.add(sm["output"])
    acc = js.get("accessors", [])
    remap = {}
    new_acc = []
    for i, a in enumerate(acc):
        if i in used_acc:
            remap[i] = len(new_acc)
            new_acc.append(a)
    js["accessors"] = new_acc
    for m in js.get("meshes", []):
        for p in m["primitives"]:
            p["attributes"] = {k: remap[v] for k, v in p.get("attributes", {}).items()}
            if "indices" in p:
                p["indices"] = remap[p["indices"]]
            if "targets" in p:
                p["targets"] = [{k: remap[v] for k, v in t.items()} for t in p["targets"]]
    for s in js.get("skins", []):
        if "inverseBindMatrices" in s:
            s["inverseBindMatrices"] = remap[s["inverseBindMatrices"]]
    for an in js.get("animations", []):
        for sm in an["samplers"]:
            sm["input"] = remap[sm["input"]]
            sm["output"] = remap[sm["output"]]
    js, data = compact(js, data)
    write_glb(dst, js, data)


if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd == "shrink":
        mp = int(sys.argv[4]) if len(sys.argv) > 4 else 1024
        q = int(sys.argv[5]) if len(sys.argv) > 5 else 85
        shrink(sys.argv[2], sys.argv[3], mp, q)
    elif cmd == "strip":
        strip(sys.argv[2], sys.argv[3])
    else:
        print(__doc__)
