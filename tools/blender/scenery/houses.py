"""Houses with real depth: recessed windows, shutters, cornices, balconies and tiled roofs."""
import math
import random

from solid import (ASHLAR, CLAY, CLOTH, GLASS, KEEP, LAMP, LEAVES, PAINTWOOD, PLANKS, PLASTER,
                   RUBBLE, SLATE, STEEL, TILE, WALL, WHITE, WOOD, Solid, grey)

DEPTH = 0.24
STONE = (0.96, 0.92, 0.84)
CREAM = (0.93, 0.89, 0.80)
DARK = (0.16, 0.15, 0.15)


def window(pen, x, z, w, h, rng, shutters=True, flowers=False, trim=ASHLAR):
    """Everything around and inside one opening. x and z are its lower left corner."""
    flowers = flowers and not Solid.coarse
    x1, z1 = x + w, z + h
    for a, b, c, d in (((x, 0, z), (x, DEPTH, z), (x, DEPTH, z1), (x, 0, z1)),
                       ((x1, DEPTH, z), (x1, 0, z), (x1, 0, z1), (x1, DEPTH, z1)),
                       ((x, 0, z), (x1, 0, z), (x1, DEPTH, z), (x, DEPTH, z)),
                       ((x, DEPTH, z1), (x1, DEPTH, z1), (x1, 0, z1), (x, 0, z1))):
        pen.face((a, b, c, d), PLASTER, grey(0.86), WALL)
    t = 0.13
    if trim is not None:
        pen.box(x - t, x, -0.05, 0.02, z, z1, trim, STONE, skip="b")
        pen.box(x1, x1 + t, -0.05, 0.02, z, z1, trim, STONE, skip="b")
        pen.box(x - t - 0.03, x1 + t + 0.03, -0.075, 0.02, z1, z1 + 0.17, trim, STONE, skip="b")
    pen.box(x - t - 0.05, x1 + t + 0.05, -0.15, 0.06, z - 0.09, z, ASHLAR, STONE, skip="b")
    glazing(pen, x, x1, z, z1)
    if shutters:
        leaf = w / 2 + 0.02
        if rng.random() < 0.14:
            shutter(pen, x, z, leaf - 0.02, h, 0.03)
            shutter(pen, x + leaf - 0.02, z, leaf - 0.02, h, 0.03)
        else:
            shutter(pen, x - leaf - 0.05, z, leaf, h, -0.115)
            shutter(pen, x1 + 0.05, z, leaf, h, -0.115)
    if flowers:
        flower_box(pen, x + 0.02, x1 - 0.02, z, rng)


def glazing(pen, x, x1, z, z1, bars=True):
    bars = bars and not Solid.coarse
    y0, y1, f = DEPTH - 0.10, DEPTH - 0.03, 0.065
    pen.box(x, x + f, y0, y1, z, z1, PAINTWOOD, CREAM, skip="bl")
    pen.box(x1 - f, x1, y0, y1, z, z1, PAINTWOOD, CREAM, skip="br")
    pen.box(x + f, x1 - f, y0, y1, z, z + f, PAINTWOOD, CREAM, skip="blru")
    pen.box(x + f, x1 - f, y0, y1, z1 - f, z1, PAINTWOOD, CREAM, skip="blrt")
    if bars:
        middle = (x + x1) / 2
        pen.box(middle - 0.04, middle + 0.04, y0 - 0.01, y1, z + f, z1 - f, PAINTWOOD, CREAM,
                skip="btu")
        for share in ((0.36, 0.68) if z1 - z > 1.3 else (0.5,)):
            height = z + (z1 - z) * share
            pen.box(x + f, x1 - f, y0 + 0.02, y1, height - 0.017, height + 0.017, PAINTWOOD,
                    CREAM, skip="blr")
    w, h = x1 - x, z1 - z
    pen.face(((x, DEPTH - 0.04, z), (x1, DEPTH - 0.04, z), (x1, DEPTH - 0.04, z1),
              (x, DEPTH - 0.04, z1)), GLASS, WHITE, KEEP, [(0, 0), (w, 0), (w, h), (0, h)])


