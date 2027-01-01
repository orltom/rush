"""Timber houses of a desert town: false fronts, boardwalks and swing doors."""
import math
import random

from houses import DARK, window
from solid import (CLOTH, GLASS, IRON, KEEP, LAMP, PAINTWOOD, PLANKS, RUST, STEEL, WALL, WHITE, WOOD,
                   Solid, grey)


def store(seed, w, floors, painted=True):
    rng = random.Random(seed)
    pen = Solid()
    d, step = rng.uniform(9.0, 11.0), 0.35
    h = 3.4 + (floors - 1) * 2.9
    front = h + rng.uniform(1.4, 2.4)
    kind, paint = (PAINTWOOD, WALL) if painted else (PLANKS, KEEP)
    middle = w / 2
    holes = [(middle - 0.75, middle + 0.75, step, step + 2.5)]
    holes += [(x - 0.75, x + 0.75, step + 0.8, step + 2.3) for x in (w * 0.18, w * 0.82)]
    for floor in range(1, floors):
        base = 3.4 + (floor - 1) * 2.9 + 0.9
        holes += [(x - 0.5, x + 0.5, base, base + 1.5) for x in (w * 0.2, w * 0.5, w * 0.8)]
    # Boards run across the front, each lapping over the next.
    z = 0.0
    while z < front - 0.3:
        top = min(z + 0.24, front - 0.3)
        cuts = [0.0, w]
        for a, b, low, high in holes:
            if low < (z + top) / 2 < high:
                cuts += [a, b]
        cuts.sort()
        for a, b in zip(cuts[::2], cuts[1::2]):
            pieces = max(1, round((b - a) / 2.4))
            shade = grey(rng.uniform(0.82, 1.0))
            for i in range(pieces):
                p, q = a + (b - a) * i / pieces, a + (b - a) * (i + 1) / pieces
                pen.face(((p, -0.035, z), (q, -0.035, z), (q, 0.0, top), (p, 0.0, top)), kind, shade, paint,
                         [(z / 1.8, p / 1.8), (z / 1.8, q / 1.8), (top / 1.8, q / 1.8), (top / 1.8, p / 1.8)])
                pen.face(((p, 0.0, z), (q, 0.0, z), (q, -0.035, z), (p, -0.035, z)), kind, grey(0.5), paint)
        z = top
    pen.box(-0.12, w + 0.12, -0.16, 0.2, front - 0.3, front, PAINTWOOD, WHITE, WOOD)
    pen.box(-0.22, w + 0.22, -0.30, 0.2, front, front + 0.12, PAINTWOOD, WHITE, WOOD)
    for index in range(round(w / 0.7)):
        x = 0.25 + (w - 0.5) * index / (round(w / 0.7) - 1)
        pen.box(x - 0.07, x + 0.07, -0.27, 0.0, front - 0.45, front - 0.02, PAINTWOOD, grey(0.9), WOOD, skip="b")
    for x in (0.0, w):
        pen.box(x - 0.1, x + 0.1, -0.09, 0.03, 0, front - 0.3, PAINTWOOD, WHITE, WOOD, skip="b")
    # The sign: a board with a frame and painted strokes too far away to read.
    sz = h + 0.15
    pen.box(w * 0.14, w * 0.86, -0.14, -0.02, sz, sz + 0.95, PAINTWOOD, (0.86, 0.78, 0.60))
    for a, b, c, e in ((0.14, 0.86, 0, 0.08), (0.14, 0.86, 0.87, 0.95)):
        pen.box(w * a, w * b, -0.18, -0.02, sz + c, sz + e, PAINTWOOD, grey(0.8), WOOD)
    x = w * 0.22
    while x < w * 0.76:
        long = rng.uniform(0.25, 0.42)
        for a, b, c, e in ((0, 0.09, 0, 0.5), (long - 0.09, long, 0, 0.5), (0, long, 0.41, 0.5),
                           (0, long, 0.2, 0.28) if rng.random() < 0.6 else (0, long, 0, 0.09)):
            pen.box(x + a, x + b, -0.155, -0.14, sz + 0.22 + c, sz + 0.22 + e, PAINTWOOD, (0.25, 0.09, 0.06), skip="b")
        x += long + 0.14
    # Swing doors stand before a dark room.
    pen.face(((middle - 0.75, 0.5, step), (middle + 0.75, 0.5, step), (middle + 0.75, 0.5, step + 2.5),
              (middle - 0.75, 0.5, step + 2.5)), LAMP, (0.30, 0.17, 0.07))
    for side in (-1, 1):
        a, b = sorted((middle + side * 0.74, middle + side * 0.03))
        pen.box(a, a + 0.08, 0.05, 0.10, step + 0.45, step + 1.75, PAINTWOOD, WHITE, WOOD)
        pen.box(b - 0.08, b, 0.05, 0.10, step + 0.45, step + 1.75, PAINTWOOD, WHITE, WOOD)
        for low in [step + 0.45 + i * 0.13 for i in range(10)]:
            pen.face(((a + 0.08, 0.05, low), (b - 0.08, 0.05, low), (b - 0.08, 0.09, low + 0.12),
                      (a + 0.08, 0.09, low + 0.12)), PAINTWOOD, grey(0.9), WOOD)
        pen.box(middle + side * 0.75 - 0.07, middle + side * 0.75 + 0.07, -0.08, 0.1, step, step + 2.6, PAINTWOOD, WHITE, WOOD)
    pen.box(middle - 0.9, middle + 0.9, -0.1, 0.1, step + 2.5, step + 2.68, PAINTWOOD, WHITE, WOOD)
    for a, b, low, high in holes[1:]:
        window(pen, a, low, b - a, high - low, rng, False, False, PAINTWOOD)
    # Boardwalk and porch.
    for index in range(round(w / 0.24)):
        a = w * index / round(w / 0.24)
        pen.box(a + 0.01, a + 0.225, -2.7, 0.0, step - 0.06, step + rng.uniform(-0.012, 0.012), PLANKS, grey(rng.uniform(0.7, 1.0)), skip="ub")
    pen.box(0, w, -2.62, -2.5, 0.0, step - 0.06, PLANKS, grey(0.6), skip="bu")
    pen.box(middle - 0.9, middle + 0.9, -3.05, -2.7, 0, 0.17, PLANKS, grey(0.85))
    posts = max(3, round(w / 2.6)) + 1
    for index in range(posts):
        x = 0.12 + (w - 0.24) * index / (posts - 1)
        pen.box(x - 0.08, x + 0.08, -2.55, -2.39, step, 3.05, PLANKS, grey(0.8))
        for way in (-1, 1):
            if 0 < x + way * 0.5 < w:
                pen.tube([(x, -2.47, 2.45), (x + way * 0.5, -2.47, 3.0)], 0.05, PLANKS, grey(0.75), 4)
        if index < posts - 1:
            y = 0.12 + (w - 0.24) * (index + 1) / (posts - 1)
            if not x < middle < y:
                for z in (0.55, 0.95):
                    pen.box(x, y, -2.51, -2.43, step + z - 0.05, step + z, PLANKS, grey(0.85))
    waves = round(w / 0.2)
    for index in range(waves):
        a, b = (-0.2 + (w + 0.4) * i / waves for i in (index, index + 1))
        la, lb = (0.04 if i % 2 else 0.0 for i in (index, index + 1))
        for order, drop in ((1, 0.0), (-1, 0.03)):
            points = [(a, -2.95, 3.0 + la - drop), (b, -2.95, 3.0 + lb - drop), (b, 0, 3.5 + lb - drop), (a, 0, 3.5 + la - drop)]
            pen.face(points[::order], RUST, WHITE if order == 1 else grey(0.4), KEEP,
                     [(a / 2.4, 0), (b / 2.4, 0), (b / 2.4, 1.2), (a / 2.4, 1.2)][::order])
    pen.box(-0.1, w + 0.1, -2.6, -2.35, 2.95, 3.07, PLANKS, grey(0.7))
    for x in (middle - 1.6, middle + 1.6):
        pen.tube([(x, -1.3, 3.2), (x, -1.3, 2.75)], 0.012, STEEL, DARK, 4)
        pen.box(x - 0.08, x + 0.08, -1.38, -1.22, 2.5, 2.75, LAMP, (1.0, 0.70, 0.36))
    for side in (pen.move(w, 0, 0, math.pi / 2), pen.move(0, d, 0, -math.pi / 2)):
        base = 1.3
        opening = [(d * 0.5 - 0.5, d * 0.5 + 0.5, base, base + 1.4)]
        side.wall(0, d, 0, h, opening, PLANKS, grey(0.95), KEEP, 1.4)
        window(side, d * 0.5 - 0.5, base, 1.0, 1.4, rng, False, False, PAINTWOOD)
        for index in range(1, round(d / 1.1)):
            x = d * index / round(d / 1.1)
            side.box(x - 0.03, x + 0.03, -0.03, 0.02, 0, h, PLANKS, grey(0.7), skip="b")
    pen.move(w, d, 0, math.pi).wall(0, w, 0, h - 0.8, [], PLANKS, WHITE, KEEP, 3.0)
    pen.face(((-0.2, 0, h + 0.1), (w + 0.2, 0, h + 0.1), (w + 0.2, d + 0.4, h - 0.8), (-0.2, d + 0.4, h - 0.8)), RUST, WHITE)
    pen.box(0.0, w, 0.03, 0.12, h, front, PLANKS, grey(0.7), skip="f")
    if rng.random() < 0.7:
        for i in range(3):
            pen.tube([(w * 0.25, d * 0.6, h - 0.6 + i * 0.6), (w * 0.25, d * 0.6, h + 0.05 + i * 0.6)], 0.14 + 0.01 * (i % 2), RUST, WHITE, 9)
        pen.tube([(w * 0.25, d * 0.6, h + 1.35), (w * 0.25, d * 0.6, h + 1.5)], 0.24, RUST, grey(0.7), 9)
    return pen


