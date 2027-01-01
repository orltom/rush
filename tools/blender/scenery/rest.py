"""What a rest stop needs: a canopy over the pumps, a shop, parked trucks and signs."""
import math

from forms import round_wall
from solid import (GLASS, KEEP, LAMP, PLASTER, POSTER, STEEL, WALL, WHITE, Solid, grey)

RED, CREAM, DARK = (0.62, 0.075, 0.045), (0.86, 0.82, 0.74), grey(0.16)


def slab(pen, x0, x1, y0, y1, z0, z1, r, kind, shade, sides=5):
    """A flat box with round corners."""
    ring = []
    for cx, cy, start in ((x1 - r, y1 - r, 0), (x0 + r, y1 - r, 1), (x0 + r, y0 + r, 2), (x1 - r, y0 + r, 3)):
        for i in range(sides + 1):
            t = math.pi / 2 * (start + i / sides)
            ring.append((cx + math.cos(t) * r, cy + math.sin(t) * r))
    for (ax, ay), (bx, by) in zip(ring, ring[1:] + ring[:1]):
        pen.face(((ax, ay, z0), (bx, by, z0), (bx, by, z1), (ax, ay, z1)), kind, shade)
    pen.face([(x, y, z1) for x, y in ring], kind, shade)
    pen.face([(x, y, z0) for x, y in ring[::-1]], kind, shade)


def pump(pen):
    slab(pen, -0.75, 0.75, -0.45, 0.45, 0.0, 0.16, 0.2, PLASTER, grey(0.75))
    slab(pen, -0.42, 0.42, -0.24, 0.24, 0.16, 1.95, 0.08, STEEL, CREAM)
    for y, way in ((-0.245, 1), (0.245, -1)):
        def plate(x0, x1, z0, z1, kind, shade):
            points = [(x0, y - way * 0.004, z0), (x1, y - way * 0.004, z0), (x1, y - way * 0.004, z1), (x0, y - way * 0.004, z1)]
            pen.face(points[::way], kind, shade)
        plate(-0.36, 0.36, 1.62, 1.88, STEEL, RED)
        plate(-0.28, 0.28, 1.22, 1.52, LAMP, (0.55, 0.85, 1.0))
        plate(-0.36, 0.36, 0.25, 0.62, STEEL, RED)
    for side in (-1, 1):
        hose = [(side * 0.43, 0, 1.35), (side * 0.62, 0, 1.0), (side * 0.60, 0, 0.45), (side * 0.50, 0, 0.55), (side * 0.47, 0, 1.0)]
        pen.tube(hose, 0.022, STEEL, grey(0.05), 6)
        pen.box(side * 0.45 - 0.05, side * 0.45 + 0.05, -0.06, 0.06, 0.95, 1.22, STEEL, grey(0.08))


def canopy():
    """Roof over the lane. Its front stands on the island, the lane runs from y = 0 to 5."""
    pen = Solid()
    z0, z1 = 5.0, 5.75
    slab(pen, -11.0, 11.0, -2.6, 8.6, z0, z1, 1.0, STEEL, CREAM)
    # A lit band runs around the edge.
    slab(pen, -11.06, 11.06, -2.66, 8.66, z0 + 0.16, z0 + 0.36, 1.05, STEEL, RED)
    slab(pen, -11.08, 11.08, -2.68, 8.68, z0 + 0.40, z0 + 0.47, 1.06, LAMP, (1.0, 0.62, 0.34))
    for x in (-7.5, 0.0, 7.5):
        for y in (-1.4, 6.6):
            round_wall(pen.move(x, y), 0.17, 0.0, z0, STEEL, grey(0.78), KEEP, 14)
            round_wall(pen.move(x, y), 0.30, 0.0, 0.5, PLASTER, grey(0.6), KEEP, 14, 0.24)
        for y in (0.6, 2.5, 4.6):
            pen.box(x - 0.75, x + 0.75, y - 0.2, y + 0.2, z0 - 0.05, z0 + 0.01, STEEL, grey(0.3), skip="ut")
            pen.face(((x - 0.7, y - 0.16, z0 - 0.052), (x - 0.7, y + 0.16, z0 - 0.052), (x + 0.7, y + 0.16, z0 - 0.052),
                      (x + 0.7, y - 0.16, z0 - 0.052)), LAMP, (1.0, 0.95, 0.86))
    for x in (-3.75, 3.75):
        for y in (-1.4, 6.6):
            pump(pen.move(x, y))
    return pen


