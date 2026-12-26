"""Convert a PNG into a Klei .tex texture and its atlas .xml.

Usage: python3 png2ktex.py input.png output_dir prefab_name
"""
import sys
from pathlib import Path

from PIL import Image

from ktex import encode


def main(src, out_dir, name):
    img = Image.open(src).convert("RGBA").convert("RGBa")
    w, h = img.size
    if w % 4 or h % 4:
        sys.exit(f"Dimensions must be multiples of 4, got {w}x{h}")
    out = Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    # Klei textures are stored bottom row first
    (out / f"{name}.tex").write_bytes(encode(img.transpose(Image.Transpose.FLIP_TOP_BOTTOM)))
    # Half-texel inset avoids sampling outside the image borders
    u, v = 0.5 / w, 0.5 / h
    (out / f"{name}.xml").write_text(
        f'<Atlas><Texture filename="{name}.tex" /><Elements>'
        f'<Element name="{name}.tex" u1="{u}" u2="{1 - u}" v1="{v}" v2="{1 - v}" />'
        "</Elements></Atlas>\n"
    )
    print(f"Wrote {out / name}.tex ({w}x{h}) and .xml")


if __name__ == "__main__":
    main(*sys.argv[1:4])
