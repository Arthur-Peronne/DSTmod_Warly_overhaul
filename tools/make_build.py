"""Merge selected symbols from Klei build zips into one new build with a unique name.

Usage: python3 make_build.py out.zip build_name  src.zip:old_symbol:new_symbol ...
Compressed DXT5 blocks are copied as is, so the artwork is not re-encoded.
"""
import struct
import sys
import zipfile
from pathlib import Path

from PIL import Image

from ktex import encode


def klei_hash(text):
    h = 0
    for c in text.lower():
        h = (ord(c) + (h << 6) + (h << 16) - h) & 0xFFFFFFFF
    return h


class Reader:
    def __init__(self, data):
        self.data, self.pos = data, 0

    def read(self, fmt):
        out = struct.unpack_from("<" + fmt, self.data, self.pos)
        self.pos += struct.calcsize("<" + fmt)
        return out

    def string(self):
        n, = self.read("i")
        out = self.data[self.pos:self.pos + n].decode()
        self.pos += n
        return out


def load(path):
    with zipfile.ZipFile(path) as z:
        r = Reader(z.read("build.bin"))
        assert r.read("4s")[0] == b"BILD"
        version, nsym, _ = r.read("3i")
        assert version == 6
        r.string()
        atlases = [r.string() for _ in range(r.read("i")[0])]
        symbols = {}
        for _ in range(nsym):
            h, n = r.read("Ii")
            symbols[h] = [r.read("ii4f2i") for _ in range(n)]
        verts = [r.read("6f") for _ in range(r.read("i")[0])]
        names = {}
        for _ in range(r.read("i")[0]):
            h, = r.read("I")
            names[h] = r.string()
        assert r.pos == len(r.data), "unparsed bytes left"
        assert all(klei_hash(n) == h for h, n in names.items()), "hash mismatch"
        tex = []
        for a in atlases:
            t = z.read(a)
            spec, = struct.unpack_from("<I", t, 4)
            assert (spec >> 4) & 31 == 2, "expected DXT5"
            w, hgt, _, size = struct.unpack_from("<HHHI", t, 8)
            start = 8 + 10 * ((spec >> 13) & 31)
            tex.append((w, hgt, t[start:start + size]))
    return {names[h]: f for h, f in symbols.items()}, verts, tex


def main(out, build_name, *specs):
    items, cache = [], {}
    for spec in specs:
        path, old, new = spec.rsplit(":", 2)
        symbols, verts, tex = cache.setdefault(path, None) or load(path)
        cache[path] = (symbols, verts, tex)
        for fr in symbols[old]:
            vs = verts[fr[6]:fr[6] + fr[7]]
            pages = {int(v[5]) for v in vs}
            assert len(pages) == 1
            w, h, px = tex[pages.pop()]
            us, vv = [v[3] * w for v in vs], [v[4] * h for v in vs]
            # Block-aligned bounding box, in 4x4 blocks
            box = (int(min(us) // 4), int(min(vv) // 4),
                   int(-(-max(us) // 4)), int(-(-max(vv) // 4)))
            items.append(dict(sym=new, fr=fr, vs=vs, w=w, h=h, px=px, box=box))

    # Shelf packing, with a four-block gap so that mipmaps do not bleed
    size = 1024
    gap = 4
    x = y = gap
    shelf = 0
    for it in sorted(items, key=lambda i: i["box"][1] - i["box"][3]):
        bw, bh = it["box"][2] - it["box"][0], it["box"][3] - it["box"][1]
        if x + bw + gap > size // 4:
            x, y, shelf = gap, y + shelf + gap, 0
        it["at"] = (x, y)
        x, shelf = x + bw + gap, max(shelf, bh)
    height = 256
    while (y + shelf + gap) * 4 > height:
        height *= 2

    row = size // 4 * 16
    page = bytearray(row * (height // 4))
    out_verts, syms = [], {}
    for it in items:
        (x0, y0, x1, y1), (ax, ay) = it["box"], it["at"]
        src_row = it["w"] // 4 * 16
        for j in range(y1 - y0):
            s, d = (y0 + j) * src_row + x0 * 16, (ay + j) * row + ax * 16
            page[d:d + (x1 - x0) * 16] = it["px"][s:s + (x1 - x0) * 16]
        fr = it["fr"]
        start = len(out_verts)
        for vx, vy, vz, u, v, _ in it["vs"]:
            out_verts.append((vx, vy, vz, (u * it["w"] + (ax - x0) * 4) / size,
                              (v * it["h"] + (ay - y0) * 4) / height, 0.0))
        syms.setdefault(it["sym"], []).append((*fr[:6], start, len(it["vs"])))

    def string(t):
        return struct.pack("<i", len(t)) + t.encode()

    order = sorted(syms, key=klei_hash)
    b = b"BILD" + struct.pack("<3i", 6, len(order), len(items)) + string(build_name)
    b += struct.pack("<i", 1) + string("atlas-0.tex")
    for n in order:
        b += struct.pack("<Ii", klei_hash(n), len(syms[n]))
        b += b"".join(struct.pack("<ii4f2i", *f) for f in syms[n])
    b += struct.pack("<i", len(out_verts)) + b"".join(struct.pack("<6f", *v) for v in out_verts)
    b += struct.pack("<i", len(order))
    b += b"".join(struct.pack("<I", klei_hash(n)) + string(n) for n in order)

    img = Image.frombytes("RGBA", (size, height), bytes(page), "bcn", (3,))
    t = encode(Image.frombytes("RGBa", img.size, img.tobytes()), level0=bytes(page))
    Path(out).parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("atlas-0.tex", t)
        z.writestr("build.bin", b)
    print("Wrote", out, order)


if __name__ == "__main__":
    main(*sys.argv[1:])