def shop():
    """A flat shop with a glass front, a deep roof edge and a lit band above the panes."""
    pen = Solid()
    w, d, h = 16.0, 8.0, 4.1
    panes = [(0.5 + i * 1.7, 2.05 + i * 1.7, 0.45, 2.9) for i in range(9) if i != 5]
    way_in = (9.0, 10.6, 0.0, 2.9)
    pen.wall(0, w, 0, h, [*panes, way_in], PLASTER, WHITE, WALL)
    for a, b, low, high in [*panes, way_in]:
        pen.face(((a, 0.08, low), (b, 0.08, low), (b, 0.08, high), (a, 0.08, high)), GLASS, WHITE, KEEP,
                 [(0.4, 0.2), (0.6 + b - a, 0.2), (0.6 + b - a, 1.9), (0.4, 1.9)])
        for x in (a, (a + b) / 2, b):
            pen.box(x - 0.03, x + 0.03, -0.02, 0.1, low, high, STEEL, DARK, skip="btu")
        for z in (low, high - 0.06):
            pen.box(a, b, -0.02, 0.1, z, z + 0.06, STEEL, DARK, skip="b")
    for side in (pen.move(w, 0, 0, math.pi / 2), pen.move(0, d, 0, -math.pi / 2)):
        side.wall(0, d, 0, h, [], PLASTER, WHITE, WALL, 1.4)
    pen.move(w, d, 0, math.pi).wall(0, w, 0, h, [], PLASTER, WHITE, WALL, 3.0)
    slab(pen, -0.5, w + 0.5, -1.9, d + 0.4, h, h + 0.55, 0.5, STEEL, RED)
    slab(pen, -0.53, w + 0.53, -1.93, d + 0.43, h + 0.20, h + 0.28, 0.52, LAMP, (1.0, 0.62, 0.34))
    for x in (0.4, 5.4, 10.6, 15.6):
        round_wall(pen.move(x, -1.5), 0.07, 0.0, h, STEEL, grey(0.75), KEEP, 10)
    # Crates and machines beside the door.
    slab(pen, 11.0, 12.0, -0.85, -0.05, 0.0, 1.95, 0.06, STEEL, RED)
    pen.face(((11.12, -0.856, 0.7), (11.88, -0.856, 0.7), (11.88, -0.856, 1.8), (11.12, -0.856, 1.8)), LAMP, (0.62, 0.85, 1.0))
    slab(pen, 12.3, 14.4, -0.8, -0.05, 0.0, 1.05, 0.05, STEEL, grey(0.8))
    for i, (x, y) in enumerate(((3.0, 5.6), (6.2, 4.8), (12.5, 5.2))):
        pen.box(x, x + 1.5, y, y + 1.2, h + 0.55, h + 1.4, STEEL, grey(0.55 + 0.06 * i))
        round_wall(pen.move(x + 0.75, y + 0.6), 0.42, h + 1.4, h + 1.46, STEEL, grey(0.2), KEEP, 14)
    return pen


def wheel(pen, x, y, z, r, wide):
    """A tyre with a pale rim. The axle runs along y."""
    sides = 16
    ring = [(math.cos(math.tau * s / sides), math.sin(math.tau * s / sides)) for s in range(sides)]
    for (ax, az), (bx, bz) in zip(ring, ring[1:] + ring[:1]):
        pen.face(((x + ax * r, y - wide, z + az * r), (x + bx * r, y - wide, z + bz * r), (x + bx * r, y + wide, z + bz * r),
                  (x + ax * r, y + wide, z + az * r)), STEEL, grey(0.04), smooth=True)
        for way in (-1, 1):
            for k0, k1, shade in ((1.0, 0.62, grey(0.05)), (0.62, 0.0, grey(0.55))):
                pen.face(((x + ax * r * k0, y + way * wide, z + az * r * k0), (x + bx * r * k0, y + way * wide, z + bz * r * k0),
                          (x + bx * r * k1, y + way * wide * (0.9 if k1 == 0 else 1), z + bz * r * k1),
                          (x + ax * r * k1, y + way * wide * (0.9 if k1 == 0 else 1), z + az * r * k1))[::-way], STEEL, shade)


