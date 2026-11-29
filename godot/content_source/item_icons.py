#!/usr/bin/env python3
"""Pixel-art icons for the Julemandens nisser gadgets, drawn pixel by pixel.

Each icon is painted on a 44x32 grid and saved at 2x (88x64, the size of
item_dog_tag.png) with nearest scaling: hard edges, a 1px ink outline, a few
flat shades (ART_DIRECTION.md). Output: godot/themes/items/<id>.png, named by
art.json's optional ids item.<id>.

Run: python3 godot/content_source/item_icons.py
"""
from pathlib import Path

from PIL import Image, ImageDraw

W, H, SCALE = 44, 32, 2
OUT = Path(__file__).resolve().parent.parent / "themes" / "items"

INK = (22, 16, 10, 255)
RED_DARK = (110, 18, 30, 255)
RED = (172, 30, 42, 255)
RED_LIGHT = (214, 62, 70, 255)
SNOW = (236, 242, 250, 255)
SNOW_SHADE = (184, 200, 222, 255)
GOLD_DARK = (176, 116, 32, 255)
GOLD = (240, 196, 80, 255)
GOLD_LIGHT = (255, 238, 160, 255)
WOOD_DARK = (88, 52, 26, 255)
WOOD = (140, 88, 44, 255)
BOOT_DARK = (26, 22, 24, 255)
BOOT = (52, 44, 46, 255)
BOOT_LIGHT = (86, 76, 78, 255)
BUCKLE = (226, 186, 74, 255)


def canvas():
    image = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    return image, ImageDraw.Draw(image)


def outline(image):
    """A 1px ink line around everything drawn (4-neighbourhood)."""
    src = image.copy()
    px, out = src.load(), image.load()
    for y in range(H):
        for x in range(W):
            if px[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < W and 0 <= ny < H and px[nx, ny][3] and px[nx, ny] != INK:
                    out[x, y] = INK
                    break
    return image


def save(image, name):
    OUT.mkdir(parents=True, exist_ok=True)
    outline(image).resize((W * SCALE, H * SCALE), Image.NEAREST).save(OUT / f"{name}.png")


def ball(draw, cx, cy, r, fill, shade):
    draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=fill)
    draw.ellipse((cx - r + 1, cy, cx + r, cy + r), fill=shade)
    draw.ellipse((cx - r + 1, cy - r + 1, cx + r - 1, cy + r - 2), fill=fill)


def nissehue():
    image, d = canvas()
    # The cone, its tip drooping to the right over the brim.
    d.polygon([(9, 25), (34, 25), (31, 14), (27, 7), (21, 4), (15, 9), (11, 17)], fill=RED)
    d.polygon([(21, 4), (27, 7), (33, 9), (38, 12), (37, 15), (31, 14), (27, 9)], fill=RED)
    d.polygon([(9, 25), (11, 17), (15, 9), (17, 12), (14, 25)], fill=RED_LIGHT)   # lit from the left
    d.polygon([(28, 25), (31, 14), (34, 25)], fill=RED_DARK)
    d.polygon([(31, 14), (37, 15), (38, 12), (33, 11)], fill=RED_DARK)
    for x, y in ((18, 18), (24, 15), (21, 21)):   # wool texture
        d.point((x, y), fill=RED_DARK)
    # The white fur brim, a rounded band.
    d.rounded_rectangle((6, 23, 37, 29), radius=3, fill=SNOW)
    d.line((8, 28, 35, 28), fill=SNOW_SHADE)
    for x in range(9, 36, 4):
        d.point((x, 26), fill=SNOW_SHADE)
    # The bobble.
    ball(d, 38, 15, 3, SNOW, SNOW_SHADE)
    save(image, "nissehue")


