#!/usr/bin/env python3
"""The ending picture of Julemandens nisser: Alma and Julemanden together under the lit star.

Composed from the two delivered portraits (assets/textures/portraits/alma.png and
julemanden.png, 256x256 pixel art) at an integer 2x, with everything else painted on
a 2-pixel grid so the picture keeps one pixel size: a night-blue sky with snow and
sparkles, two gold-and-wood frames leaning together (Alma's in front), the Christmas
star shining above them, and a snowdrift across the bottom. 960x640, like
screens/victory.png. Output: godot/themes/screens/jul_ending_composed.png.

This is the fallback. The picture the game shows (godot/themes/screens/jul_ending.png, art id
screen.victory.jul) is an OpenAI image made from the same two portraits; its full-size
original is godot/content_source/generated/jul_ending_openai_1536.png, downscaled to 960x640.

Run: python3 godot/content_source/jul_ending.py
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
PORTRAITS = ROOT / "assets" / "textures" / "portraits"
OUT = Path(__file__).resolve().parent.parent / "themes" / "screens" / "jul_ending_composed.png"

W, H, PX = 960, 640, 2          # the picture, and the size of one painted pixel
GW, GH = W // PX, H // PX       # the painting grid

SKY_TOP = (12, 22, 42)
SKY_LOW = (30, 46, 78)
INK = (22, 16, 10, 255)
WOOD_DARK = (70, 40, 20, 255)
WOOD = (118, 72, 34, 255)
GOLD_DARK = (168, 112, 34, 255)
GOLD = (232, 184, 72, 255)
GOLD_LIGHT = (255, 232, 150, 255)
STAR_CORE = (255, 250, 220, 255)
SNOW = (234, 241, 250, 255)
SNOW_SHADE = (186, 204, 228, 255)
SNOW_DEEP = (150, 172, 206, 255)


def sky() -> Image.Image:
    image = Image.new("RGBA", (GW, GH))
    draw = ImageDraw.Draw(image)
    for y in range(GH):   # banded, not smooth: a few flat steps of blue
        t = round((y / GH) * 7) / 7
        colour = tuple(round(a + (b - a) * t) for a, b in zip(SKY_TOP, SKY_LOW)) + (255,)
        draw.line((0, y, GW, y), fill=colour)
    rng = random.Random(24)
    for _ in range(150):   # far snow and stars
        x, y = rng.randrange(GW), rng.randrange(GH)
        shade = rng.choice([(120, 140, 180, 255), (170, 186, 214, 255), (220, 228, 244, 255)])
        draw.point((x, y), fill=shade)
    return image


def frame(draw: ImageDraw.ImageDraw, box):
    """A carved frame on the painting grid: ink, wood, a gold bead, the opening."""
    x0, y0, x1, y1 = box
    draw.rectangle((x0 - 9, y0 - 9, x1 + 8, y1 + 8), fill=INK)
    draw.rectangle((x0 - 8, y0 - 8, x1 + 7, y1 + 7), fill=WOOD)
    draw.rectangle((x0 - 8, y1 + 2, x1 + 7, y1 + 7), fill=WOOD_DARK)        # the lower rail in shade
    draw.rectangle((x1 + 2, y0 - 8, x1 + 7, y1 + 7), fill=WOOD_DARK)
    draw.rectangle((x0 - 4, y0 - 4, x1 + 3, y1 + 3), fill=GOLD_DARK)
    draw.rectangle((x0 - 4, y0 - 4, x1 + 2, y0 - 3), fill=GOLD_LIGHT)       # light from the star above
    draw.rectangle((x0 - 4, y0 - 4, x0 - 3, y1 + 2), fill=GOLD)
    draw.rectangle((x0 - 1, y0 - 1, x1, y1), fill=INK)
    for cx, cy in ((x0 - 6, y0 - 6), (x1 + 5, y0 - 6), (x0 - 6, y1 + 5), (x1 + 5, y1 + 5)):   # corner studs
        draw.rectangle((cx - 1, cy - 1, cx + 1, cy + 1), fill=GOLD)
        draw.point((cx - 1, cy - 1), fill=GOLD_LIGHT)


def star(draw: ImageDraw.ImageDraw, cx: int, cy: int):
    # The glow: rings of light, stepped, then rays.
    for radius, alpha in ((40, 36), (31, 60), (23, 92), (17, 132)):
        draw.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), fill=(255, 226, 140, alpha))
    for angle in range(0, 360, 45):
        a = math.radians(angle)
        length = 54 if angle % 90 == 0 else 38
        for step in range(18, length):
            x, y = round(cx + math.cos(a) * step), round(cy + math.sin(a) * step)
            draw.point((x, y), fill=(255, 240, 180, max(30, 200 - step * 4)))
    points = []
    for corner in range(10):
        angle = -math.pi / 2 + corner * math.pi / 5
        radius = 17 if corner % 2 == 0 else 7
        points.append((round(cx + math.cos(angle) * radius), round(cy + math.sin(angle) * radius)))
    outline = [(x + (1 if x > cx else -1 if x < cx else 0), y + (1 if y > cy else -1 if y < cy else 0)) for x, y in points]
    draw.polygon(outline, fill=GOLD_DARK)
    draw.polygon(points, fill=GOLD)
    draw.polygon([points[0], points[1], (cx, cy), points[9]], fill=GOLD_LIGHT)
    draw.rectangle((cx - 1, cy - 1, cx + 1, cy + 1), fill=STAR_CORE)


def sparkle(draw: ImageDraw.ImageDraw, x: int, y: int, size: int):
    draw.point((x, y), fill=STAR_CORE)
    for d in range(1, size + 1):
        fade = (255, 244, 200, max(60, 255 - d * 70))
        for px, py in ((x + d, y), (x - d, y), (x, y + d), (x, y - d)):
            draw.point((px, py), fill=fade)


def drift(draw: ImageDraw.ImageDraw):
    """Snow banked across the bottom, over the frames' feet."""
    top = []
    for x in range(GW + 1):
        y = GH - 22 + round(4 * math.sin(x / 23.0) + 3 * math.sin(x / 9.0 + 1.3))
        top.append((x, y))
    draw.polygon(top + [(GW, GH), (0, GH)], fill=SNOW_SHADE)
    draw.polygon([(x, y + 3) for x, y in top] + [(GW, GH), (0, GH)], fill=SNOW)
    draw.line(top, fill=SNOW)
    rng = random.Random(7)
    for _ in range(60):
        x = rng.randrange(GW)
        y = rng.randrange(GH - 12, GH)
        draw.point((x, y), fill=SNOW_DEEP if rng.random() < 0.6 else SNOW_SHADE)


