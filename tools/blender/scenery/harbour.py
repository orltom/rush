"""What stands on a quay: halls, containers, cranes, boats and lamps."""
import math
import random

from houses import DARK, STONE
from solid import (ASHLAR, CLOTH, GLASS, IRON, KEEP, LAMP, LEAVES, PAINTWOOD, PLANKS, PLASTER, RUBBLE, RUST,
                   STEEL, WALL, WHITE, WOOD, Solid, grey)

PAINT = (0.9, 0.9, 0.9)


def hall(seed, w):
    """A corrugated hall on a stone base, with sliding doors, high windows and vents."""
    rng = random.Random(seed)
    pen = Solid()
    d, h, base = 14.0, rng.uniform(6.8, 8.2), 1.0
    rise = 2.6
    gate = (w / 2 - 2.6, w / 2 + 2.6, 0, 4.7)
    panes = []
    x = 1.0
    while x + 2.2 < w:
        if x + 2.2 < gate[0] - 0.4 or x > gate[1] + 0.4:
            panes.append((x, x + 2.0, h - 2.3, h - 1.0))
        x += 2.9
    pen.wall(0, w, 0, h, [gate, *panes], IRON, WHITE, WALL, 1.2)
    for a, b, low, high in panes:
        for index in range(1, 4):
            post = a + (b - a) * index / 4
            pen.box(post - 0.03, post + 0.03, 0.04, 0.10, low, high, STEEL, DARK, skip="btu")
        pen.box(a, b, 0.04, 0.10, (low + high) / 2 - 0.03, (low + high) / 2 + 0.03, STEEL, DARK, skip="blr")
        pen.face(((a, 0.12, low), (b, 0.12, low), (b, 0.12, high), (a, 0.12, high)), GLASS, WHITE, KEEP,
                 [(0, 0), (b - a, 0), (b - a, high - low), (0, high - low)])
        pen.box(a - 0.08, b + 0.08, -0.07, 0.02, high, high + 0.10, STEEL, DARK, skip="b")
        pen.box(a - 0.08, b + 0.08, -0.12, 0.05, low - 0.08, low, STEEL, DARK, skip="b")
    for a, b in ((0.0, gate[0] - 0.3), (gate[1] + 0.3, w)):
        pen.box(a, b, -0.12, 0.02, 0, base, RUBBLE, WHITE, skip="bu")
        pen.box(a, b, -0.16, 0.02, base, base + 0.10, ASHLAR, STONE, skip="b")
    # Door leaves on a rail, one of them slid open a little.
    slide = rng.uniform(0.0, 1.4)
    for x0, x1 in ((gate[0] - slide, w / 2 - slide), (w / 2, gate[1])):
        pen.box(x0, x1, -0.14, -0.05, 0.05, 4.7, PLANKS, grey(0.95), KEEP)
        for z in (0.35, 2.3, 4.25):
            pen.box(x0, x1, -0.18, -0.14, z, z + 0.18, PLANKS, grey(0.7), skip="b")
        for a, b in ((x0, x1), (x1, x0)):
            pen.tube([(a + (0.1 if a < b else -0.1), -0.16, 0.5), (b, -0.16, 2.3)], 0.06, PLANKS, grey(0.7), 4)
    pen.face(((gate[0], 0.6, 0), (gate[1], 0.6, 0), (gate[1], 0.6, 4.7), (gate[0], 0.6, 4.7)), STEEL,
             (0.03, 0.03, 0.04))
    pen.box(gate[0] - 3.0, gate[1] + 0.4, -0.22, -0.02, 4.75, 4.90, STEEL, DARK)
    for x in (gate[0] - 0.8, gate[1] + 0.8):
        pen.tube([(x, 0, 5.9), (x, -0.8, 6.15), (x, -0.95, 5.95)], 0.03, STEEL, DARK, 5)
        pen.tube([(x, -0.95, 5.98), (x, -0.95, 5.80)], 0.20, STEEL, DARK, 8)
        pen.box(x - 0.11, x + 0.11, -1.06, -0.84, 5.74, 5.80, LAMP, (1.0, 0.76, 0.45))
    pen.box(w / 2 - 2.4, w / 2 + 2.4, -0.10, 0.02, 5.2, 6.2, PAINTWOOD, WHITE, WOOD, skip="b")
    for x in [i * w / 6 for i in range(7)]:
        pen.box(x - 0.09, x + 0.09, -0.10, 0.02, base, h, STEEL, (0.30, 0.31, 0.33), skip="b")
    for side in (pen.move(w, 0, 0, math.pi / 2), pen.move(0, d, 0, -math.pi / 2)):
        side.wall(0, d, 0, h, [], IRON, WHITE, WALL, 2.0)
        side.box(0, d, -0.1, 0.02, 0, base, RUBBLE, WHITE, skip="bu")
        for index in range(8):
            a, b = d * index / 8, d * (index + 1) / 8
            za, zb = (h + rise * (1 - abs(2 * v / d - 1)) for v in (a, b))
            side.face(((a, 0, h), (b, 0, h), (b, 0, zb), (a, 0, za)), IRON, WHITE, WALL)
    pen.move(w, d, 0, math.pi).wall(0, w, 0, h, [], IRON, WHITE, WALL, 4.0)
    waves = round(w / 0.3)
    for y0, y1 in ((-0.6, d / 2), (d + 0.6, d / 2)):
        z0, z1 = h - 0.6 * rise / (d / 2), h + rise
        for index in range(waves * 2):
            a, b = [-0.4 + (w + 0.8) * i / (waves * 2) for i in (index, index + 1)]
            la, lb = (0.05 if i % 2 else 0.0 for i in (index, index + 1))
            points = [(a, y0, z0 + la), (b, y0, z0 + lb), (b, y1, z1 + lb), (a, y1, z1 + la)]
            uvs = [(a / 2.4, 0), (b / 2.4, 0), (b / 2.4, 3.1), (a / 2.4, 3.1)]
            if y0 > y1:
                points, uvs = points[::-1], uvs[::-1]
            pen.face(points, RUST, WHITE, KEEP, uvs)
    pen.box(-0.4, w + 0.4, d / 2 - 0.25, d / 2 + 0.25, h + rise + 0.02, h + rise + 0.12, RUST, WHITE)
    for x in (w * 0.25, w * 0.75):
        pen.tube([(x, d / 2, h + rise), (x, d / 2, h + rise + 0.7)], 0.32, RUST, WHITE, 10)
        pen.tube([(x, d / 2, h + rise + 0.75), (x, d / 2, h + rise + 0.95)], 0.50, RUST, grey(0.8), 10)
    return pen