def truck(paint, box):
    """A parked lorry, its nose towards -x."""
    pen = Solid()
    half = 1.24
    # Cab: a side outline drawn out to its width.
    line = [(-6.1, 0.55), (-6.15, 1.5), (-5.95, 2.0), (-5.55, 3.05), (-5.2, 3.2), (-4.1, 3.2), (-4.1, 0.55)]
    for (ax, az), (bx, bz) in zip(line, line[1:] + line[:1]):
        glass = (ax, az) == (-5.95, 2.0)
        pen.face(((ax, -half, az), (ax, half, az), (bx, half, bz), (bx, -half, bz)), GLASS if glass else STEEL,
                 WHITE if glass else paint, KEEP, [(0.4, 0.2), (2.6, 0.2), (2.6, 1.0), (0.4, 1.0)])
    for way in (-1, 1):
        pen.face([(x, way * half, z) for x, z in line][::-way], STEEL, paint)
        side = [(-5.75, 2.02), (-5.42, 2.9), (-4.6, 2.9), (-4.6, 2.02)]
        pen.face([(x, way * (half + 0.006), z) for x, z in side][::-way], GLASS, WHITE, KEEP, [(0.4, 0.2), (0.5, 1), (1.4, 1), (1.4, 0.2)])
        pen.box(-5.95, -5.85, way * 1.32 - 0.1, way * 1.32 + 0.1, 1.95, 2.55, STEEL, DARK)
        pen.face([(-6.16, way * 0.95 - 0.2, 0.95), (-6.16, way * 0.95 - 0.2, 1.15), (-6.16, way * 0.95 + 0.2, 1.15), (-6.16, way * 0.95 + 0.2, 0.95)],
                 LAMP, (1.0, 0.94, 0.8))
        pen.box(6.12, 6.16, way * 0.95 - 0.22, way * 0.95 + 0.22, 0.85, 1.0, LAMP, (0.9, 0.05, 0.03))
        for x in (-5.1, 3.3, 4.6):
            wheel(pen, x, way * 1.02, 0.5, 0.5, 0.17)
        pen.box(-3.0, 2.2, way * 1.15 - 0.03, way * 1.15 + 0.03, 0.45, 0.95, STEEL, grey(0.3))
    for i in range(5):
        pen.box(-6.19, -6.12, -0.8, 0.8, 1.02 + i * 0.13, 1.09 + i * 0.13, STEEL, grey(0.12))
    pen.box(-4.3, 6.0, -0.45, 0.45, 0.62, 0.95, STEEL, grey(0.1))
    pen.box(-3.85, 6.12, -half - 0.03, half + 0.03, 1.02, 3.75, STEEL, box)
    for i in range(22):
        x = -3.75 + i * 0.45
        for way in (-1, 1):
            pen.box(x, x + 0.06, way * (half + 0.05) - 0.025, way * (half + 0.05) + 0.025, 1.08, 3.7, STEEL, [c * 0.9 for c in box])
    pen.box(6.12, 6.15, -0.02, 0.02, 1.05, 3.7, STEEL, DARK)
    return pen


def flat_text(pen, bars, x, z, scale, y, kind, shade):
    for x0, z0, x1, z1 in bars:
        pen.face(((x + x0 * scale, y, z + z0 * scale), (x + x1 * scale, y, z + z0 * scale), (x + x1 * scale, y, z + z1 * scale),
                  (x + x0 * scale, y, z + z1 * scale)), kind, shade)


def stop_sign():
    """A blue board with a P, a petrol pump and an arrow. It looks towards -y."""
    pen = Solid()
    blue, white = (0.004, 0.045, 0.20), (0.92, 0.94, 0.96)
    for x in (-1.3, 1.3):
        pen.box(x - 0.06, x + 0.06, 0.05, 0.17, -6.0, 5.2, STEEL, grey(0.55))
    pen.box(-2.05, 2.05, -0.02, 0.05, 2.35, 5.45, STEEL, white)
    pen.box(-1.97, 1.97, -0.03, 0.0, 2.43, 5.37, STEEL, blue)
    y = -0.036
    flat_text(pen, [(0, 0, 0.28, 2), (0.28, 1.74, 0.9, 2), (0.28, 0.9, 0.9, 1.16), (0.9, 0.98, 1.16, 1.92)], -1.65, 3.0, 1.0, y, STEEL, white)
    flat_text(pen, [(0, 0, 0.9, 0.16), (0.08, 0.16, 0.82, 1.1), (0.08, 1.75, 0.82, 1.95), (0.08, 1.1, 0.2, 1.75), (0.70, 1.1, 0.82, 1.75),
                    (0.82, 0.5, 1.05, 0.62), (1.05, 0.5, 1.17, 1.5), (0.95, 1.4, 1.05, 1.7)], 0.25, 3.0, 1.0, y, STEEL, white)
    return pen


def chevron():
    """A yellow warning board with black arrows to the left, for a road that gets narrower."""
    pen = Solid()
    pen.box(-0.04, 0.04, 0.03, 0.11, -2.0, 1.7, STEEL, grey(0.5))
    pen.box(-0.62, 0.62, -0.02, 0.03, 0.75, 1.75, STEEL, (0.86, 0.60, 0.05))
    for x in (-0.42, 0.10):
        for way in (-1, 1):
            points = [(x, 1.25), (x + 0.36, 1.25 + way * 0.46), (x + 0.62 - 0.12, 1.25 + way * 0.46), (x + 0.20, 1.25)]
            pen.face([(px, -0.026, pz) for px, pz in points][::way], STEEL, grey(0.02))
    return pen