def main():
    alma = Image.open(PORTRAITS / "alma.png").convert("RGBA")
    santa = Image.open(PORTRAITS / "julemanden.png").convert("RGBA")
    picture = sky().resize((W, H), Image.NEAREST)

    # The frames, leaning together: Julemanden behind on the right, Alma in front.
    size = alma.width * PX // PX          # the portrait's own pixels, shown at 2x: 512 on the picture
    left = (12, 46, 12 + 256, 46 + 256)    # on the painting grid (256 grid px = 512 px)
    right = (212, 40, 212 + 256, 40 + 256)
    behind = Image.new("RGBA", (GW, GH), (0, 0, 0, 0))
    frame(ImageDraw.Draw(behind), right)
    picture.alpha_composite(behind.resize((W, H), Image.NEAREST))
    picture.alpha_composite(santa.resize((santa.width * PX, santa.height * PX), Image.NEAREST), (right[0] * PX, right[1] * PX))
    front = Image.new("RGBA", (GW, GH), (0, 0, 0, 0))
    frame(ImageDraw.Draw(front), left)
    picture.alpha_composite(front.resize((W, H), Image.NEAREST))
    picture.alpha_composite(alma.resize((alma.width * PX, alma.height * PX), Image.NEAREST), (left[0] * PX, left[1] * PX))

    # Over them: the star where the frames meet, sparkles, and the snowdrift.
    over = Image.new("RGBA", (GW, GH), (0, 0, 0, 0))
    draw = ImageDraw.Draw(over)
    star(draw, 240, 24)
    for x, y, s in ((60, 14, 2), (420, 18, 2), (330, 8, 1), (150, 6, 1), (470, 120, 1), (6, 150, 1), (205, 300, 1), (290, 302, 2)):
        sparkle(draw, x, y, s)
    drift(draw)
    picture.alpha_composite(over.resize((W, H), Image.NEAREST))

    OUT.parent.mkdir(parents=True, exist_ok=True)
    picture.convert("RGB").save(OUT)
    print("wrote", OUT, picture.size, "portraits at", size * PX // 256, "x")


if __name__ == "__main__":
    main()