def container():
    """Twelve metres of steel with real corrugation, corner posts and door bars. x is its length."""
    pen = Solid()
    w, d, h = 12.0, 2.44, 2.59
    def side(front, length):
        count = round(length / 0.28)
        for index in range(count):
            a = 0.1 + (length - 0.2) * index / count
            s = (length - 0.2) / count
            marks = [(a, 0.0), (a + s * 0.30, 0.0), (a + s * 0.5, 0.045), (a + s * 0.80, 0.045), (a + s, 0.0)]
            for (p, y0), (q, y1) in zip(marks, marks[1:]):
                front.face(((p, 0.03 + y0, 0.14), (q, 0.03 + y1, 0.14), (q, 0.03 + y1, h - 0.10),
                            (p, 0.03 + y0, h - 0.10)), IRON, PAINT, WALL)
    side(pen, w)
    side(pen.move(w, d, 0, math.pi), w)
    side(pen.move(0, d, 0, -math.pi / 2), d)
    pen.box(0.1, w - 0.1, 0.05, d - 0.05, h - 0.06, h - 0.03, IRON, PAINT, WALL)
    for y in (0.0, d - 0.14):
        pen.box(0, w, y, y + 0.14, 0, 0.14, IRON, grey(0.75), WALL)
        pen.box(0, w, y, y + 0.14, h - 0.10, h, IRON, grey(0.9), WALL)
    for x in (0.0, w - 0.17):
        for y in (0.0, d - 0.17):
            pen.box(x, x + 0.17, y, y + 0.17, 0, h, IRON, grey(0.85), WALL)
            for z in (0, h - 0.12):
                pen.box(x - 0.01, x + 0.18, y - 0.01, y + 0.18, z - 0.005, z + 0.125, STEEL, grey(0.35))
    end = pen.move(w, 0, 0, math.pi / 2)
    for leaf in range(2):
        a = 0.17 + leaf * (d - 0.34) / 2
        end.box(a + 0.01, a + (d - 0.34) / 2 - 0.01, 0.0, 0.06, 0.15, h - 0.12, IRON, PAINT, WALL, "b")
        for share in (0.28, 0.72):
            x = a + (d - 0.34) / 2 * share
            end.tube([(x, -0.05, 0.12), (x, -0.05, h - 0.10)], 0.022, STEEL, grey(0.6), 6)
            end.box(x - 0.02, x + 0.24, -0.08, -0.05, 1.05, 1.09, STEEL, grey(0.6))
    return pen


