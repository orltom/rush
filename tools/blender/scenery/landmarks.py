"""Town gates, a church and a lighthouse."""
import math

from houses import STONE, gable_roof, tiled_slope, window
import random
from solid import (ASHLAR, CLAY, GLASS, KEEP, LAMP, PLANKS, PLASTER, RUBBLE, SLATE, STEEL, WALL, WHITE,
                   Solid, grey)

DARK = (0.10, 0.09, 0.09)


def crown(pen, x0, x1, y0, y1, z, along_x=True):
    """Battlements on a corbelled ledge."""
    pen.box(x0 - 0.25, x1 + 0.25, y0 - 0.25, y1 + 0.25, z, z + 0.35, ASHLAR, STONE)
    length = x1 - x0 + 0.5
    for y in (y0 - 0.25, y1 - 0.15):
        count = max(2, round(length / 1.6))
        for index in range(count):
            a = x0 - 0.25 + length * (index + 0.18) / count
            pen.box(a, a + length / count * 0.62, y, y + 0.4, z + 0.35, z + 1.35, ASHLAR, STONE)
            pen.box(a - 0.05, a + length / count * 0.62 + 0.05, y - 0.05, y + 0.45, z + 1.35, z + 1.45, ASHLAR, grey(0.85))
    count = max(3, round(length / 0.8))
    for index in range(count):
        a = x0 + (x1 - x0) * (index + 0.5) / count
        for y, reach in ((y0 - 0.25, 0.27), (y1 - 0.02, 0.27)):
            pen.box(a - 0.12, a + 0.12, y, y + reach, z - 0.4, z, ASHLAR, grey(0.85))


def hipped(pen, x0, x1, y0, y1, z, rise, over=0.5, kind=CLAY):
    """Four slopes to one point, laid in narrowing courses."""
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    rx, ry = (x1 - x0) / 2 + over, (y1 - y0) / 2 + over
    rows = max(6, round(rise / 0.4))
    for r in range(rows):
        s, t = 1 - r / rows, 1 - (r + 1) / rows
        za, zb = z + rise * r / rows, z + rise * (r + 1) / rows
        lift = 0.05
        ring = lambda k, h: [(cx - rx * k, cy - ry * k, h), (cx + rx * k, cy - ry * k, h),
                             (cx + rx * k, cy + ry * k, h), (cx - rx * k, cy + ry * k, h)]
        low, top, foot = ring(s, za + lift), ring(t, zb), ring(s, za)
        for i in range(4):
            n = (i + 1) % 4
            w = 2 * (rx if i % 2 == 0 else ry)
            pen.face((low[i], low[n], top[n], top[i]), kind, WHITE, KEEP,
                     [(-w * s / 5.2, r * 0.4 / 2.6), (w * s / 5.2, r * 0.4 / 2.6), (w * t / 5.2, (r + 1) * 0.4 / 2.6),
                      (-w * t / 5.2, (r + 1) * 0.4 / 2.6)])
            pen.face((foot[i], foot[n], low[n], low[i]), kind, grey(0.7))
    corners = [(x0 - over, y0 - over), (x1 + over, y0 - over), (x1 + over, y1 + over), (x0 - over, y1 + over)]
    for x, y in corners:
        pen.tube([(x, y, z + 0.06), (cx, cy, z + rise + 0.06)], 0.10, kind, WHITE, 6)
    pen.face(((x0 - over, y1 + over, z), (x1 + over, y1 + over, z), (x1 + over, y0 - over, z), (x0 - over, y0 - over, z)),
             PLANKS, grey(0.6))


def tower(pen, x, y, s, h, kind=ASHLAR, slits=True):
    """A square tower with a battered foot. Returns nothing; its middle stands at x, y."""
    at = pen.move(x - s / 2, y - s / 2)
    for side in range(4):
        face = at.move(*((0, 0), (s, 0), (s, s), (0, s))[side], 0, side * math.pi / 2)
        holes = [(s / 2 - 0.22, s / 2 + 0.22, z, z + 1.5) for z in (h * 0.42, h * 0.70)] if slits else []
        face.wall(0, s, 0, h, holes, kind, STONE, KEEP, 1.4)
        for a, b, low, high in holes:
            for p in (((a, 0, low), (a, 0.5, low), (a, 0.5, high), (a, 0, high)),
                      ((b, 0.5, low), (b, 0, low), (b, 0, high), (b, 0.5, high)),
                      ((a, 0, low), (b, 0, low), (b, 0.5, low), (a, 0.5, low))):
                face.face(p, ASHLAR, grey(0.7))
            face.face(((a, 0.5, low), (b, 0.5, low), (b, 0.5, high), (a, 0.5, high)), LAMP, (0.9, 0.55, 0.25))
        face.face(((-0.35, -0.35, 0), (s + 0.35, -0.35, 0), (s, 0, 2.2), (0, 0, 2.2)), RUBBLE)
        face.box(-0.06, s + 0.06, -0.08, 0.02, h * 0.55, h * 0.55 + 0.22, ASHLAR, STONE, skip="b")