def shutter(pen, x, z, w, h, y):
    """A leaf with a frame and tilted slats."""
    if Solid.coarse:
        pen.box(x, x + w, y, y + 0.045, z, z + h, PAINTWOOD, grey(0.75), WOOD, skip="btu")
        return
    f, d = 0.07, 0.045
    pen.box(x, x + f, y, y + d, z, z + h, PAINTWOOD, WHITE, WOOD, skip="b")
    pen.box(x + w - f, x + w, y, y + d, z, z + h, PAINTWOOD, WHITE, WOOD, skip="b")
    for low in (z, z + h * 0.48, z + h - f):
        pen.box(x + f, x + w - f, y, y + d, low, low + f, PAINTWOOD, WHITE, WOOD, skip="blr")
    count = max(6, int(h / 0.115))
    for index in range(count):
        low = z + f + (h - 2 * f) * index / count
        high = low + (h - 2 * f) / count
        pen.face(((x + f, y + 0.008, low), (x + w - f, y + 0.008, low),
                  (x + w - f, y + 0.040, high), (x + f, y + 0.040, high)), PAINTWOOD,
                 grey(0.92), WOOD)


def flower_box(pen, x0, x1, z, rng):
    rng = random.Random(int((x0 + z) * 1000))
    pen.box(x0, x1, -0.36, -0.13, z - 0.02, z + 0.17, PLANKS, grey(0.9), skip="b")
    for index in range(int((x1 - x0) / 0.055)):
        x = rng.uniform(x0, x1)
        y = rng.uniform(-0.40, -0.12)
        size, turn = rng.uniform(0.10, 0.19), rng.uniform(0, math.pi)
        dx, dy = math.cos(turn) * size, math.sin(turn) * size
        low = z + 0.13 + rng.uniform(-0.12, 0.05)
        lean = rng.uniform(-0.10, 0.03)
        shade = (0.75, 0.10, 0.13) if rng.random() < 0.4 else (0.20, 0.34, 0.12)
        pen.face(((x - dx, y - dy, low), (x + dx, y + dy, low),
                  (x + dx, y + dy + lean, low + size * 1.7), (x - dx, y - dy + lean, low + size * 1.7)),
                 LEAVES, shade, KEEP, [(0, 0), (1, 0), (1, 1), (0, 1)])