def crane():
    """A slewing harbour crane on a portal. Its boom reaches away from the road."""
    pen = Solid()
    legs, top = 5.2, 15.0
    def lattice(a, b, size, bays, kind=IRON, shade=WHITE, paint=WALL):
        ax, ay, az = a
        bx, by, bz = b
        corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        def spot(share, corner):
            narrow = 1.0 - 0.55 * share
            u, v = corners[corner % 4]
            return (ax + (bx - ax) * share + u * size * narrow, ay + (by - ay) * share,
                    az + (bz - az) * share + v * size * narrow) if abs(by - ay) > abs(bz - az) * 0.6 else (
                ax + (bx - ax) * share + u * size * narrow, ay + (by - ay) * share + v * size * narrow,
                az + (bz - az) * share)
        for corner in range(4):
            pen.tube([spot(0, corner), spot(1, corner)], 0.10, kind, shade, 5, paint)
            for bay in range(bays):
                s, t = bay / bays, (bay + 1) / bays
                pen.tube([spot(s, corner), spot(t, corner + 1)], 0.05, kind, shade, 4, paint)
                pen.tube([spot(t, corner), spot(t, corner + 1)], 0.045, kind, shade, 4, paint)
    for x in (-legs, legs):
        for y in (-legs, legs):
            pen.box(x - 0.55, x + 0.55, y - 0.9, y + 0.9, 0.0, 1.0, IRON, grey(0.5), WALL)
            for wheel in (-0.5, 0.5):
                pen.tube([(x - 0.3, y + wheel, 0.32), (x + 0.3, y + wheel, 0.32)], 0.32, STEEL, DARK, 12)
            pen.tube([(x, y, 1.0), (x * 0.62, y * 0.62, top)], 0.38, IRON, WHITE, 8, WALL)
    for z, share in ((5.5, 0.86), (10.5, 0.73)):
        r = legs * share
        for a, b in (((-r, -r), (r, -r)), ((r, -r), (r, r)), ((r, r), (-r, r)), ((-r, r), (-r, -r))):
            pen.tube([(*a, z), (*b, z)], 0.20, IRON, WHITE, 6, WALL)
            pen.tube([(*a, z), (b[0] * 0.86, b[1] * 0.86, z + 4.6)], 0.10, IRON, WHITE, 5, WALL)
    pen.box(-3.6, 3.6, -3.6, 3.6, top, top + 0.5, IRON, grey(0.7), WALL)
    pen.tube([(0, 0, top + 0.5), (0, 0, top + 1.3)], 2.2, STEEL, DARK, 18)
    z = top + 1.3
    pen.box(-2.4, 2.4, -4.2, 2.6, z, z + 3.4, IRON, WHITE, WALL)
    pen.box(-2.6, 2.6, -4.4, 2.8, z + 3.4, z + 3.6, IRON, grey(0.7), WALL)
    pen.box(1.4, 3.3, 2.2, 4.4, z + 0.4, z + 2.8, IRON, WHITE, WALL)
    for a, b in (((1.5, 4.43), (3.2, 4.43)), ):
        pen.face(((b[0], a[1], z + 1.2), (a[0], a[1], z + 1.2), (a[0], a[1], z + 2.6), (b[0], a[1], z + 2.6)),
                 GLASS, WHITE, KEEP, [(0, 0), (1.7, 0), (1.7, 1.4), (0, 1.4)])
    # y grows away from the road, over the water.
    tip = (0, 30.0, z + 17.0)
    lattice((0, 2.4, z + 1.6), tip, 1.0, 14)
    lattice((0, -1.6, z + 3.4), (0, -2.8, z + 13.0), 0.9, 5)
    for x in (-0.6, 0.6):
        pen.tube([(x, -2.8, z + 13.0), (x * 0.5, 29.0, z + 17.2)], 0.035, STEEL, DARK, 4)
        pen.tube([(x, -2.8, z + 13.0), (x * 2.5, -4.0, z + 3.6)], 0.05, STEEL, DARK, 4)
    pen.box(-1.8, 1.8, -5.6, -4.2, z + 0.3, z + 2.3, STEEL, grey(0.4))
    pen.tube([(0, 30.0, z + 16.8), (0, 30.0, 12.0)], 0.04, STEEL, DARK, 4)
    pen.box(-0.35, 0.35, 29.6, 30.4, 10.6, 12.0, IRON, (1.0, 0.75, 0.2))
    pen.tube([(0, 30, 10.6), (0, 30, 10.2), (0.25, 30, 9.95), (0.1, 30, 9.7), (-0.15, 30, 9.85)], 0.07, STEEL, DARK, 6)
    pen.box(-0.25, 0.25, 29.75, 30.25, z + 17.4, z + 17.9, LAMP, (1.0, 0.16, 0.1))
    for index in range(26):
        s = index / 26
        a, r = s * 10.5 + 0.8, -legs + 0.4
        pen.box(r + 0.4 + s * 1.6 - 0.35, r + 0.4 + s * 1.6 + 0.35, -legs - 0.35 + s * 1.7, -legs - 0.25 + s * 1.7,
                a, a + 0.05, STEEL, DARK)
    return pen