def tryllestav():
    image, d = canvas()
    # The rod, bottom left to top right, gold-capped.
    d.line((6, 29, 26, 11), fill=WOOD, width=3)
    d.line((6, 28, 25, 11), fill=WOOD_DARK, width=1)
    d.line((7, 30, 9, 28), fill=GOLD, width=2)
    d.line((22, 16, 24, 14), fill=GOLD, width=3)
    # The star.
    cx, cy = 30, 8
    star = [(30, 1), (32, 6), (37, 6), (33, 9), (35, 14), (30, 11), (25, 14), (27, 9), (23, 6), (28, 6)]
    d.polygon(star, fill=GOLD)
    d.polygon([(30, 1), (32, 6), (30, 8), (28, 6)], fill=GOLD_LIGHT)
    d.polygon([(30, 11), (35, 14), (33, 9), (30, 9)], fill=GOLD_DARK)
    # Sparkles.
    for x, y in ((39, 3), (40, 13), (19, 4), (38, 20)):
        d.point((x, y), fill=GOLD_LIGHT)
        d.point((x - 1, y), fill=GOLD)
        d.point((x + 1, y), fill=GOLD)
        d.point((x, y - 1), fill=GOLD)
        d.point((x, y + 1), fill=GOLD)
    save(image, "tryllestav")


def luffe(d, x, flip=False):
    """One mitten: the palm, the thumb out to one side, a white cuff."""
    s = -1 if flip else 1
    def px(v):
        return x + s * v
    palm = [(px(2), 22), (px(2), 9), (px(4), 5), (px(9), 4), (px(12), 6), (px(13), 11), (px(13), 22)]
    d.polygon(palm, fill=RED)
    d.polygon([(px(13), 15), (px(16), 12), (px(18), 13), (px(17), 17), (px(13), 21)], fill=RED)   # thumb
    d.polygon([(px(3), 21), (px(3), 10), (px(5), 6), (px(6), 7), (px(5), 21)], fill=RED_LIGHT)
    d.line((px(12), 8, px(12), 21), fill=RED_DARK)
    d.line((px(7), 9, px(10), 9), fill=SNOW_SHADE)   # a stitched snowflake band
    d.point((px(8), 12), fill=SNOW)
    d.point((px(10), 13), fill=SNOW)
    d.point((px(6), 13), fill=SNOW)
    left, right = sorted((px(1), px(14)))
    d.rounded_rectangle((left, 22, right, 28), radius=2, fill=SNOW)
    d.line((left + 1, 27, right - 1, 27), fill=SNOW_SHADE)


def julemandens_luffer():
    image, d = canvas()
    luffe(d, 20, flip=True)   # thumbs out, a pair laid side by side
    luffe(d, 24)
    save(image, "julemandens_luffer")


def stoevle(d, x):
    """One black boot, toe to the right, with a white fur top and a gold buckle."""
    d.polygon([(x + 2, 10), (x + 11, 10), (x + 11, 21), (x + 17, 22), (x + 19, 25), (x + 19, 29), (x + 1, 29), (x + 1, 22)], fill=BOOT)
    d.polygon([(x + 2, 11), (x + 4, 11), (x + 4, 28), (x + 2, 28)], fill=BOOT_LIGHT)
    d.line((x + 1, 29, x + 19, 29), fill=BOOT_DARK)
    d.line((x + 11, 22, x + 17, 23), fill=BOOT_LIGHT)
    d.rectangle((x + 1, 17, x + 11, 19), fill=BOOT_DARK)   # strap
    d.rectangle((x + 5, 16, x + 8, 20), fill=BUCKLE)
    d.rectangle((x + 6, 17, x + 7, 19), fill=BOOT_DARK)
    d.rounded_rectangle((x, 5, x + 13, 11), radius=2, fill=SNOW)
    d.line((x + 1, 10, x + 12, 10), fill=SNOW_SHADE)


def julemandens_stoevler():
    image, d = canvas()
    stoevle(d, 2)
    stoevle(d, 22)
    save(image, "julemandens_stoevler")


if __name__ == "__main__":
    nissehue()
    tryllestav()
    julemandens_luffer()
    julemandens_stoevler()
    print("wrote", ", ".join(sorted(p.name for p in OUT.glob("*.png"))), "to", OUT)