def door(pen, x, w, h, rng):
    """An arched doorway with a panelled door, a fanlight and a stone frame."""
    middle, rise, steps = x + w / 2, w * 0.36, 10
    spring = h - rise
    arc = [(middle - w / 2 * math.cos(math.pi * i / steps),
            spring + rise * math.sin(math.pi * i / steps)) for i in range(steps + 1)]
    for (ax, az), (bx, bz) in zip(arc, arc[1:]):
        pen.face(((ax, 0, az), (bx, 0, bz), (bx, 0, h), (ax, 0, h)), PLASTER, WHITE, WALL)
        pen.face(((ax, 0, az), (ax, DEPTH + 0.1, az), (bx, DEPTH + 0.1, bz), (bx, 0, bz)), ASHLAR,
                 STONE)
        outer = [((px - middle) * 1.24 + middle, (pz - spring) * 1.34 + spring)
                 for px, pz in ((ax, az), (bx, bz))]
        pen.face(((ax, -0.06, az), (bx, -0.06, bz), (outer[1][0], -0.06, outer[1][1]),
                  (outer[0][0], -0.06, outer[0][1])), ASHLAR, STONE)
        pen.face(((outer[0][0], -0.06, outer[0][1]), (outer[1][0], -0.06, outer[1][1]),
                  (outer[1][0], 0, outer[1][1]), (outer[0][0], 0, outer[0][1])), ASHLAR, STONE)
    t = w * 0.12
    pen.box(x - t, x, -0.06, DEPTH + 0.1, 0, spring, ASHLAR, STONE, skip="b")
    pen.box(x + w, x + w + t, -0.06, DEPTH + 0.1, 0, spring, ASHLAR, STONE, skip="b")
    back = DEPTH + 0.06
    pen.box(x, x + w, back - 0.05, back, spring - 0.05, spring + 0.05, PAINTWOOD, WHITE, WOOD, skip="blr")
    for (ax, az), (bx, bz) in zip(arc, arc[1:]):
        pen.face(((ax, back, spring), (bx, back, spring), (bx, back, bz), (ax, back, az)), GLASS,
                 WHITE, KEEP, [(ax - x, 0), (bx - x, 0), (bx - x, bz - spring), (ax - x, az - spring)])
    pen.box(x, x + w, back, back + 0.05, 0.10, spring - 0.05, PAINTWOOD, WHITE, WOOD, skip="blr")
    leaves = 2 if w > 1.15 else 1
    for leaf in range(leaves):
        lw = w / leaves
        lx = x + leaf * lw
        for low, high in ((0.24, 0.86), (0.98, spring - 0.2)):
            a, b = lx + 0.12, lx + lw - 0.12
            pen.box(a, b, back - 0.045, back, low, high, PAINTWOOD, grey(0.85), WOOD, skip="b")
            pen.box(a + 0.07, b - 0.07, back - 0.07, back - 0.045, low + 0.07, high - 0.07,
                    PAINTWOOD, grey(1.05), WOOD, skip="b")
        pen.tube([(lx + lw - 0.09, back - 0.08, 0.92), (lx + lw - 0.09, back - 0.08, 1.12)], 0.016,
                 STEEL, (0.7, 0.55, 0.25), 5)
    pen.box(x - 0.25, x + w + 0.25, -0.42, back, 0.0, 0.10, ASHLAR, grey(0.8), skip="bu")
    if rng.random() < 0.7:
        lx = x + w + t + 0.28
        pen.tube([(lx, 0.0, 2.25), (lx, -0.22, 2.32), (lx, -0.24, 2.22)], 0.014, STEEL, DARK, 4)
        pen.box(lx - 0.07, lx + 0.07, -0.31, -0.17, 1.98, 2.20, LAMP, (1.0, 0.74, 0.42))
        pen.box(lx - 0.09, lx + 0.09, -0.33, -0.15, 2.20, 2.23, STEEL, DARK)


def shop(pen, x, w, h, rng, cloth):
    """A shop window with a panelled base, a name board and a striped awning."""
    glazing(pen, x, x + w, 0.62, h, bars=False)
    for index in range(1, int(w / 0.8) + 1):
        post = x + w * index / (int(w / 0.8) + 1)
        pen.box(post - 0.025, post + 0.025, DEPTH - 0.1, DEPTH - 0.03, 0.62, h, PAINTWOOD, WHITE,
                WOOD, skip="btu")
    pen.box(x, x + w, 0.03, DEPTH, 0, 0.62, PAINTWOOD, WHITE, WOOD, skip="blru")
    count = max(2, int(w / 0.7))
    for index in range(count):
        a, b = x + w * index / count + 0.08, x + w * (index + 1) / count - 0.08
        pen.box(a, b, 0.0, 0.03, 0.12, 0.52, PAINTWOOD, grey(0.88), WOOD, skip="b")
    for side in (x - 0.14, x + w):
        pen.box(side, side + 0.14, -0.06, 0.05, 0, h + 0.05, PAINTWOOD, WHITE, WOOD, skip="b")
    pen.box(x - 0.18, x + w + 0.18, -0.10, 0.02, h + 0.02, h + 0.46, PAINTWOOD, grey(0.9), WOOD, skip="b")
    pen.box(x - 0.24, x + w + 0.24, -0.16, 0.02, h + 0.46, h + 0.53, PAINTWOOD, WHITE, WOOD, skip="b")
    top, reach, stripes = h + 0.52, 1.35, max(5, round((w + 0.5) / 0.34))
    curve = [(-0.04 - reach * math.sin(math.pi / 2 * i / 5),
              top - 0.72 * (1 - math.cos(math.pi / 2 * i / 5))) for i in range(6)]
    for index in range(stripes):
        a = x - 0.25 + (w + 0.5) * index / stripes
        b = x - 0.25 + (w + 0.5) * (index + 1) / stripes
        shade = cloth if index % 2 else (0.90, 0.87, 0.80)
        for (y0, z0), (y1, z1) in zip(curve, curve[1:]):
            pen.face(((a, y1, z1), (b, y1, z1), (b, y0, z0), (a, y0, z0)), CLOTH, shade, smooth=True)
        y, z = curve[-1]
        for step in range(3):
            p, q = a + (b - a) * step / 3, a + (b - a) * (step + 1) / 3
            drop = [0.22 + 0.07 * math.sin(math.pi * s / 3) for s in (step, step + 1)]
            pen.face(((p, y, z - drop[0]), (q, y, z - drop[1]), (q, y, z), (p, y, z)), CLOTH, shade)
    for side in (x - 0.24, x + w + 0.24):
        pen.tube([(side, 0, h - 0.3), (side, curve[-1][0], curve[-1][1])], 0.014, STEEL, DARK, 4)


