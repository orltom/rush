"""Houses that are more than a box: a corner turret, arcades, a bay window, wings around a
yard, a roof terrace and a house on steps. They share the windows and roofs of houses.py."""
import math
import random

from houses import (STONE, balcony, chimney, corner_stones, door, flower_box, gable_roof, gable_wall,
                    shop, tiled_slope, window)
from landmarks import hipped
from solid import (ASHLAR, CLAY, CLOTH, COBBLE, GLASS, KEEP, PLANKS, PLASTER, RUBBLE, STEEL, STUCCO,
                   WALL, WHITE, WOOD, Solid, grey)

GROUND, STOREY = 3.5, 2.95


def body(pen, w, d, floors, rng, ground="mixed", late=True, back=True, blossom=False, skip=()):
    """Four walls with their windows. Returns the height of the eaves."""
    h = GROUND + (floors - 1) * STOREY + 0.3
    columns = max(1, round(w / 2.7))
    pitch = w / columns
    holes, jobs = [], []
    door_at = rng.randrange(columns)
    cloth = rng.choice([(0.62, 0.13, 0.10), (0.10, 0.30, 0.36), (0.66, 0.46, 0.12), (0.16, 0.34, 0.18)])
    for column in range(columns):
        x = pitch * (column + 0.5)
        if ground != "none":
            if column == door_at:
                holes.append((x - 0.62, x + 0.62, 0, 2.75))
                jobs.append(lambda x=x: door(pen, x - 0.62, 1.24, 2.75, rng))
            elif ground == "mixed" and rng.random() < 0.6:
                s = min(2.1, pitch - 0.5)
                holes.append((x - s / 2, x + s / 2, 0, 2.45))
                jobs.append(lambda x=x, s=s: shop(pen, x - s / 2, s, 2.45, rng, cloth))
            else:
                holes.append((x - 0.5, x + 0.5, 1.05, 2.55))
                jobs.append(lambda x=x: window(pen, x - 0.5, 1.05, 1.0, 1.5, rng))
        for floor in range(1, floors):
            if (column, floor) in skip:
                continue
            z = GROUND + (floor - 1) * STOREY + 0.85
            holes.append((x - 0.49, x + 0.49, z, z + 1.5))
            jobs.append(lambda x=x, z=z, f=blossom and floor == 1: window(pen, x - 0.49, z, 0.98, 1.5, rng, True, f))
    pen.wall(0, w, 0, h, holes)
    for job in jobs:
        job()
    if ground != "none":
        x = 0.0
        for a, b in [*sorted((a - 0.2, b + 0.2) for a, b, low, _ in holes if low == 0), (w, w)]:
            if a - x > 0.1:
                pen.box(x, a, -0.07, 0.02, 0, 0.56, RUBBLE, WHITE, skip="bu")
            x = max(x, b)
    pen.box(-0.04, w + 0.04, -0.10, 0.02, GROUND - 0.02, GROUND + 0.13, ASHLAR, STONE, skip="b")
    pen.box(-0.08, w + 0.08, -0.20, 0.02, h - 0.22, h - 0.02, ASHLAR, STONE, skip="b")
    for side in (pen.move(w, 0, 0, math.pi / 2), pen.move(0, d, 0, -math.pi / 2)):
        openings = [(d * s - 0.45, d * s + 0.45, GROUND + (f - 1) * STOREY + 0.85, GROUND + (f - 1) * STOREY + 2.25)
                    for f in range(1, floors) for s in ((0.28, 0.68) if d > 7 else (0.5,))]
        side.wall(0, d, 0, h, openings, step=1.6)
        for a, _, z, _ in openings:
            window(side, a, z, 0.9, 1.4, rng, rng.random() < 0.6)
        side.box(0, d, -0.06, 0.02, 0, 0.56, RUBBLE, WHITE, skip="bu")
    if back:
        pen.move(w, d, 0, math.pi).wall(0, w, 0, h, [], step=3.0)
    return h


def round_wall(pen, r, z0, z1, kind=PLASTER, shade=WHITE, paint=WALL, sides=20, r1=None):
    r1 = r if r1 is None else r1
    for s in range(sides):
        a, b = math.tau * s / sides, math.tau * (s + 1) / sides
        pen.face(((math.cos(a) * r, math.sin(a) * r, z0), (math.cos(b) * r, math.sin(b) * r, z0),
                  (math.cos(b) * r1, math.sin(b) * r1, z1), (math.cos(a) * r1, math.sin(a) * r1, z1)), kind, shade, paint,
                 [(a * r / 2.6, z0 / 2.6), (b * r / 2.6, z0 / 2.6), (b * r / 2.6, z1 / 2.6), (a * r / 2.6, z1 / 2.6)], True)


