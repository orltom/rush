"""Life in the canyon: ribbed cacti with arms, a camp of painted tents and a vulture."""
import math
import random

from solid import CLOTH, KEEP, LAMP, PLANKS, STEEL, Solid, grey


def ribbed(pen, line, radii, ribs, color):
    """A fluted stem along a line of points. The crests are pale with spines."""
    rows = []
    for index, (point, r) in enumerate(zip(line, radii)):
        ahead, behind = line[min(index + 1, len(line) - 1)], line[max(index - 1, 0)]
        along = [a - b for a, b in zip(ahead, behind)]
        size = math.sqrt(sum(c * c for c in along)) or 1.0
        along = [c / size for c in along]
        # Two directions across the stem that turn as little as possible.
        side = (1.0, 0.0, 0.0) if abs(along[0]) < 0.8 else (0.0, 0.0, 1.0)
        dot = sum(s * a for s, a in zip(side, along))
        side = [s - a * dot for s, a in zip(side, along)]
        size = math.sqrt(sum(c * c for c in side))
        side = [c / size for c in side]
        up = [along[1] * side[2] - along[2] * side[1], along[2] * side[0] - along[0] * side[2], along[0] * side[1] - along[1] * side[0]]
        row = []
        for k in range(ribs * 2):
            t = math.pi * k / ribs
            reach = r * (1.0 if k % 2 == 0 else 0.80)
            row.append(tuple(p + reach * (math.cos(t) * s + math.sin(t) * u) for p, s, u in zip(point, side, up)))
        rows.append(row)
    crest, groove = [c * 1.25 + 0.03 for c in color], [c * 0.62 for c in color]
    for last, row in zip(rows, rows[1:]):
        for k in range(ribs * 2):
            n = (k + 1) % (ribs * 2)
            pen.face((last[k], last[n], row[n], row[k]), CLOTH, color, KEEP, smooth=False)
    if Solid.coarse:
        return
    # Rows of spines catch the light along every crest.
    for last, row in zip(rows, rows[1:]):
        for k in range(0, ribs * 2, 2):
            a, b = last[k], row[k]
            for s in range(4):
                spot = [p + (q - p) * (s + 0.5) / 4 for p, q in zip(a, b)]
                w = 0.022
                pen.face(((spot[0] - w, spot[1] - w, spot[2] - w), (spot[0] + w, spot[1] + w, spot[2] - w), (spot[0] + w * 1.5, spot[1] - w * 1.5, spot[2] + w * 2)),
                         CLOTH, (0.42, 0.34, 0.20))
    del crest, groove


def cactus(seed, tall, arms):
    """A saguaro. Arms leave the stem sideways and then grow up."""
    rng = random.Random(seed)
    pen = Solid()
    green = (0.050, 0.082, 0.026)

    def dome(line, r, steps=4):
        """Close a stem with a round top."""
        x, y, z = line[-1]
        extra = [(x, y, z + r * math.sin(math.pi / 2 * i / steps)) for i in range(1, steps + 1)]
        return extra, [max(0.02, r * math.cos(math.pi / 2 * i / steps)) for i in range(1, steps + 1)]

    r = 0.17 + tall * 0.028
    line = [(rng.uniform(-0.03, 0.03) * i, rng.uniform(-0.03, 0.03) * i, -0.6 + (tall + 0.6) * i / 8) for i in range(9)]
    radii = [r * k for k in (0.78, 0.84, 0.93, 1.0, 1.04, 1.04, 1.0, 0.94, 0.86)]
    more, thin = dome(line, radii[-1])
    ribbed(pen, line + more, radii + thin, 13, green)
    turn = rng.uniform(0, math.tau)
    for arm in range(arms):
        turn += math.tau / arms + rng.uniform(-0.5, 0.5)
        at = tall * rng.uniform(0.32, 0.55)
        out, high, ra = r + rng.uniform(0.42, 0.7), tall * rng.uniform(0.22, 0.42), r * rng.uniform(0.62, 0.78)
        c, s = math.cos(turn), math.sin(turn)
        shape = [(r * 0.5, 0.0), (r + 0.12, 0.02)]
        bend = out - r - 0.1
        shape += [(r + 0.12 + bend * math.sin(t), 0.02 + bend * (1 - math.cos(t))) for t in (0.4, 0.8, 1.2, 1.57)]
        shape += [(out, bend + high * k) for k in (0.35, 0.7, 1.0)]
        path = [(c * x, s * x, at + z) for x, z in shape]
        sizes = [ra * k for k in (0.8, 0.84, 0.9, 0.96, 1.0, 1.0, 1.02, 1.0, 0.92)]
        more, thin = dome(path, sizes[-1], 3)
        ribbed(pen, path + more, sizes + thin, 10, green)
    return pen