def balcony(pen, x0, x1, z, wood=False):
    reach = 0.95
    pen.box(x0, x1, -reach, 0, z - 0.16, z, PLANKS if wood else ASHLAR, STONE, skip="b")
    if not wood:
        pen.box(x0 + 0.05, x1 - 0.05, -reach + 0.06, 0, z - 0.24, z - 0.16, ASHLAR, grey(0.85), skip="bt")
    for x in (x0 + 0.25, x1 - 0.42):
        for low, out in ((0.24, reach * 0.8), (0.38, reach * 0.52), (0.52, reach * 0.28)):
            pen.box(x, x + 0.17, -out, 0, z - low - 0.14, z - low, PLANKS if wood else ASHLAR,
                    grey(0.85), skip="bt")
    y, top = -reach + 0.06, z + 0.98
    rail = PLANKS if wood else STEEL
    shade = grey(0.8) if wood else DARK
    ends = [(x0 + 0.05, 0.0), (x0 + 0.05, y), (x1 - 0.05, y), (x1 - 0.05, 0.0)]
    for (ax, ay), (bx, by) in zip(ends, ends[1:]):
        a, b = min(ax, bx), max(ax, bx)
        c, d = min(ay, by), max(ay, by)
        s = 0.045 if wood else 0.022
        pen.box(a - s, b + s, c - s, d + s, top - 0.03, top + 0.03, rail, shade)
        pen.box(a - s * 0.6, b + s * 0.6, c - s * 0.6, d + s * 0.6, z + 0.09, z + 0.12, rail, shade)
        length = max(b - a, d - c)
        count = max(2, round(length / (0.15 if wood else 0.115))) if not Solid.coarse else 1
        for index in range(count + 1):
            px, py = ax + (bx - ax) * index / count, ay + (by - ay) * index / count
            r = 0.05 if wood else 0.0085
            across = a < b
            pen.box(px - (r if across else 0.012), px + (r if across else 0.012),
                    py - (0.012 if across else r), py + (0.012 if across else r),
                    z + 0.1, top, rail, shade, skip="tu")