def boat(seed):
    """A small fishing boat. The bow points to -x and the water stands at z = 0."""
    rng = random.Random(seed)
    pen = Solid()
    stations = []
    for index in range(13):
        s = index / 12
        beam = 1.75 * min(1.0, (s / 0.42) ** 0.62) if s else 0.03
        beam *= 1.0 - 0.16 * max(0.0, s - 0.7) / 0.3
        sheer = 1.05 + 0.95 * (1 - s) ** 2.2 + 0.12 * s
        x = -5.4 + 10.4 * s - 0.6 * (1 - s) ** 3
        ring = [(x, 0.0, -0.8), (x, beam * 0.62, -0.45), (x, beam * 0.92, 0.12), (x, beam, sheer * 0.72),
                (x, beam * 1.03, sheer)]
        stations.append(ring)
    for last, ring in zip(stations, stations[1:]):
        for level in range(4):
            shade = (0.45, 0.13, 0.10) if level == 0 else (WHITE if level != 3 else (1.0, 1.0, 1.0))
            paint = KEEP if level == 0 or level == 3 else WALL
            for flip in (1, -1):
                points = [last[level], ring[level], ring[level + 1], last[level + 1]]
                points = [(p[0], -p[1] * flip, p[2]) for p in points]
                pen.face(points if flip == 1 else points[::-1], PAINTWOOD, shade, paint, smooth=True)
        deck = 0.62
        a, b = last[3], ring[3]
        pen.face(((a[0], -a[1] * 0.97, deck), (b[0], -b[1] * 0.97, deck), (b[0], b[1] * 0.97, deck),
                  (a[0], a[1] * 0.97, deck)), PLANKS, grey(0.9))
        for flip in (1, -1):
            a, b = last[4], ring[4]
            pen.tube([(a[0], a[1] * flip, a[2]), (b[0], b[1] * flip, b[2])], 0.06, PLANKS, grey(0.8), 5)
            inner = [(a[0], a[1] * 0.95 * flip, a[2]), (b[0], b[1] * 0.95 * flip, b[2]),
                     (b[0], b[1] * 0.95 * flip, deck), (a[0], a[1] * 0.95 * flip, deck)]
            pen.face(inner if flip == 1 else inner[::-1], PAINTWOOD, grey(0.8))
    end = stations[-1]
    pen.face([(p[0], p[1], p[2]) for p in end] + [(p[0], -p[1], p[2]) for p in end[::-1]], PAINTWOOD,
             WHITE, WALL)
    x0, x1 = 0.9, 3.5
    pen.box(x0, x1, -1.05, 1.05, 0.62, 2.95, PAINTWOOD, WHITE, KEEP)
    pen.box(x0 - 0.35, x1 + 0.2, -1.25, 1.25, 2.95, 3.07, PAINTWOOD, WHITE, WOOD)
    for a, b, y in ((x0 + 0.2, x0 + 1.1, -1.07), (x0 + 1.4, x0 + 2.3, -1.07)):
        pen.face(((a, y, 1.9), (b, y, 1.9), (b, y, 2.65), (a, y, 2.65)), GLASS, WHITE, KEEP,
                 [(0, 0), (0.9, 0), (0.9, 0.75), (0, 0.75)])
        pen.face(((b, -y, 1.9), (a, -y, 1.9), (a, -y, 2.65), (b, -y, 2.65)), GLASS, WHITE, KEEP,
                 [(0, 0), (0.9, 0), (0.9, 0.75), (0, 0.75)])
    pen.face(((x0 - 0.02, 0.9, 1.9), (x0 - 0.02, -0.9, 1.9), (x0 - 0.02, -0.9, 2.7), (x0 - 0.02, 0.9, 2.7)),
             GLASS, WHITE, KEEP, [(0, 0), (1.8, 0), (1.8, 0.8), (0, 0.8)])
    pen.tube([(0.2, 0, 0.6), (0.2, 0, 7.2)], 0.09, PLANKS, WHITE, 7)
    pen.tube([(0.2, 0, 2.6), (-3.8, 0, 4.4)], 0.06, PLANKS, WHITE, 6)
    for target in ((-5.7, 0, 1.95), (4.9, 1.2, 1.2), (4.9, -1.2, 1.2), (-3.8, 0, 4.4)):
        pen.tube([(0.2, 0, 7.0), target], 0.012, STEEL, DARK, 3)
    pen.box(0.1, 0.3, -0.1, 0.1, 7.2, 7.42, LAMP, (1.0, 0.85, 0.6))
    for index in range(4):
        x = -2.9 + index * 2.0
        for flip in (1, -1):
            pen.tube([(x, flip * 1.92, 0.95), (x, flip * 1.92, 0.35)], 0.13, STEEL, (0.85, 0.45, 0.12), 8)
    for index in range(5):
        x, y = rng.uniform(-3.4, -0.6), rng.uniform(-0.7, 0.7)
        pen.box(x - 0.3, x + 0.3, y - 0.2, y + 0.2, 0.62, 0.62 + rng.uniform(0.25, 0.5), PAINTWOOD,
                rng.choice([(0.2, 0.42, 0.65), (0.75, 0.35, 0.12), (0.85, 0.82, 0.75)]))
    return pen