def gate(edge):
    """Two towers and an arched wall over the road. `edge` is the free width to each side."""
    pen = Solid()
    s, h, clear = 5.0, 15.0, 7.4
    for side in (-1, 1):
        x = side * (edge + s / 2 + 0.3)
        tower(pen, x, 0, s, h)
        crown(pen, x - s / 2, x + s / 2, -s / 2, s / 2, h)
        hipped(pen, x - s / 2 + 0.5, x + s / 2 - 0.5, -s / 2 + 0.5, s / 2 - 0.5, h + 0.4, 4.6, 0.3)
    inner, thick, top = edge + 0.3, 1.7, 11.6
    steps, rise = 20, 2.3
    arc = [(-inner + 2 * inner * i / steps, clear - rise + rise * math.sqrt(max(0, 1 - (2 * i / steps - 1) ** 2)))
           for i in range(steps + 1)]
    for (ax, az), (bx, bz) in zip(arc, arc[1:]):
        for y, order in ((-thick, 1), (thick, -1)):
            points = [(ax, y, az), (bx, y, bz), (bx, y, top), (ax, y, top)]
            pen.face(points[::order], ASHLAR, STONE)
            outer = [(ax * 1.0, y - 0.09 * order, az + 0.62), (bx * 1.0, y - 0.09 * order, bz + 0.62)]
            stone = [(ax, y - 0.09 * order, az), (bx, y - 0.09 * order, bz), outer[1], outer[0]]
            pen.face(stone[::order], ASHLAR, grey(1.08), KEEP, [(0, 0), (0.2, 0), (0.2, 0.25), (0, 0.25)][::order])
        pen.face(((ax, -thick - 0.09, az), (ax, thick + 0.09, az), (bx, thick + 0.09, bz), (bx, -thick - 0.09, bz)), ASHLAR,
                 grey(0.8))
    crown(pen, -inner + 0.2, inner - 0.2, -thick, thick, top)
    for y, turn in ((-thick - 0.05, 1), (thick + 0.05, -1)):
        for radius, shade in ((1.05, (0.35, 0.09, 0.08)), (0.8, (0.82, 0.66, 0.26))):
            y -= 0.03 * turn
            disc = [(math.cos(t) * radius, y, 9.75 + math.sin(t) * radius) for t in (math.tau * s / 20 for s in range(20))]
            pen.face(disc[::turn], STEEL, shade)
    for x in (-inner + 0.9, inner - 0.9):
        pen.box(x - 0.18, x + 0.18, -thick - 0.45, -thick - 0.1, 5.6, 6.2, LAMP, (1.0, 0.74, 0.42))
        pen.tube([(x, -thick, 6.5), (x, -thick - 0.28, 6.5), (x, -thick - 0.28, 6.2)], 0.03, STEEL, DARK, 5)
    return pen