def tiled_slope(pen, x0, x1, low, high, kind, thick=0.10):
    """A roof slope between two (y, z) edges, with the waves or steps of real tiles."""
    length = math.dist(low, high)
    along = ((high[0] - low[0]) / length, (high[1] - low[1]) / length)
    normal = (along[1], along[0]) if low[0] > high[0] else (-along[1], along[0])
    if normal[1] < 0:
        normal = (-normal[0], -normal[1])

    def spot(x, v, lift):
        return (x, low[0] + along[0] * v + normal[0] * lift, low[1] + along[1] * v + normal[1] * lift)

    if Solid.coarse:
        points = [spot(x0, 0, 0.03), spot(x1, 0, 0.03), spot(x1, length, 0.03), spot(x0, length, 0.03)]
        tile = TILE[kind]
        uvs = [(x0 / tile, 0), (x1 / tile, 0), (x1 / tile, length / tile), (x0 / tile, length / tile)]
        if low[0] > high[0]:
            points, uvs = points[::-1], uvs[::-1]
        pen.face(points, kind, WHITE, KEEP, uvs)
    elif kind == CLAY:
        pitch = 2.6 / 12
        columns = max(1, round((x1 - x0) / pitch)) * 4
        rows = max(3, round(length / 0.8))
        for c in range(columns):
            xs = [x0 + (x1 - x0) * i / columns for i in (c, c + 1)]
            lifts = [0.034 * math.cos(math.tau * i / 4) for i in (c, c + 1)]
            for r in range(rows):
                vs = [length * i / rows for i in (r, r + 1)]
                points = [spot(xs[0], vs[0], lifts[0] + 0.02), spot(xs[1], vs[0], lifts[1] + 0.02),
                          spot(xs[1], vs[1], lifts[1]), spot(xs[0], vs[1], lifts[0])]
                uvs = [(xs[0] / 2.6, vs[0] / 2.6), (xs[1] / 2.6, vs[0] / 2.6),
                       (xs[1] / 2.6, vs[1] / 2.6), (xs[0] / 2.6, vs[1] / 2.6)]
                if low[0] > high[0]:
                    points, uvs = points[::-1], uvs[::-1]
                pen.face(points, CLAY, WHITE, KEEP, uvs, True)
            # The dark mouth of each tile at the eave.
            points = [spot(xs[0], 0, -thick), spot(xs[1], 0, -thick), spot(xs[1], 0, lifts[1] + 0.02),
                      spot(xs[0], 0, lifts[0] + 0.02)]
            pen.face(points if low[0] < high[0] else points[::-1], CLAY, grey(0.55))
    else:
        rows = max(4, round(length / 0.38))
        columns = max(1, round((x1 - x0) / 1.4))
        for r in range(rows):
            vs = [length * i / rows for i in (r, r + 1)]
            for c in range(columns):
                xs = [x0 + (x1 - x0) * i / columns for i in (c, c + 1)]
                for points, uvs in (
                    ([spot(xs[0], vs[0], 0.035), spot(xs[1], vs[0], 0.035), spot(xs[1], vs[1], 0.004),
                      spot(xs[0], vs[1], 0.004)],
                     [(xs[0] / 3, vs[0] / 3), (xs[1] / 3, vs[0] / 3), (xs[1] / 3, vs[1] / 3),
                      (xs[0] / 3, vs[1] / 3)]),
                    ([spot(xs[0], vs[0], 0.0), spot(xs[1], vs[0], 0.0), spot(xs[1], vs[0], 0.035),
                      spot(xs[0], vs[0], 0.035)], None)):
                    if low[0] > high[0]:
                        points = points[::-1]
                        uvs = uvs[::-1] if uvs else None
                    pen.face(points, kind, WHITE, KEEP, uvs)
    under = [spot(x0, 0, -thick), spot(x0, length, -thick), spot(x1, length, -thick), spot(x1, 0, -thick)]
    pen.face(under if low[0] < high[0] else under[::-1], PLANKS, grey(0.7))