def corner_turret(seed, floors=3, w=10.0):
    """A house whose corner carries a round turret with a pointed roof."""
    rng = random.Random(seed)
    pen = Solid()
    d = 9.0
    h = body(pen, w, d, floors, rng, blossom=True)
    gable_roof(pen, w, d, h, d * 0.24, CLAY)
    for side in (pen.move(w, 0, 0, math.pi / 2), pen.move(0, d, 0, -math.pi / 2)):
        gable_wall(side, d, h, d * 0.24, PLASTER, WALL)
    turret = pen.move(0.4, 0.4)
    r, foot, top = 1.75, GROUND - 0.5, h + 2.3
    for z0, r0, z1, r1 in ((foot - 1.5, 0.35, foot - 0.6, 1.1), (foot - 0.6, 1.1, foot, r + 0.12)):
        round_wall(turret, r0, z0, z1, ASHLAR, STONE, KEEP, r1=r1)
    round_wall(turret, r, foot, top)
    for z in (foot, h - 0.3, top - 0.25):
        round_wall(turret, r + 0.12, z, z + 0.24, ASHLAR, STONE, KEEP)
        for lid, order in ((z + 0.24, 1), (z, -1)):
            ring = [(math.cos(math.tau * s / 20) * (r + 0.12), math.sin(math.tau * s / 20) * (r + 0.12), lid) for s in range(20)]
            turret.face(ring[::order], ASHLAR, STONE)
    levels = [GROUND + f * STOREY + 0.6 for f in range(floors - 1)] + [h + 0.45]
    for z in levels:
        for turn in (-2.55, -1.75, -0.95):
            spot = turret.move(math.cos(turn) * r, math.sin(turn) * r, 0, turn + math.pi / 2)
            spot.box(-0.44, 0.44, -0.10, 0.02, z - 0.10, z, ASHLAR, STONE)
            spot.box(-0.44, -0.33, -0.09, 0.05, z, z + 1.45, ASHLAR, STONE)
            spot.box(0.33, 0.44, -0.09, 0.05, z, z + 1.45, ASHLAR, STONE)
            spot.box(-0.48, 0.48, -0.11, 0.05, z + 1.45, z + 1.6, ASHLAR, STONE)
            spot.face(((-0.33, -0.045, z), (0.33, -0.045, z), (0.33, -0.045, z + 1.45), (-0.33, -0.045, z + 1.45)), GLASS,
                      WHITE, KEEP, [(0, 0), (0.66, 0), (0.66, 1.45), (0, 1.45)])
            spot.box(-0.02, 0.02, -0.07, -0.04, z, z + 1.45, PLANKS, (0.93, 0.89, 0.8))
            spot.box(-0.33, 0.33, -0.07, -0.04, z + 0.85, z + 0.89, PLANKS, (0.93, 0.89, 0.8))
    rows = 9
    for i in range(rows):
        s, t = 1 - i / rows, 1 - (i + 1) / rows
        flare = lambda k: (r + 0.42) * k ** 0.9
        round_wall(turret, flare(s) + 0.03, top + 4.4 * i / rows, top + 4.4 * (i + 1) / rows, CLAY, WHITE, KEEP, r1=max(0.02, flare(t)))
    turret.tube([(0, 0, top + 4.3), (0, 0, top + 5.4)], 0.04, STEEL, (0.75, 0.58, 0.24), 5)
    chimney(pen, w * 0.7, d * 0.36, h + d * 0.12, 1.6, rng)
    return pen