def goods(seed):
    """Barrels, crates and sacks in a group."""
    rng = random.Random(seed)
    pen = Solid()
    for index in range(rng.randint(3, 6)):
        spot = pen.move(rng.uniform(-1.6, 1.6), rng.uniform(-0.6, 0.6), 0, rng.uniform(0, 1.5))
        if rng.random() < 0.5:
            rings = [(0.0, 0.26), (0.22, 0.32), (0.45, 0.345), (0.68, 0.32), (0.9, 0.26)]
            for (z0, r0), (z1, r1) in zip(rings, rings[1:]):
                for s in range(12):
                    a, b = math.tau * s / 12, math.tau * (s + 1) / 12
                    spot.face(((math.cos(a) * r0, math.sin(a) * r0, z0), (math.cos(b) * r0, math.sin(b) * r0, z0),
                               (math.cos(b) * r1, math.sin(b) * r1, z1), (math.cos(a) * r1, math.sin(a) * r1, z1)),
                              PLANKS, grey(1.05), KEEP, [(z0, s / 6), (z0, (s + 1) / 6), (z1, (s + 1) / 6), (z1, s / 6)],
                              True)
            for z, r in ((0.12, 0.30), (0.30, 0.335), (0.60, 0.335), (0.78, 0.30)):
                ring = [(math.cos(t) * r, math.sin(t) * r, z) for t in (math.tau * s / 12 for s in range(13))]
                spot.tube(ring, 0.014, STEEL, (0.2, 0.18, 0.17), 4)
            spot.face([(math.cos(t) * 0.25, math.sin(t) * 0.25, 0.87) for t in (math.tau * s / 12 for s in range(12))],
                      PLANKS, grey(0.8))
        else:
            s, h = rng.uniform(0.35, 0.5), rng.uniform(0.5, 0.8)
            spot.box(-s, s, -s, s, 0.03, h, PLANKS, grey(1.1))
            for z in (0.0, h - 0.12):
                spot.box(-s - 0.025, s + 0.025, -s - 0.025, s + 0.025, z, z + 0.12, PLANKS, grey(0.8))
            for x in (-s, s):
                for y in (-s, s):
                    spot.box(x - 0.05, x + 0.05, y - 0.05, y + 0.05, 0, h, PLANKS, grey(0.8))
    return pen