def gable_roof(pen, w, d, h, rise, kind, over=0.55, side=0.35):
    """Ridge along x. Returns the height of the roof at a depth y."""
    slope = rise / (d / 2)
    low = h - over * slope
    tiled_slope(pen, -side, w + side, (-over, low), (d / 2, h + rise), kind)
    tiled_slope(pen, -side, w + side, (d + over, low), (d / 2, h + rise), kind)
    # Ridge tiles overlap one another.
    count = max(3, round((w + 2 * side) / 0.40)) if not Solid.coarse else 1
    for index in range(count):
        a = -side + (w + 2 * side) * index / count
        b = a + (w + 2 * side) / count + 0.05
        pen.tube([(a, d / 2, h + rise + 0.05), (b, d / 2, h + rise + 0.02)], 0.115, kind, WHITE, 7)
    # Barge boards close the ends.
    for x in (-side, w + side):
        for y0, z0, y1, z1 in ((-over, low, d / 2, h + rise), (d + over, low, d / 2, h + rise)):
            out = 0.03 if x > 0 else -0.03
            pen.face(((x + out, y0, z0 - 0.20), (x + out, y1, z1 - 0.20), (x + out, y1, z1 + 0.06),
                      (x + out, y0, z0 + 0.06)), PLANKS, grey(0.75))
    for y, out in ((-over, -1), (d + over, 1)):
        gutter = [(-side, y + out * 0.07, low - 0.02), (w + side, y + out * 0.07, low - 0.05)]
        pen.tube(gutter, 0.065, STEEL, (0.42, 0.36, 0.30), 6)
    for x in (0.12, w - 0.12):
        pen.tube([(x, -over - 0.05, low - 0.06), (x, -0.10, low - 0.55), (x, -0.10, 0.25),
                  (x, -0.22, 0.12)], 0.042, STEEL, (0.42, 0.36, 0.30), 6)
    count = max(4, round(w / 0.62)) if not Solid.coarse else 0
    if not count:
        return
    for index in range(count + 1):
        x = w * index / count
        pen.box(x - 0.045, x + 0.045, -over + 0.06, 0.05, low - 0.10, low + 0.03, PLANKS, grey(0.7), skip="b")


def gable_wall(pen, d, h, rise, kind, paint, shade=WHITE):
    """The triangle under a roof, on a wall of width d at y = 0 of the pen."""
    count = 8
    for index in range(count):
        a, b = d * index / count, d * (index + 1) / count
        za = h + rise * (1 - abs(2 * a / d - 1))
        zb = h + rise * (1 - abs(2 * b / d - 1))
        pen.face(((a, 0, h), (b, 0, h), (b, 0, zb), (a, 0, za)), kind, shade, paint)


def chimney(pen, x, y, z, h, rng):
    s = 0.36
    pen.box(x - s, x + s, y - s * 0.8, y + s * 0.8, z, z + h, RUBBLE, WHITE, skip="u")
    pen.box(x - s - 0.08, x + s + 0.08, y - s * 0.8 - 0.08, y + s * 0.8 + 0.08, z + h, z + h + 0.12,
            ASHLAR, grey(0.8))
    for index in range(rng.randint(1, 2)):
        px = x - 0.16 + index * 0.32
        pen.tube([(px, y, z + h + 0.1), (px, y, z + h + 0.55)], 0.10, CLAY, WHITE, 8)


def corner_stones(pen, x, h, direction):
    """Alternating long and short blocks up the corner of a house."""
    z, index = 0.55, 0
    while z < h - 0.45:
        long = 0.52 if index % 2 else 0.30
        a, b = sorted((x - direction * 0.035, x + direction * long))
        pen.box(a, b, -0.035, 0.02, z + 0.01, z + 0.39, ASHLAR, STONE, skip="b")
        z += 0.40
        index += 1