def arcade(seed, bays=4, floors=3):
    """Arches over the pavement, the house rests on their pillars."""
    rng = random.Random(seed)
    pen = Solid()
    pitch, deep, d = 2.7, 2.6, 9.5
    w = bays * pitch
    inner = pen.move(0, deep)
    body(inner, w, d - deep, 1, rng, back=False)
    top, spring, r = GROUND, 2.05, pitch / 2 - 0.32
    for bay in range(bays):
        middle = pitch * (bay + 0.5)
        steps = 12
        arc = [(middle - r * math.cos(math.pi * i / steps), spring + r * math.sin(math.pi * i / steps)) for i in range(steps + 1)]
        for (ax, az), (bx, bz) in zip(arc, arc[1:]):
            pen.face(((ax, 0, az), (bx, 0, bz), (bx, 0, top), (ax, 0, top)), PLASTER, WHITE, WALL)
            pen.face(((ax, 0, az), (ax, 0.5, az), (bx, 0.5, bz), (bx, 0, bz)), ASHLAR, STONE)
            k = 1.16
            pen.face(((ax, -0.06, az), (bx, -0.06, bz), (middle + (bx - middle) * k, -0.06, spring + (bz - spring) * k),
                      (middle + (ax - middle) * k, -0.06, spring + (az - spring) * k)), ASHLAR, STONE)
    for index in range(bays + 1):
        x = pitch * index
        a, b = max(0.0, x - 0.32), min(w, x + 0.32)
        pen.box(a, b, 0, 0.5, 0, spring, ASHLAR, STONE)
        pen.face(((a, 0, spring), (b, 0, spring), (b, 0, top), (a, 0, top)), PLASTER, WHITE, WALL)
        pen.box(a - 0.06, b + 0.06, -0.08, 0.58, spring - 0.18, spring, ASHLAR, STONE)
        pen.box(a - 0.08, b + 0.08, -0.10, 0.6, 0, 0.35, ASHLAR, grey(0.85))
    pen.face(((0, 0, top), (w, 0, top), (w, deep, top), (0, deep, top))[::-1], PLANKS, grey(0.6))
    pen.face(((0, 0, 0.02), (w, 0, 0.02), (w, deep, 0.02), (0, deep, 0.02)), COBBLE, grey(0.8))
    upper = pen.move(0, 0, GROUND)
    # The floors above start right on the arches.
    h = (floors - 1) * STOREY + 0.3
    columns = bays
    holes, jobs = [], []
    for column in range(columns):
        x = pitch * (column + 0.5)
        for floor in range(floors - 1):
            tall = floor == 0
            z = floor * STOREY + (0.1 if tall else 0.8)
            holes.append((x - 0.52, x + 0.52, z, z + (2.25 if tall else 1.5)))
            jobs.append(lambda x=x, z=z, t=tall: window(upper, x - 0.52, z, 1.04, 2.25 if t else 1.5, rng, True, False))
    upper.wall(0, w, 0, h, holes)
    for job in jobs:
        job()
    for x in range(0, bays, 2):
        balcony(upper, pitch * x + 0.2, pitch * (x + 1) - 0.2, 0.08)
    upper.box(-0.06, w + 0.06, -0.14, 0.02, -0.12, 0.06, ASHLAR, STONE, skip="b")
    upper.box(-0.1, w + 0.1, -0.24, 0.02, h - 0.25, h - 0.02, ASHLAR, STONE, skip="b")
    for side in (pen.move(w, 0, 0, math.pi / 2), pen.move(0, d, 0, -math.pi / 2)):
        side.wall(0, d, GROUND if False else 0, GROUND + h, [], step=1.8)
        gable_wall(side, d, GROUND + h, d * 0.22, PLASTER, WALL)
    pen.move(w, d, 0, math.pi).wall(0, w, 0, GROUND + h, [], step=3.0)
    gable_roof(pen, w, d, GROUND + h, d * 0.22, CLAY)
    chimney(pen, w * 0.3, d * 0.4, GROUND + h + d * 0.11, 1.6, rng)
    return pen