def church(alpine=False):
    """A nave with buttresses and round-headed windows beside a bell tower with a clock."""
    pen = Solid()
    roof = SLATE if alpine else CLAY
    w, d, h, rise = 22.0, 11.0, 8.6, 5.2
    def round_window(face, x, z, ww, wh):
        steps, r = 10, ww / 2
        arc = [(x - r * math.cos(math.pi * i / steps), z + wh - r + r * math.sin(math.pi * i / steps)) for i in range(steps + 1)]
        for (ax, az), (bx, bz) in zip(arc, arc[1:]):
            face.face(((ax, 0, az), (bx, 0, bz), (bx, 0, z + wh), (ax, 0, z + wh)), PLASTER, WHITE, WALL)
            face.face(((ax, 0, az), (ax, 0.4, az), (bx, 0.4, bz), (bx, 0, bz)), PLASTER, grey(0.85), WALL)
            face.face(((ax, 0.4, z), (bx, 0.4, z), (bx, 0.4, bz), (ax, 0.4, az)), GLASS, (1.0, 0.75, 0.55), KEEP,
                      [(ax - x, 0), (bx - x, 0), (bx - x, bz - z), (ax - x, az - z)])
            k = 1.28
            face.face([(ax, -0.06, az), (bx, -0.06, bz), (x + (bx - x) * k, -0.06, z + wh - r + (bz - z - wh + r) * k),
                       (x + (ax - x) * k, -0.06, z + wh - r + (az - z - wh + r) * k)], ASHLAR, STONE)
        for a, b in ((x - r, 1), (x + r, -1)):
            points = [(a, 0, z), (a, 0.4, z), (a, 0.4, z + wh - r), (a, 0, z + wh - r)]
            face.face(points[::b], PLASTER, grey(0.85), WALL)
            face.box(min(a, a - b * 0.16), max(a, a - b * 0.16), -0.06, 0.02, z, z + wh - r, ASHLAR, STONE, skip="b")
        face.box(x - r - 0.3, x + r + 0.3, -0.18, 0.1, z - 0.14, z, ASHLAR, STONE, skip="b")
        face.box(x - 0.03, x + 0.03, 0.32, 0.38, z, z + wh, STEEL, DARK, skip="btu")
    spots = [3.2 + i * 3.9 for i in range(5)]
    pen.wall(0, w, 0, h, [(x - 0.65, x + 0.65, 2.6, 6.4) for x in spots])
    for x in spots:
        round_window(pen, x, 2.6, 1.3, 3.8)
    for i in range(6):
        x = 1.25 + i * 3.9
        pen.box(x - 0.4, x + 0.4, -0.9, 0.02, 0, 4.6, ASHLAR, STONE, skip="b")
        pen.face(((x - 0.4, -0.9, 4.6), (x + 0.4, -0.9, 4.6), (x + 0.4, 0, 6.2), (x - 0.4, 0, 6.2)), ASHLAR, grey(0.9))
    pen.box(-0.1, w + 0.1, -0.12, 0.02, 0, 0.9, RUBBLE, WHITE, skip="b")
    pen.box(-0.1, w + 0.1, -0.24, 0.02, h - 0.3, h, ASHLAR, STONE, skip="b")
    for side in (pen.move(w, 0, 0, math.pi / 2), pen.move(0, d, 0, -math.pi / 2)):
        side.wall(0, d, 0, h, [], step=1.8)
        for i in range(8):
            a, b = d * i / 8, d * (i + 1) / 8
            za, zb = (h + rise * (1 - abs(2 * v / d - 1)) for v in (a, b))
            side.face(((a, 0, h), (b, 0, h), (b, 0, zb), (a, 0, za)), PLASTER, WHITE, WALL)
    pen.move(w, d, 0, math.pi).wall(0, w, 0, h, [], step=3.5)
    gable_roof(pen, w, d, h, rise, roof)
    s, th = 6.2, 23.0
    at = pen.move(-s, 2.0)
    for side in range(4):
        face = at.move(*((0, 0), (s, 0), (s, s), (0, s))[side], 0, side * math.pi / 2)
        bell = (s / 2 - 0.9, s / 2 + 0.9, 17.2, 20.8)
        face.wall(0, s, 0, th, [bell], step=1.6)
        round_window(face, s / 2, 17.2, 1.8, 3.6)
        for z in (0.9, 8.0, 15.6, th - 0.35):
            face.box(-0.12, s + 0.12, -0.16, 0.02, z, z + 0.3, ASHLAR, STONE, skip="b")
        for z in range(1, 38):
            long = 0.75 if z % 2 else 0.45
            for a, b in ((-0.05, long), (s - long, s + 0.05)):
                if 0.4 + z * 0.58 < th - 0.6:
                    face.box(a, b, -0.05, 0.02, 0.62 + z * 0.58, 1.18 + z * 0.58, ASHLAR, STONE, skip="b")
        ring = lambda r, y: [(s / 2 + math.cos(t) * r, y, 13.4 + math.sin(t) * r) for t in (math.tau * k / 24 for k in range(24))]
        face.face(ring(1.45, -0.08), ASHLAR, grey(0.8))
        face.face(ring(1.25, -0.11), LAMP, (0.95, 0.90, 0.76))
        for k in range(12):
            t = math.tau * k / 12
            face.tube([(s / 2 + math.cos(t) * 0.95, -0.14, 13.4 + math.sin(t) * 0.95),
                       (s / 2 + math.cos(t) * 1.15, -0.14, 13.4 + math.sin(t) * 1.15)], 0.035, STEEL, DARK, 4)
        face.tube([(s / 2, -0.15, 13.4), (s / 2 + 0.35, -0.15, 14.0)], 0.05, STEEL, DARK, 4)
        face.tube([(s / 2, -0.15, 13.4), (s / 2 - 0.7, -0.15, 14.1)], 0.04, STEEL, DARK, 4)
    hipped(at, 0, s, 0, s, th, 13.0 if alpine else 7.0, 0.55, roof)
    peak = th + (13.0 if alpine else 7.0)
    at.tube([(s / 2, s / 2, peak), (s / 2, s / 2, peak + 2.4)], 0.06, STEEL, (0.8, 0.62, 0.25), 6)
    at.tube([(s / 2 - 0.55, s / 2, peak + 1.7), (s / 2 + 0.55, s / 2, peak + 1.7)], 0.06, STEEL, (0.8, 0.62, 0.25), 6)
    return pen