def town_house(seed, floors, w, turned=False, shopfront=True):
    """A plastered house of the old coastal towns."""
    rng = random.Random(seed)
    pen = Solid()
    d, storey, ground = rng.uniform(8.2, 9.6), 2.95, 3.5
    h = ground + (floors - 1) * storey + 0.35
    columns = max(2, round(w / 2.75))
    pitch = w / columns
    holes, late = [], []
    door_at = rng.randrange(columns)
    cloth = rng.choice([(0.62, 0.13, 0.10), (0.10, 0.30, 0.36), (0.66, 0.46, 0.12), (0.16, 0.34, 0.18)])
    with_balcony = rng.randrange(columns) if floors > 1 and rng.random() < 0.75 else -1
    blossom = rng.random() < 0.6
    for column in range(columns):
        middle = pitch * (column + 0.5)
        if column == door_at:
            dw, dh = 1.25, 2.75
            holes.append((middle - dw / 2, middle + dw / 2, 0, dh))
            late.append(lambda x=middle - dw / 2: door(pen, x, dw, dh, rng))
        elif shopfront and rng.random() < 0.7:
            sw, sh = min(2.1, pitch - 0.5), 2.45
            holes.append((middle - sw / 2, middle + sw / 2, 0, sh))
            late.append(lambda x=middle - sw / 2, sw=sw, sh=sh: shop(pen, x, sw, sh, rng, cloth))
        else:
            holes.append((middle - 0.5, middle + 0.5, 1.05, 2.55))
            late.append(lambda x=middle - 0.5: window(pen, x, 1.05, 1.0, 1.5, rng))
        for floor in range(1, floors):
            base = ground + (floor - 1) * storey + 0.85
            ww, wh = 0.98, 1.55 if floor < floors - 1 or floors < 4 else 1.15
            if column == with_balcony and floor == 1:
                base, wh = base - 0.80, 2.30
                late.append(lambda x=middle, z=base: balcony(pen, x - 1.25, x + 1.25, z - 0.02))
            holes.append((middle - ww / 2, middle + ww / 2, base, base + wh))
            late.append(lambda x=middle - ww / 2, z=base, wh=wh, f=blossom and floor == 1
                        and column != with_balcony: window(pen, x, z, 0.98, wh, rng, True, f))
    pen.wall(0, w, 0, h, holes)
    for detail in late:
        detail()
    # Plinth, string course and cornice.
    cuts = sorted((a - 0.2, b + 0.2) for a, b, low, _ in holes if low == 0)
    x = 0.0
    for a, b in [*cuts, (w, w)]:
        if a - x > 0.1:
            pen.box(x, a, -0.07, 0.02, 0, 0.56, RUBBLE, WHITE, skip="bu")
            pen.box(x, a, -0.10, 0.02, 0.56, 0.63, ASHLAR, STONE, skip="bu")
        x = max(x, b)
    pen.box(-0.04, w + 0.04, -0.10, 0.02, ground - 0.02, ground + 0.13, ASHLAR, STONE, skip="b")
    pen.box(-0.06, w + 0.06, -0.15, 0.02, h - 0.30, h - 0.16, ASHLAR, STONE, skip="b")
    pen.box(-0.10, w + 0.10, -0.24, 0.02, h - 0.16, h - 0.02, ASHLAR, STONE, skip="b")
    if rng.random() < 0.6:
        corner_stones(pen, 0.0, h - 0.3, 1)
        corner_stones(pen, w, h - 0.3, -1)
    # The sides see less of the road and carry less.
    for side in (pen.move(w, 0, 0, math.pi / 2), pen.move(0, d, 0, -math.pi / 2)):
        openings = []
        for floor in range(1, floors):
            base = ground + (floor - 1) * storey + 0.85
            openings.append((d * 0.3 - 0.45, d * 0.3 + 0.45, base, base + 1.4))
        side.wall(0, d, 0, h, openings, step=1.6)
        for a, _, base, _ in openings:
            window(side, a, base, 0.9, 1.4, rng, rng.random() < 0.6)
        side.box(0, d, -0.06, 0.02, 0, 0.56, RUBBLE, WHITE, skip="bu")
        if not turned:
            gable_wall(side, d, h, d * 0.23, PLASTER, WALL)
    pen.move(w, d, 0, math.pi).wall(0, w, 0, h, [], step=3.0)
    if turned:
        roof = pen.move(w, 0, 0, math.pi / 2)
        gable_roof(roof, d, w, h, w * 0.25, CLAY)
        gable_wall(pen, w, h, w * 0.25, PLASTER, WALL)
        gable_wall(pen.move(w, d, 0, math.pi), w, h, w * 0.25, PLASTER, WALL)
        chimney(pen, w * 0.3, d * 0.6, h + w * 0.06, 1.7, rng)
    else:
        rise = d * 0.23
        gable_roof(pen, w, d, h, rise, CLAY)
        chimney(pen, w * rng.uniform(0.15, 0.4), d * 0.36, h + rise * 0.5, 1.6, rng)
        if rng.random() < 0.6:
            chimney(pen, w * rng.uniform(0.65, 0.85), d * 0.62, h + rise * 0.55, 1.5, rng)
    return pen