def water_tower():
    pen = Solid()
    for x in (-1.9, 1.9):
        for y in (-1.9, 1.9):
            pen.tube([(x * 1.15, y * 1.15, 0), (x * 0.8, y * 0.8, 7.0)], 0.15, PLANKS, WHITE, 6)
    for z, s in ((2.3, 1.03), (4.7, 0.91)):
        r = 1.9 * s
        for a, b in (((-r, -r), (r, -r)), ((r, -r), (r, r)), ((r, r), (-r, r)), ((-r, r), (-r, -r))):
            pen.tube([(*a, z), (*b, z)], 0.09, PLANKS, grey(0.9), 5)
            pen.tube([(*a, z), (b[0] * 0.9, b[1] * 0.9, z + 2.2)], 0.05, PLANKS, grey(0.8), 4)
    pen.box(-2.3, 2.3, -2.3, 2.3, 6.9, 7.1, PLANKS, grey(0.8))
    rows, sides = [7.1, 8.0, 9.0, 10.2], 24
    for z0, z1 in zip(rows, rows[1:]):
        for s in range(sides):
            a, b = math.tau * s / sides, math.tau * (s + 1) / sides
            pen.face(((math.cos(a) * 2.0, math.sin(a) * 2.0, z0), (math.cos(b) * 2.0, math.sin(b) * 2.0, z0),
                      (math.cos(b) * 1.94, math.sin(b) * 1.94, z1), (math.cos(a) * 1.94, math.sin(a) * 1.94, z1)), PLANKS,
                     grey(0.8 + 0.2 * (s % 3) / 2), KEEP, [(z0 / 2, s * 0.26), (z0 / 2, s * 0.26 + 0.26), (z1 / 2, s * 0.26 + 0.26), (z1 / 2, s * 0.26)])
    for z in rows:
        pen.tube([(math.cos(math.tau * s / 24) * 2.02, math.sin(math.tau * s / 24) * 2.02, z + 0.1) for s in range(25)], 0.03, STEEL, DARK, 4)
    for s in range(sides):
        a, b = math.tau * s / sides, math.tau * (s + 1) / sides
        pen.face(((math.cos(a) * 2.3, math.sin(a) * 2.3, 10.1), (math.cos(b) * 2.3, math.sin(b) * 2.3, 10.1), (0, 0, 11.6)), RUST)
        pen.face(((math.cos(b) * 2.3, math.sin(b) * 2.3, 10.1), (math.cos(a) * 2.3, math.sin(a) * 2.3, 10.1), (0, 0, 10.15)), RUST, grey(0.5))
    pen.tube([(0, 0, 7.0), (0, 0, 0)], 0.12, RUST, WHITE, 8)
    return pen