def barrel(seed):
    """A group of low round cacti."""
    rng = random.Random(seed)
    pen = Solid()
    for index in range(4):
        x, y, r = rng.uniform(-0.8, 0.8), rng.uniform(-0.8, 0.8), rng.uniform(0.22, 0.46)
        steps = 7
        line = [(x, y, r * (1.0 - math.cos(math.pi * i / steps)) * 1.05 - 0.06) for i in range(steps + 1)]
        radii = [max(0.02, r * math.sin(math.pi * min(0.97, max(0.12, i / steps)))) for i in range(steps + 1)]
        ribbed(pen, line, radii, 14, (0.062, 0.090, 0.026))
        pen.tube([(x, y, r * 2.05), (x, y, r * 2.05 + 0.07)], 0.05, CLOTH, (0.75, 0.24, 0.10) if index % 2 else (0.80, 0.58, 0.12), 6)
    return pen


def tent(seed):
    """A tall tent of hides over crossing poles, with a painted band and an open door."""
    rng = random.Random(seed)
    pen = Solid()
    r, h, sides = 2.6, 5.4, 18
    hide = [c * rng.uniform(0.92, 1.06) for c in (0.50, 0.39, 0.26)]
    bands = [(0.0, 0.10, (0.40, 0.15, 0.08)), (0.10, 0.17, hide), (0.17, 0.21, (0.13, 0.17, 0.20)), (0.21, 0.62, hide),
             (0.62, 0.67, (0.42, 0.16, 0.08)), (0.67, 0.71, (0.78, 0.66, 0.46)), (0.71, 0.86, (0.30, 0.20, 0.13)), (0.86, 0.92, (0.12, 0.09, 0.07))]

    def spot(s, k):
        t = math.tau * s / sides - math.pi / 2
        # Between two poles the hide sags a little.
        reach = r * (1.0 - k) + 0.16
        reach *= 1.0 if s % 2 == 0 else 0.955
        return (math.cos(t) * reach, math.sin(t) * reach, h * k)
    for low, high, color in bands:
        rows = max(1, math.ceil((high - low) / 0.12))
        for i in range(rows):
            k0, k1 = low + (high - low) * i / rows, low + (high - low) * (i + 1) / rows
            for s in range(sides):
                if s in (17, 0) and k1 < 0.36:
                    # The door is a dark opening with its flap folded aside.
                    continue
                own = [c * (0.94 + 0.10 * ((s * 7 + i * 3) % 5) / 5) for c in color]
                pen.face((spot(s, k0), spot(s + 1, k0), spot(s + 1, k1), spot(s, k1)), CLOTH, own)
    pen.face([(x * 0.86, y * 0.86, z) for x, y, z in (spot(-1, 0.0), spot(1, 0.0), spot(1, 0.36), spot(-1, 0.36))], CLOTH, (0.035, 0.026, 0.02))
    a, b = spot(1, 0.0), spot(1, 0.36)
    pen.face((a, (a[0] + 0.75, a[1] - 0.35, 0.05), (b[0] + 0.1, b[1] - 0.1, b[2])), CLOTH, [c * 0.85 for c in hide])
    # Triangles run around the lower band.
    for s in range(1, 17):
        p, q, top = spot(s + 0.1, 0.22), spot(s + 0.9, 0.22), spot(s + 0.5, 0.30)
        pen.face([(x * 1.012, y * 1.012, z) for x, y, z in (p, q, top)], CLOTH, (0.44, 0.16, 0.08) if s % 2 else (0.12, 0.20, 0.24))
    for s in range(0, sides, 2):
        t = math.tau * s / sides - math.pi / 2
        c, n = math.cos(t), math.sin(t)
        pen.tube([(c * r * 0.10, n * r * 0.10, h * 0.90), (-c * 0.62, -n * 0.62, h * 1.17 + 0.25 * rng.random())], 0.035, PLANKS, grey(0.8), 5)
    return pen


