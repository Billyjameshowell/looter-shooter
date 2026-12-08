#!/usr/bin/env python3
"""Rebuild transparent gameplay sprites from the in-repo sheets.

Hero and combat FX are cut out of the half-resolution sheets. Enemies and
NPCs only exist as individual frames, so those are keyed and pixel-doubled
to sit at the same scale as the hero cutouts.
"""

from collections import deque
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SPRITES = ROOT / "assets" / "sprites"

HERO_FRAMES = [
    ("down", (60, 51, 210, 225)),
    ("down_right", (231, 50, 390, 230)),
    ("right", (431, 50, 576, 234)),
    ("up_right", (589, 56, 716, 229)),
    ("up", (46, 266, 189, 443)),
    ("up_left", (236, 267, 357, 439)),
    ("left", (410, 265, 546, 443)),
    ("down_left", (598, 267, 719, 447)),
]

FX_FRAMES = {
    "bullet": (71, 86, 167, 106),
    "spark": (217, 32, 343, 149),
    "splatter_green": (390, 16, 560, 175),
    "splatter_red": (560, 16, 750, 175),
    "grenade": (65, 200, 127, 301),
    "explosion_1": (193, 245, 250, 295),
    "explosion_2": (298, 225, 383, 303),
    "explosion_3": (422, 198, 524, 298),
    "explosion_4": (580, 178, 705, 301),
    "chest_common": (35, 350, 161, 471),
    "chest_rare": (172, 347, 302, 475),
    "chest_epic": (314, 347, 445, 474),
    "chest_legendary": (456, 347, 589, 475),
    "chest_grail": (598, 344, 731, 475),
}


def key_background(image, tolerance=18, max_channel=42):
    image = image.convert("RGBA").copy()
    pixels = image.load()
    width, height = image.size
    background = pixels[min(2, width - 1), min(2, height - 1)]

    def is_background(color):
        if color[3] == 0:
            return False
        if max(color[0], color[1], color[2]) > max_channel:
            return False
        return max(
            abs(color[0] - background[0]),
            abs(color[1] - background[1]),
            abs(color[2] - background[2]),
        ) <= tolerance

    seen = bytearray(width * height)
    queue = deque()

    def push(x, y):
        if 0 <= x < width and 0 <= y < height and not seen[y * width + x]:
            seen[y * width + x] = 1
            queue.append((x, y))

    for x in range(width):
        push(x, 0)
        push(x, height - 1)
    for y in range(height):
        push(0, y)
        push(width - 1, y)

    while queue:
        x, y = queue.popleft()
        if is_background(pixels[x, y]):
            pixels[x, y] = (0, 0, 0, 0)
            push(x + 1, y)
            push(x - 1, y)
            push(x, y + 1)
            push(x, y - 1)

    return image


def keep_largest(image):
    pixels = image.load()
    width, height = image.size
    seen = bytearray(width * height)
    best = None
    best_area = 0

    for y in range(height):
        for x in range(width):
            index = y * width + x
            if seen[index] or pixels[x, y][3] < 20:
                continue
            queue = deque([(x, y)])
            seen[index] = 1
            area = 0
            minx = maxx = x
            miny = maxy = y
            while queue:
                cx, cy = queue.popleft()
                area += 1
                minx = min(minx, cx)
                maxx = max(maxx, cx)
                miny = min(miny, cy)
                maxy = max(maxy, cy)
                for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    if 0 <= nx < width and 0 <= ny < height:
                        neighbor = ny * width + nx
                        if not seen[neighbor] and pixels[nx, ny][3] >= 20:
                            seen[neighbor] = 1
                            queue.append((nx, ny))
            if area > best_area:
                best_area = area
                best = (minx, miny, maxx + 1, maxy + 1)

    if not best:
        return image
    return image.crop(best)


def trim(image, pad=0):
    box = image.getbbox()
    if not box:
        return image
    x0, y0, x1, y1 = box
    x0 = max(0, x0 - pad)
    y0 = max(0, y0 - pad)
    x1 = min(image.width, x1 + pad)
    y1 = min(image.height, y1 + pad)
    return image.crop((x0, y0, x1, y1))


def half_nearest(image):
    return image.resize((max(1, image.width // 2), max(1, image.height // 2)), Image.NEAREST)


def save(image, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path)
    print(f"wrote {path.relative_to(ROOT)} ({image.width}x{image.height})")


def rebuild():
    hero_sheet = key_background(Image.open(SPRITES / "sheets" / "hero_sheet.png"))
    fx_sheet = key_background(Image.open(SPRITES / "sheets" / "fx_sheet.png"))

    for name, box in HERO_FRAMES:
        frame = half_nearest(trim(hero_sheet.crop(box)))
        save(frame, SPRITES / "hero" / f"{name}.png")
        if name == "down":
            save(frame, SPRITES / "hero" / "default.png")

    for name, box in FX_FRAMES.items():
        frame = trim(fx_sheet.crop(box), pad=1)
        if name != "bullet":
            frame = half_nearest(frame)
        save(frame, SPRITES / "fx" / f"{name}.png")

    for folder, names in (
        ("enemies", ("enemy_melee", "enemy_ranged", "enemy_boss")),
        ("npcs", ("joe", "dealer")),
    ):
        for name in names:
            path = SPRITES / folder / f"{name}.png"
            source = Image.open(path)
            if source.mode != "RGBA" or min(pixel[3] for pixel in source.convert("RGBA").getdata()) > 250:
                keyed = keep_largest(trim(key_background(source, tolerance=14, max_channel=30)))
                keyed = keyed.resize((keyed.width * 2, keyed.height * 2), Image.NEAREST)
                save(keyed, path)
            else:
                print(f"kept {path.relative_to(ROOT)} (already transparent)")


if __name__ == "__main__":
    rebuild()
