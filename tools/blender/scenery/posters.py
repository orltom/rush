"""Finish the title picture and lay out the billboards from portraits and game pictures.

Usage: posters.py title <render.png> <out.jpg>
       posters.py sheet <folder with the motifs> <out.jpg>

All brands are made up."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

FONT = "/usr/share/fonts/truetype/google-fonts/ofl/montserrat/Montserrat-Italic[wght].ttf"
SIZE = (1024, 512)


def font(size, weight="Black Italic"):
    face = ImageFont.truetype(FONT, size)
    face.set_variation_by_name(weight)
    return face


def glow(picture, mask, radius, strength):
    halo = (picture * mask[..., None]).clip(0, 1)
    halo = np.asarray(Image.fromarray((halo * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius)), dtype=float) / 255
    return 1 - (1 - picture) * (1 - (halo * strength).clip(0, 1))


def lamps(picture):
    """Turn the flat faces of the tail lamps into rows of red light with a halo."""
    r, g, b = picture[..., 0], picture[..., 1], picture[..., 2]
    face = (r > 0.93) & (g > 0.30) & (g < 0.62) & (abs(g - b) < 0.10)
    height, width = face.shape
    face[int(height * 0.52):] = False
    x = np.arange(width)[None, :]
    cells = 0.62 + 0.38 * (np.abs((x % 22) - 11) < 8)
    red = np.stack([np.full(face.shape, 1.0), np.full(face.shape, 0.10), np.full(face.shape, 0.05)], -1) * cells[..., None]
    soft = np.asarray(Image.fromarray((face * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(9)), dtype=float) / 255
    core = np.clip((soft - 0.62) / 0.38, 0, 1)[..., None] * face[..., None]
    red = red + core * np.array([0.0, 0.42, 0.30])
    picture = np.where(face[..., None], red.clip(0, 1), picture)
    return glow(glow(picture, face.astype(float), 14, 0.9), face.astype(float), 70, 1.5)


def title(source, target):
    picture = np.asarray(Image.open(source).convert("RGB"), dtype=float) / 255
    picture = lamps(picture)
    bright = np.clip((picture.min(-1) - 0.55) / 0.4, 0, 1)
    orange = picture * np.array([1.0, 0.62, 0.28])
    picture = 1 - (1 - picture) * (1 - np.asarray(Image.fromarray((orange * bright[..., None] * 255).clip(0, 255).astype(np.uint8))
                                                   .filter(ImageFilter.GaussianBlur(9)), dtype=float) / 255 * 1.1)
    # A little film grain keeps the dark sky from showing steps.
    grain = np.random.default_rng(4).normal(0, 0.008, picture.shape[:2])[..., None]
    Image.fromarray(((picture + grain).clip(0, 1) * 255).astype(np.uint8)).save(target, quality=93)


def fit(path, box=None):
    image = Image.open(path).convert("RGB")
    if box:
        image = image.crop(box)
    scale = max(SIZE[0] / image.width, SIZE[1] / image.height)
    image = image.resize((round(image.width * scale), round(image.height * scale)), Image.LANCZOS)
    left, top = (image.width - SIZE[0]) // 2, (image.height - SIZE[1]) // 2
    return image.crop((left, top, left + SIZE[0], top + SIZE[1]))


def shade(image, color, side="left", reach=0.62, strength=0.9):
    ramp = np.linspace(1, 0, int(SIZE[0] * reach)) ** 0.8
    mask = np.zeros(SIZE[0])
    mask[:ramp.size] = ramp
    if side == "right":
        mask = mask[::-1]
    mask = Image.fromarray((np.tile(mask, (SIZE[1], 1)) * 255 * strength).astype(np.uint8))
    return Image.composite(Image.new("RGB", SIZE, color), image, mask)


def words(image, lines):
    draw = ImageDraw.Draw(image)
    for text, place, size, color, weight in lines:
        draw.text(place, text, font=font(size, weight), fill=color)
    return image


def sheet(folder, target):
    B, M = "Black Italic", "SemiBold Italic"
    posters = [
        words(shade(fit(folder / "side.png"), (18, 4, 6), "left", 0.55, 0.92),
              [("RIDGE", (46, 60), 124, "#ffffff", B), ("TYRES", (46, 172), 124, "#ffd23c", B), ("grip is a decision", (52, 330), 40, "#f2d9d2", M)]),
        words(shade(fit(folder / "tail.png"), (3, 26, 44), "left", 0.3, 0.55),
              [("TIDE", (36, 20), 130, "#ffffff", B), ("ENERGY", (420, 66), 72, "#38d0ff", B), ("charge harder", (620, 430), 40, "#cfeefa", M)]),
        words(shade(ImageEnhance.Contrast(fit(folder / "coast.png")).enhance(1.15), (255, 120, 40), "left", 0.7, 0.72),
              [("PACIFIC FM", (44, 52), 100, "#ffffff", B), ("98.5", (44, 160), 190, "#231033", B), ("all night on the coast", (50, 400), 40, "#ffffff", M)]),
        words(shade(ImageEnhance.Color(fit(folder / "alps.png")).enhance(1.2), (12, 34, 58), "right", 0.62, 0.85),
              [("SUMMIT", (470, 70), 118, "#ffffff", B), ("LODGE", (470, 180), 118, "#8fd3ff", B), ("open above the clouds", (478, 330), 38, "#e4f3ff", M)]),
        words(shade(fit(folder / "canyon.png"), (46, 14, 6), "left", 0.66, 0.88),
              [("MESA", (44, 48), 160, "#ffd23c", B), ("DINER", (44, 196), 160, "#ffffff", B), ("last pie before the jump", (52, 400), 40, "#ffe3c4", M)]),
        words(shade(fit(folder / "title.jpg", (36, 180, 1456, 890)), (6, 0, 2), "right", 0.40, 0.35),
              [("NOIR", (36, 330), 130, "#ffffff", B), ("MOTOR OIL", (410, 392), 58, "#ffd23c", B)]),
    ]
    whole = Image.new("RGB", (SIZE[0], SIZE[1] * len(posters)))
    for index, poster in enumerate(posters):
        whole.paste(poster, (0, index * SIZE[1]))
    whole.save(target, quality=91)


if __name__ == "__main__":
    if sys.argv[1] == "title":
        title(sys.argv[2], sys.argv[3])
    else:
        sheet(Path(sys.argv[2]), sys.argv[3])