def bollard():
    pen = Solid()
    rows = [(0.0, 0.34), (0.08, 0.34), (0.10, 0.20), (0.42, 0.17), (0.50, 0.29), (0.62, 0.30), (0.70, 0.20), (0.72, 0.02)]
    for (z0, r0), (z1, r1) in zip(rows, rows[1:]):
        for s in range(14):
            a, b = math.tau * s / 14, math.tau * (s + 1) / 14
            pen.face(((math.cos(a) * r0, math.sin(a) * r0, z0), (math.cos(b) * r0, math.sin(b) * r0, z0),
                      (math.cos(b) * r1, math.sin(b) * r1, z1), (math.cos(a) * r1, math.sin(a) * r1, z1)), STEEL, DARK, smooth=True)
    return pen


def shrub(pen, rng, size, count, low, colors):
    """Leaf cards in a ball."""
    for _ in range(count):
        t, u = rng.uniform(0, math.tau), rng.uniform(-0.4, 1.0)
        r = size * math.sqrt(max(0.05, 1 - u * u)) * rng.uniform(0.55, 1.0)
        x, y, z = math.cos(t) * r, math.sin(t) * r, low + size * (0.6 + u * 0.9)
        s, turn = size * rng.uniform(0.32, 0.5), t + math.pi / 2 + rng.uniform(-0.7, 0.7)
        dx, dy, lean = math.cos(turn) * s, math.sin(turn) * s, rng.uniform(-0.3, 0.6) * s
        nx, ny = math.cos(t) * lean, math.sin(t) * lean
        pen.face(((x - dx, y - dy, z - s), (x + dx, y + dy, z - s), (x + dx - nx, y + dy - ny, z + s),
                  (x - dx - nx, y - dy - ny, z + s)), LEAVES, rng.choice(colors), KEEP, [(0, 0), (1, 0), (1, 1), (0, 1)])