def lighthouse():
    """A round tower with painted bands, a gallery and a lantern room."""
    pen = Solid()
    sides = 28
    rings = [(0, 3.7), (1.2, 3.4), (1.2, 3.2)] + [(1.2 + i * 1.2, 3.2 - i * 0.075) for i in range(1, 15)]
    def lathe(rows, kind, shades, paint=KEEP):
        for index, ((z0, r0), (z1, r1)) in enumerate(zip(rows, rows[1:])):
            for s in range(sides):
                a, b = math.tau * s / sides, math.tau * (s + 1) / sides
                pen.face(((math.cos(a) * r0, math.sin(a) * r0, z0), (math.cos(b) * r0, math.sin(b) * r0, z0),
                          (math.cos(b) * r1, math.sin(b) * r1, z1), (math.cos(a) * r1, math.sin(a) * r1, z1)), kind,
                         shades(index), paint, [(s * 0.3, z0 / 2.6), ((s + 1) * 0.3, z0 / 2.6), ((s + 1) * 0.3, z1 / 2.6),
                                                (s * 0.3, z1 / 2.6)], True)
    red = (0.72, 0.13, 0.10)
    lathe(rings, PLASTER, lambda i: STONE if i < 2 else (red if ((i - 2) // 4) % 2 == 0 else WHITE))
    top, r = rings[-1]
    lathe([(top, r), (top + 0.1, r + 0.2), (top + 0.5, r + 0.95), (top + 0.7, r + 0.95), (top + 0.7, 1.6)], ASHLAR,
          lambda i: STONE)
    z = top + 0.7
    for s in range(sides):
        a = math.tau * s / sides
        x, y = math.cos(a) * (r + 0.85), math.sin(a) * (r + 0.85)
        pen.tube([(x, y, z), (x, y, z + 1.05)], 0.022, STEEL, DARK, 4)
    for level in (0.55, 1.05):
        pen.tube([(math.cos(a) * (r + 0.85), math.sin(a) * (r + 0.85), z + level) for a in
                  (math.tau * s / sides for s in range(sides + 1))], 0.028, STEEL, DARK, 4)
    lathe([(z, 1.6), (z + 0.8, 1.6)], PLASTER, lambda i: red)
    lathe([(z + 0.8, 1.35), (z + 2.9, 1.35)], LAMP, lambda i: (1.0, 0.86, 0.58))
    for s in range(10):
        a = math.tau * s / 10
        pen.tube([(math.cos(a) * 1.55, math.sin(a) * 1.55, z + 0.8), (math.cos(a) * 1.55, math.sin(a) * 1.55, z + 2.9)], 0.04,
                 STEEL, DARK, 4)
    lathe([(z + 2.9, 1.95), (z + 3.1, 1.95), (z + 3.9, 1.1), (z + 4.4, 0.35), (z + 4.7, 0.05)], STEEL,
          lambda i: (0.55, 0.11, 0.09))
    pen.tube([(0, 0, z + 4.6), (0, 0, z + 6.4)], 0.035, STEEL, DARK, 4)
    return pen
