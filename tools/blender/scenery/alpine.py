"""Chalets: a plastered ground floor, dark timber above, wide eaves and long balconies."""
import math
import random

from houses import (STONE, balcony, chimney, door, gable_roof, window)
from solid import (ASHLAR, KEEP, PAINTWOOD, PLANKS, PLASTER, RUBBLE, SLATE, WALL, WHITE, Solid, grey)

TIMBER = (0.86, 0.74, 0.62)


def chalet(seed, floors, w, stone=False):
    rng = random.Random(seed)
    pen = Solid()
    d, ground, storey = rng.uniform(9.5, 11.5), 3.0, 2.75
    h = ground + (floors - 1) * storey
    rise = w * 0.23
    columns = max(2, round(w / 3.0))
    pitch = w / columns
    door_at = rng.randrange(columns)
    holes, upper, late = [], [], []
    for column in range(columns):
        middle = pitch * (column + 0.5)
        if column == door_at:
            holes.append((middle - 0.6, middle + 0.6, 0, 2.5))
            late.append(lambda x=middle - 0.6: door(pen, x, 1.2, 2.5, rng))
        else:
            holes.append((middle - 0.55, middle + 0.55, 0.95, 2.2))
            late.append(lambda x=middle - 0.55: window(pen, x, 0.95, 1.1, 1.25, rng, True, True))
        for floor in range(1, floors):
            base = ground + (floor - 1) * storey + 0.75
            upper.append((middle - 0.55, middle + 0.55, base, base + 1.3))
            late.append(lambda x=middle - 0.55, z=base: window(pen, x, z, 1.1, 1.3, rng, True, True,
                                                              PLANKS))
    pen.wall(0, w, 0, ground, holes, RUBBLE if stone else PLASTER, WHITE, KEEP if stone else WALL)
    pen.wall(0, w, ground, h, upper, PLANKS, TIMBER, KEEP)
    for detail in late:
        detail()
    for floor in range(1, floors):
        z = ground + (floor - 1) * storey
        balcony(pen, 0.15, w - 0.15, z + 0.05, wood=True)
        pen.box(-0.12, w + 0.12, -0.10, 0.02, z - 0.16, z + 0.05, PLANKS, grey(0.65), skip="b")
    # Beam ends show at the corners, as in a log house.
    for x in (0.0, w):
        z = ground + 0.2
        while z < h - 0.2:
            pen.box(x - 0.11, x + 0.11, -0.22, 0.02, z, z + 0.2, PLANKS, grey(0.8), skip="b")
            z += 0.42
    pen.box(0, w, -0.08, 0.02, 0, 0.45, RUBBLE, WHITE, skip="bu")
    for side in (pen.move(w, 0, 0, math.pi / 2), pen.move(0, d, 0, -math.pi / 2)):
        spots = [(d * s - 0.5, d * s + 0.5, 1.0 + (f > 0) * (ground + (f - 1) * storey - 0.25),
                  2.2 + (f > 0) * (ground + (f - 1) * storey - 0.25)) for f in range(floors)
                 for s in (0.3, 0.68)]
        side.wall(0, d, 0, ground, [s for s in spots if s[2] < ground],
                  RUBBLE if stone else PLASTER, WHITE, KEEP if stone else WALL, 1.6)
        side.wall(0, d, ground, h, [s for s in spots if s[2] > ground], PLANKS, TIMBER, KEEP, 1.6)
        for a, _, base, top in spots:
            window(side, a, base, 1.0, top - base, rng, True)
    back = pen.move(w, d, 0, math.pi)
    back.wall(0, w, 0, h, [], PLANKS, TIMBER, KEEP, 3.0)
    # The gable looks at the road, with its own planks and a window under the ridge.
    for front in (pen, back):
        strips = 12
        for index in range(strips):
            a, b = w * index / strips, w * (index + 1) / strips
            za = h + rise * (1 - abs(2 * a / w - 1))
            zb = h + rise * (1 - abs(2 * b / w - 1))
            front.face(((a, 0, h), (b, 0, h), (b, 0, zb), (a, 0, za)), PLANKS, TIMBER, KEEP,
                       [(h / 2, a / 2), (h / 2, b / 2), (zb / 2, b / 2), (za / 2, a / 2)])
    pen.box(w / 2 - 0.5, w / 2 + 0.5, -0.06, 0.0, h + 0.15, h + 1.15, PAINTWOOD, grey(0.8), skip="b")
    roof = pen.move(w, 0, 0, math.pi / 2)
    gable_roof(roof, d, w, h, rise, SLATE, over=1.1, side=1.35)
    for y in (0.4, d - 0.4):
        for share in (0.0, 0.5, 1.0):
            x = w * share
            z = h + rise * (1 - abs(2 * share - 1)) - 0.34
            pen.box(x - 0.11, x + 0.11, -1.2 if y < 1 else d, 0.0 if y < 1 else d + 1.2, z, z + 0.24,
                    PLANKS, grey(0.7))
    chimney(pen, w * 0.3, d * 0.55, h + rise * 0.45, 1.7, rng)
    return pen