def planter(seed):
    """A clay pot with a shrub in it."""
    rng = random.Random(seed)
    pen = Solid()
    rows = [(0.0, 0.30), (0.45, 0.42), (0.47, 0.48), (0.60, 0.49), (0.60, 0.40), (0.52, 0.0)]
    for (z0, r0), (z1, r1) in zip(rows, rows[1:]):
        for s in range(16):
            a, b = math.tau * s / 16, math.tau * (s + 1) / 16
            pen.face(((math.cos(a) * r0, math.sin(a) * r0, z0), (math.cos(b) * r0, math.sin(b) * r0, z0),
                      (math.cos(b) * r1, math.sin(b) * r1, z1), (math.cos(a) * r1, math.sin(a) * r1, z1)), CLOTH,
                     (0.46, 0.20, 0.11), smooth=True)
    greens = [(0.10, 0.20, 0.06), (0.14, 0.26, 0.08), (0.08, 0.17, 0.06)]
    shrub(pen, rng, 0.62, 90, 0.5, greens + ([(0.62, 0.12, 0.24)] if seed % 2 else []))
    return pen


def table():
    """A round table with chairs under a parasol."""
    pen = Solid()
    cloth = (0.88, 0.84, 0.74)
    pen.tube([(0, 0, 0), (0, 0, 2.75)], 0.03, STEEL, grey(0.6), 6)
    pen.tube([(0, 0, 0.0), (0, 0, 0.08)], 0.30, STEEL, DARK, 12)
    for s in range(16):
        a, b = math.tau * s / 16, math.tau * (s + 1) / 16
        pen.face(((0, 0, 0.75), (math.cos(a) * 0.45, math.sin(a) * 0.45, 0.75), (math.cos(b) * 0.45, math.sin(b) * 0.45, 0.75)), PAINTWOOD, WHITE)
        pen.face(((math.cos(a) * 0.45, math.sin(a) * 0.45, 0.71), (math.cos(b) * 0.45, math.sin(b) * 0.45, 0.71),
                  (math.cos(b) * 0.45, math.sin(b) * 0.45, 0.75), (math.cos(a) * 0.45, math.sin(a) * 0.45, 0.75)), PAINTWOOD, WHITE)
    for s in range(8):
        a, b = math.tau * s / 8, math.tau * (s + 1) / 8
        shade = cloth if s % 2 else (0.62, 0.16, 0.10)
        rows = [(2.72, 0.02), (2.50, 0.75), (2.20, 1.35), (2.02, 1.36)]
        for (z0, r0), (z1, r1) in zip(rows, rows[1:]):
            points = [(math.cos(a) * r1, math.sin(a) * r1, z1), (math.cos(b) * r1, math.sin(b) * r1, z1),
                      (math.cos(b) * r0, math.sin(b) * r0, z0), (math.cos(a) * r0, math.sin(a) * r0, z0)]
            pen.face(points, CLOTH, shade)
    for turn in (0.4, 2.5, 4.4):
        chair = pen.move(math.cos(turn) * 0.8, math.sin(turn) * 0.8, 0, turn - math.pi / 2)
        chair.box(-0.21, 0.21, -0.2, 0.22, 0.43, 0.47, PLANKS, grey(1.1))
        for x in (-0.19, 0.19):
            chair.tube([(x, -0.18, 0), (x, -0.18, 0.44)], 0.018, STEEL, DARK, 5)
            chair.tube([(x, 0.2, 0), (x, 0.2, 0.45), (x, 0.28, 0.92)], 0.018, STEEL, DARK, 5)
        for z in (0.62, 0.74, 0.86):
            chair.box(-0.2, 0.2, 0.235, 0.255, z, z + 0.07, PLANKS, grey(1.1))
    return pen
