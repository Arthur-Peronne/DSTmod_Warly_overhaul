"""Create anim/warly_pot_halo.zip: the golden halo shown behind a crock pot (2 to 5 portions).

Usage, from the project root: python3 tools/make_halo.py
One looping animation per pot type and number of portions: cookpot_2 ... portablecookpot_5.
The brightness is not set here but in modmain.lua (HALO_INTENSITY).
"""
import math
import struct
import zipfile

import numpy as np
from PIL import Image

from ktex import encode
from make_build import klei_hash

OUT, NAME = "anim/warly_pot_halo.zip", "warly_pot_halo"

# --- Settings (about 150 pixels = 1 world unit) ---
# Per pot: middle of the dish (x, y; y < 0 is up) and size of the halo
POTS = {
    "cookpot":         (7, -230, 1.10),
    "archive_cookpot": (7, -230, 1.00),
    "portablecookpot": (0, -180, 0.90),
}
RADIUS = {2: 150, 3: 170, 4: 190, 5: 210}  # per number of portions, multiplied by the size above
GLOW_COLOUR = (1.0, 0.80, 0.30)
RAYS_COLOUR = (1.0, 0.93, 0.60)
RAYS = 8           # number of light rays
LOOP_SECONDS = 6   # time for a ray to reach the position of the next one
PULSE = 0.04       # size variation during the loop
FPS = 30

SIZE = 256         # pixels of one drawing


def drawing(alpha, colour):
    """Premultiplied RGBA pixels."""
    rgba = np.dstack([alpha * c for c in colour] + [alpha])
    return (np.clip(rgba, 0, 1) * 255).round().astype("uint8")


def make_atlas():
    y, x = np.mgrid[:SIZE, :SIZE] - SIZE / 2 + 0.5
    # Slightly smaller than the image, so that the edge is fully transparent
    fade = np.clip(1 - np.hypot(x, y) / (SIZE / 2 - 4), 0, 1)
    angle = np.arctan2(y, x)
    glow = 0.9 * fade ** 1.3
    rays = 0.75 * fade * np.clip(np.cos(angle * RAYS / 2) ** 2, 0, 1) ** 3
    return np.hstack([drawing(glow, GLOW_COLOUR), drawing(rays, RAYS_COLOUR)])


def string(text):
    return struct.pack("<i", len(text)) + text.encode()


def hash_table(names):
    return struct.pack("<i", len(names)) + b"".join(
        struct.pack("<I", klei_hash(n)) + string(n) for n in names)


def make_build():
    symbols = {"glow": 0, "rays": 1}  # position in the atlas
    order = sorted(symbols, key=klei_hash)
    half = SIZE / 2
    b = b"BILD" + struct.pack("<3i", 6, len(order), len(order)) + string(NAME)
    b += struct.pack("<i", 1) + string("atlas-0.tex")
    verts = b""
    for i, name in enumerate(order):
        u0, u1 = symbols[name] / 2, (symbols[name] + 1) / 2
        b += struct.pack("<Ii", klei_hash(name), 1)
        b += struct.pack("<ii4f2i", 0, 1, 0, 0, SIZE, SIZE, i * 6, 6)
        a, c, d, e = (-half, -half, u0, 0), (half, -half, u1, 0), (-half, half, u0, 1), (half, half, u1, 1)
        for vx, vy, u, v in (a, c, d, c, e, d):
            verts += struct.pack("<6f", vx, vy, 0, u, v, 0)
    b += struct.pack("<i", len(order) * 6) + verts
    return b + hash_table(order)


def make_anim():
    frames = FPS * LOOP_SECONDS
    body, count = b"", 0
    for pot, (cx, cy, size) in POTS.items():
        for portions, base_radius in RADIUS.items():
            radius = base_radius * size
            count += 1
            body += string(f"{pot}_{portions}")
            body += struct.pack("<BIfI", 255, klei_hash(NAME), FPS, frames)
            for f in range(frames):
                t = f / frames
                scale = radius / (SIZE / 2) * (1 + PULSE * math.sin(2 * math.pi * t))
                turn = 2 * math.pi / RAYS * t
                # Bounding box, no event, 2 elements (the first one is drawn on top)
                body += struct.pack("<4f2I", cx, cy, 2 * radius, 2 * radius, 0, 2)
                for name, angle, z in (("rays", turn, -5), ("glow", 0, 0)):
                    c, s = scale * math.cos(angle), scale * math.sin(angle)
                    body += struct.pack("<3I7f", klei_hash(name), 0, klei_hash(name), c, s, -s, c, cx, cy, z)
    head = b"ANIM" + struct.pack("<5i", 4, count * frames * 2, count * frames, 0, count)
    return head + body + hash_table(["glow", "rays", NAME])


if __name__ == "__main__":
    atlas = make_atlas()
    image = Image.frombytes("RGBa", (atlas.shape[1], atlas.shape[0]), atlas.tobytes())
    with zipfile.ZipFile(OUT, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("anim.bin", make_anim())
        z.writestr("atlas-0.tex", encode(image))
        z.writestr("build.bin", make_build())
    print("Wrote", OUT)