def campfire():
    pen = Solid()
    for s in range(11):
        t = math.tau * s / 11
        x, y = math.cos(t) * 0.7, math.sin(t) * 0.7
        pen.box(x - 0.13, x + 0.13, y - 0.11, y + 0.11, -0.05, 0.16 + 0.06 * (s % 3), STEEL, grey(0.30 + 0.05 * (s % 4)))
    for s in range(6):
        t = math.tau * s / 6
        pen.tube([(math.cos(t) * 0.5, math.sin(t) * 0.5, 0.05), (0, 0, 0.72)], 0.05, PLANKS, grey(0.35), 5)
    for s in range(5):
        t = math.tau * s / 5
        c, n = math.cos(t), math.sin(t)
        pen.face(((-n * 0.16, c * 0.16, 0.1), (n * 0.16, -c * 0.16, 0.1), (c * 0.07, n * 0.07, 0.9 + 0.12 * (s % 3))), LAMP, (1.0, 0.36, 0.08))
    return pen


def vulture():
    """A soaring bird, nose towards -y. The shader moves the wings by their distance from x = 0."""
    pen = Solid()
    dark, pale = (0.045, 0.035, 0.032), (0.20, 0.175, 0.15)
    body = [(-0.42, 0.03, 0.02), (-0.34, 0.07, 0.03), (-0.18, 0.12, 0.0), (0.05, 0.15, -0.01), (0.28, 0.10, 0.0), (0.42, 0.05, 0.01)]
    rings = [[(math.cos(math.tau * s / 8) * r, y, z + math.sin(math.tau * s / 8) * r * 0.85) for s in range(8)] for y, r, z in body]
    for last, ring in zip(rings, rings[1:]):
        for s in range(8):
            n = (s + 1) % 8
            pen.face((last[s], last[n], ring[n], ring[s]), CLOTH, dark, smooth=True)
    pen.tube([(0, -0.40, 0.02), (0, -0.50, 0.03), (0, -0.56, 0.0)], 0.045, CLOTH, (0.55, 0.14, 0.09), 6)
    pen.tube([(0, -0.56, 0.0), (0, -0.62, -0.04)], 0.016, CLOTH, (0.8, 0.74, 0.6), 4)
    pen.face(((-0.07, 0.36, 0.01), (0.07, 0.36, 0.01), (0.19, 0.82, 0.0), (0, 0.88, 0.0), (-0.19, 0.82, 0.0)), CLOTH, dark)
    for way in (-1, 1):
        front = [(0.08, -0.20), (0.45, -0.32), (0.85, -0.26), (1.15, -0.14)]
        back = [(0.08, 0.26), (0.45, 0.24), (0.85, 0.20), (1.15, 0.18)]
        for i in range(3):
            (ax, ay), (bx, by) = front[i], front[i + 1]
            (cx, cy), (dx, dy) = back[i], back[i + 1]
            mid = 0.42
            am, bm = ay + (cy - ay) * mid, by + (dy - by) * mid
            for y0, y1, y2, y3, color in ((ay, by, bm, am, dark), (am, bm, dy, cy, pale)):
                pen.face([(way * ax, y0, 0.03), (way * bx, y1, 0.03), (way * bx, y2, 0.03), (way * ax, y3, 0.03)][::way], CLOTH, color)
        # The long feathers at the tip spread like fingers.
        for f in range(6):
            y = -0.13 + f * 0.055
            tip = (1.62 - 0.05 * abs(f - 1.5), -0.24 + f * 0.13)
            pen.face([(way * 1.14, y, 0.03), (way * 1.14, y + 0.05, 0.03), (way * tip[0], tip[1] + 0.03, 0.05), (way * (tip[0] - 0.05), tip[1] - 0.015, 0.05)][::-way],
                     CLOTH, dark)
    return pen