def bay_front(seed, floors=4, w=8.0):
    """A tall narrow house with a two-storey bay window and a hipped roof."""
    rng = random.Random(seed)
    pen = Solid()
    d = 9.0
    columns = max(1, round(w / 2.7))
    middle = columns // 2
    h = body(pen, w, d, floors, rng, skip={(middle, 1), (middle, 2)})
    x = w / columns * (middle + 0.5)
    out, half, low, high = 1.05, 1.35, GROUND + 0.35, GROUND + 2 * STOREY + 0.1
    bay = pen.move(x - half, -out)
    for floor in range(2):
        z = low + 0.55 + floor * STOREY
        bay.wall(0, 2 * half, low + floor * STOREY - (0.0 if floor else 0.0), low + (floor + 1) * STOREY - 0.25,
                 [(0.18, 1.27, z, z + 1.6), (1.43, 2.52, z, z + 1.6)], PLANKS, grey(1.0), WOOD)
        for a in (0.18, 1.43):
            window(bay, a, z, 1.09, 1.6, rng, False, False, None)
        for side in (bay.move(2 * half, 0, 0, math.pi / 2), bay.move(0, out, 0, -math.pi / 2)):
            side.wall(0, out, low + floor * STOREY, low + (floor + 1) * STOREY - 0.25, [(0.2, out - 0.2, z, z + 1.6)], PLANKS,
                      grey(1.0), WOOD)
            window(side, 0.2, z, out - 0.4, 1.6, rng, False, False, None)
    bay.box(-0.08, 2 * half + 0.08, -0.08, out, low - 0.2, low, ASHLAR, STONE)
    for corbel in (0.25, 1.35, 2.45):
        for k in range(3):
            bay.box(corbel - 0.1, corbel + 0.1, 0.15 + 0.28 * k, out, low - 0.45 - 0.25 * k, low - 0.2 - 0.25 * k, ASHLAR, grey(0.85))
    hipped(bay, 0, 2 * half, 0, out + 0.6, low + 2 * STOREY - 0.25, 0.9, 0.15)
    hipped(pen, 0, w, 0, d, h, 2.5, 0.6)
    chimney(pen, w * 0.78, d * 0.55, h + 0.7, 1.9, rng)
    corner_stones(pen, 0.0, h - 0.3, 1)
    corner_stones(pen, w, h - 0.3, -1)
    return pen


def yard(seed):
    """Two wings around a paved yard with a stair, a pergola and vines."""
    rng = random.Random(seed)
    pen = Solid()
    left, gap, deep, d = 6.4, 5.2, 4.6, 10.0
    h = body(pen, left, d, 3, rng, blossom=True)
    roof = pen.move(left, 0, 0, math.pi / 2)
    gable_roof(roof, d, left, h, left * 0.26, CLAY)
    gable_wall(pen, left, h, left * 0.26, PLASTER, WALL)
    gable_wall(pen.move(left, d, 0, math.pi), left, h, left * 0.26, PLASTER, WALL)
    wing = pen.move(left, deep)
    low = body(wing, gap, d - deep, 2, rng, ground="plain")
    slope = 1.5
    tiled_slope(wing, 0.0, gap + 0.35, (-0.5, low - 0.14), (d - deep + 0.3, low + slope), CLAY)
    pen.face(((left, 0, 0.03), (left + gap, 0, 0.03), (left + gap, deep, 0.03), (left, deep, 0.03)), COBBLE)
    # The pergola: posts, beams and a roof of leaves.
    for x in (left + 0.4, left + gap - 0.3):
        for y in (0.4, deep - 0.5):
            pen.box(x - 0.09, x + 0.09, y - 0.09, y + 0.09, 0, 2.5, PLANKS, grey(0.85))
    for y in (0.4, deep - 0.5):
        pen.box(left + 0.1, left + gap, y - 0.07, y + 0.07, 2.5, 2.68, PLANKS, grey(0.8))
    for i in range(9):
        x = left + 0.3 + i * (gap - 0.5) / 8
        pen.box(x - 0.05, x + 0.05, 0.0, deep - 0.1, 2.68, 2.78, PLANKS, grey(0.75))
    from solid import LEAVES
    for _ in range(120 if not Solid.coarse else 30):
        x, y = left + rng.uniform(0.1, gap - 0.1), rng.uniform(0.0, deep - 0.2)
        s, t = rng.uniform(0.2, 0.42) * (1 if not Solid.coarse else 2), rng.uniform(0, math.pi)
        dx, dy, z = math.cos(t) * s, math.sin(t) * s, 2.8 + rng.uniform(-0.25, 0.25)
        shade = (0.52, 0.12, 0.34) if rng.random() < 0.3 else (0.16, 0.28, 0.09)
        pen.face(((x - dx, y - dy, z - s * 0.4), (x + dx, y + dy, z - s * 0.4), (x + dx, y + dy + s * 0.6, z + s * 0.6),
                  (x - dx, y - dy + s * 0.6, z + s * 0.6)), LEAVES, shade, KEEP, [(0, 0), (1, 0), (1, 1), (0, 1)])
    return pen


