"""Shared helper: encode a premultiplied image as a Klei .tex (DXT5, full mipmap chain)."""
import io
import struct

from PIL import Image

DDS_HEADER_SIZE = 128


def _dxt5(img):
    # DXT works on 4x4 blocks: pad the smallest levels by stretching them
    w, h = max(4, img.width), max(4, img.height)
    if (w, h) != img.size:
        img = img.resize((w, h), Image.NEAREST)
    buf = io.BytesIO()
    # Relabel RGBa as RGBA so that Pillow writes the premultiplied values untouched
    Image.frombytes("RGBA", img.size, img.tobytes()).save(buf, format="DDS", pixel_format="DXT5")
    return buf.getvalue()[DDS_HEADER_SIZE:]


def encode(img, level0=None):
    """img: premultiplied "RGBa" image, bottom row first. level0: optional ready-made DXT5 data."""
    assert img.mode == "RGBa"
    w, h = img.size
    levels = [(w, h, level0 or _dxt5(img))]
    while (w, h) != (1, 1):
        w, h = max(1, w // 2), max(1, h // 2)
        img = img.resize((w, h), Image.BOX)
        levels.append((w, h, _dxt5(img)))
    # platform=0, compression=2 (DXT5), type=1 (2D), flags=3, fill=0xFFF
    spec = (2 << 4) | (1 << 9) | (len(levels) << 13) | (3 << 18) | (0xFFF << 20)
    out = b"KTEX" + struct.pack("<I", spec)
    out += b"".join(struct.pack("<HHHI", w, h, max(4, w) * 4, len(d)) for w, h, d in levels)
    return out + b"".join(d for _, _, d in levels)