def terrace(seed, w=10.5):
    """A flat-roofed palazzo with a balustrade, a loggia on top and plants on the terrace."""
    rng = random.Random(seed)
    pen = Solid()
    d = 9.5
    h = body(pen, w, d, 3, rng, blossom=True)
    pen.face(((0, 0, h), (w, 0, h), (w, d, h), (0, d, h)), COBBLE, grey(0.9))
    pen.box(-0.2, w + 0.2, -0.32, 0.25, h, h + 0.16, ASHLAR, STONE)
    count = 7 if Solid.coarse else round(w / 0.32)
    for i in range(count):
        x = 0.2 + (w - 0.4) * i / (count - 1)
        if i % max(1, count // 4) == 0:
            pen.box(x - 0.16, x + 0.16, -0.16, 0.16, h + 0.16, h + 1.0, ASHLAR, STONE)
        else:
            pen.tube([(x, 0, h + 0.16), (x, 0, h + 0.38), (x, 0, h + 0.86)], 0.07, ASHLAR, STONE, 6)
    pen.box(-0.1, w + 0.1, -0.2, 0.2, h + 0.96, h + 1.1, ASHLAR, STONE)
    for side in (pen.move(w, 0, 0, math.pi / 2), pen.move(0, d, 0, -math.pi / 2)):
        side.box(0, d, 0, 0.22, h, h + 1.05, PLASTER, WHITE, WALL)
    loggia = pen.move(w * 0.42, 2.6, h)
    lw, ld = w * 0.58, d - 2.8
    for x in (0.12, lw / 2, lw - 0.12):
        loggia.tube([(x, 0.15, 0), (x, 0.15, 2.5)], 0.13, ASHLAR, STONE, 9)
    loggia.box(0, lw, 0, 0.3, 2.5, 2.8, ASHLAR, STONE)
    room = loggia.move(0, 1.8)
    room.wall(0, lw, 0, 2.8, [(0.6, 1.7, 0.05, 2.2), (lw - 1.8, lw - 0.7, 0.8, 2.2)])
    window(room, 0.6, 0.05, 1.1, 2.15, rng, False, False)
    window(room, lw - 1.8, 0.8, 1.1, 1.4, rng)
    for side in (room.move(lw, 0, 0, math.pi / 2), room.move(0, ld - 1.8, 0, -math.pi / 2)):
        side.wall(0, ld - 1.8, 0, 2.8, [], step=2.0)
    tiled_slope(loggia, -0.3, lw + 0.3, (-0.4, 2.75), (ld / 2, 3.9), CLAY)
    tiled_slope(loggia, -0.3, lw + 0.3, (ld + 0.2, 2.75), (ld / 2, 3.9), CLAY)
    from harbour import shrub
    for x in (0.7, 1.9, 3.1):
        pot = pen.move(x, 0.9, h)
        pot.tube([(0, 0, 0), (0, 0, 0.5)], 0.28, CLAY, grey(0.8), 9)
        if not Solid.coarse:
            shrub(pot, rng, 0.45, 34, 0.4, [(0.12, 0.24, 0.07), (0.16, 0.3, 0.09)])
    return pen


def mast():
    """A slim harbour light: a tapered steel pole with two flat lamps on curved arms."""
    pen = Solid()
    pen.tube([(0, 0, 0), (0, 0, 0.12)], 0.26, STEEL, grey(0.45), 12)
    heights = [0.1, 3.0, 6.0, 9.2]
    for a, b in zip(heights, heights[1:]):
        r0, r1 = (0.105 - 0.005 * a, 0.105 - 0.005 * b)
        round_wall(pen, r0, a, b, STEEL, grey(0.62), KEEP, 12, r1)
    pen.box(-0.09, 0.09, -0.115, -0.06, 0.7, 1.25, STEEL, grey(0.5))
    for side in (-1, 1):
        arm = [(0, 0, 9.0), (side * 0.25, 0, 9.42), (side * 0.75, 0, 9.66), (side * 1.45, 0, 9.74)]
        pen.tube(arm, 0.04, STEEL, grey(0.62), 8)
        x0, x1 = sorted((side * 1.35, side * 2.15))
        pen.box(x0, x1, -0.15, 0.15, 9.70, 9.78, STEEL, grey(0.35))
        pen.box(x0 + 0.06, x1 - 0.06, -0.11, 0.11, 9.675, 9.70, STEEL, grey(0.9))
        from solid import LAMP
        pen.face(((x0 + 0.08, -0.09, 9.672), (x0 + 0.08, 0.09, 9.672), (x1 - 0.08, 0.09, 9.672), (x1 - 0.08, -0.09, 9.672)), LAMP,
                 (1.0, 0.86, 0.66))
        for i in range(5):
            x = x0 + 0.12 + i * (x1 - x0 - 0.24) / 4
            pen.box(x - 0.012, x + 0.012, -0.13, 0.13, 9.78, 9.83, STEEL, grey(0.3))
    return pen


def curled_lamp():
    """A street lamp of the old town: a fluted pole, a curled iron arm and a hanging bell."""
    pen = Solid()
    from solid import LAMP
    dark = (0.09, 0.10, 0.10)
    rows = [(0.0, 0.17), (0.10, 0.17), (0.16, 0.11), (0.75, 0.085), (0.82, 0.11), (0.90, 0.055), (3.5, 0.036), (3.56, 0.06),
            (3.62, 0.036), (4.15, 0.026)]
    for (z0, r0), (z1, r1) in zip(rows, rows[1:]):
        round_wall(pen, r0, z0, z1, STEEL, dark, KEEP, 12, r1)
    # The arm reaches over the pavement and ends in a curl.
    arm = [(0, 0.0, 3.6), (0, -0.18, 3.95), (0, -0.48, 4.17), (0, -0.80, 4.17), (0, -0.98, 4.02)]
    pen.tube(arm, 0.02, STEEL, dark, 7)
    curl = [(0, -0.30 + math.cos(t) * 0.02 * t, 3.86 + math.sin(t) * 0.02 * t) for t in [i * 0.55 for i in range(14)]]
    pen.tube(curl, 0.011, STEEL, dark, 5)
    bell = pen.move(0, -0.98)
    for (z0, r0), (z1, r1) in zip([(4.02, 0.02), (3.96, 0.05), (3.88, 0.10), (3.78, 0.19), (3.70, 0.235)],
                                  [(3.96, 0.05), (3.88, 0.10), (3.78, 0.19), (3.70, 0.235), (3.67, 0.24)]):
        round_wall(bell, r1, z1, z0, STEEL, dark, KEEP, 14, r0)
    for (z0, r0), (z1, r1) in zip([(3.52, 0.02), (3.55, 0.08), (3.62, 0.12)], [(3.55, 0.08), (3.62, 0.12), (3.72, 0.12)]):
        round_wall(bell, r0, z0, z1, LAMP, (1.0, 0.76, 0.46), KEEP, 12, r1)
    return pen


def billboard():
    """A board on two lattice posts. Its face shows a picture of the poster sheet."""
    pen = Solid()
    from solid import LAMP, POSTER
    w, z0, z1 = 8.0, 3.6, 7.6
    for x in (-2.6, 2.6):
        for y in (0.0, 0.5):
            pen.box(x - 0.07, x + 0.07, y - 0.05, y + 0.05, -16.0, z1 - 0.3, STEEL, grey(0.42))
        for i in range(-13, 6):
            z = i * 1.15 + 0.2
            for a, b in ((0.0, 0.5), (0.5, 0.0)):
                pen.tube([(x, a, z), (x, b, z + 1.1)], 0.03, STEEL, grey(0.4), 4)
    pen.box(-w / 2, w / 2, -0.10, 0.05, z0, z1, PLANKS, grey(0.5), skip="f")
    pen.face(((-w / 2, -0.11, z0), (w / 2, -0.11, z0), (w / 2, -0.11, z1), (-w / 2, -0.11, z1)), POSTER, WHITE, KEEP,
             [(0, 0), (1, 0), (1, 1), (0, 1)])
    for a, b, c, e in ((-w / 2 - 0.12, w / 2 + 0.12, z0 - 0.12, z0), (-w / 2 - 0.12, w / 2 + 0.12, z1, z1 + 0.12),
                       (-w / 2 - 0.12, -w / 2, z0, z1), (w / 2, w / 2 + 0.12, z0, z1)):
        pen.box(a, b, -0.18, 0.08, c, e, STEEL, grey(0.30))
    pen.box(-w / 2, w / 2, -0.95, -0.15, z0 - 0.28, z0 - 0.22, STEEL, grey(0.35))
    for x in (-3.0, -1.0, 1.0, 3.0):
        pen.tube([(x, -0.2, z0 - 0.25), (x, -0.9, z0 - 0.15), (x, -1.0, z0 + 0.05)], 0.025, STEEL, grey(0.35), 5)
        pen.box(x - 0.22, x + 0.22, -1.1, -0.92, z0 + 0.02, z0 + 0.14, STEEL, grey(0.25))
        pen.face(((x - 0.18, -0.915, z0 + 0.05), (x + 0.18, -0.915, z0 + 0.05), (x + 0.18, -0.96, z0 + 0.145),
                  (x - 0.18, -0.96, z0 + 0.145)), LAMP, (1.0, 0.9, 0.74))
    return pen
