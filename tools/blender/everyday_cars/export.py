"""The two everyday cars on the road: a boxy estate and a delivery van, with their looks.

Usage: export.py <target folder>

The hull is what three outlines have in common: the side, the front and the plan. Glass,
lamps, seams and trim are drawn on the same outlines and projected from the side, the front
and the back. All shapes, names and drawings are our own."""
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector
from PIL import Image, ImageDraw, ImageFilter, ImageFont

AXLES = (-1.31, 1.33)
WHEEL = 0.345
SIZE = 2048
PX = SIZE / 4.4
DRAW = 2  # Drawn larger and scaled down.
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

# Outlines in metres. Side: along the car and height. Front: half width and height.
ESTATE = dict(
    side=[(-1.98, .27), (-2.10, .34), (-2.13, .46), (-2.13, .63), (-2.09, .84), (-2.02, .91), (-1.90, .95), (-1.45, 1.005),
          (-.98, 1.04), (-.90, 1.055), (-.34, 1.52), (-.24, 1.575), (-.10, 1.60), (.5, 1.625), (1.3, 1.61), (1.66, 1.585), (1.78, 1.55),
          (1.84, 1.48), (2.02, 1.02), (2.05, .96), (2.09, .90), (2.13, .62), (2.13, .46), (2.10, .34), (2.0, .27)],
    front=[(.86, .27), (.93, .34), (.965, .50), (.975, .70), (.985, .84), (.97, .93), (.945, 1.0), (.77, 1.545), (.73, 1.60), (.62, 1.635), (0, 1.645)],
    plan=[(-2.16, .0), (-2.15, .45), (-2.10, .74), (-1.99, .90), (-1.80, .965), (-1.3, 1.0), (1.4, 1.0), (1.85, .965), (2.03, .90), (2.11, .78), (2.145, .5), (2.15, .0)],
)
VAN = dict(
    side=[(-1.98, .27), (-2.10, .34), (-2.13, .48), (-2.13, .72), (-2.09, .92), (-2.00, 1.01), (-1.84, 1.08), (-1.52, 1.16), (-1.44, 1.185),
          (-.93, 1.80), (-.80, 1.89), (-.60, 1.94), (.0, 1.985), (1.6, 1.985), (1.93, 1.96), (2.02, 1.90), (2.06, 1.78), (2.12, 1.1),
          (2.135, .62), (2.13, .46), (2.10, .34), (2.0, .27)],
    front=[(.88, .27), (.95, .36), (.975, .55), (.985, .90), (.98, 1.12), (.965, 1.2), (.90, 1.86), (.865, 1.94), (.78, 1.985), (.5, 2.0), (0, 2.005)],
    plan=[(-2.16, .0), (-2.14, .48), (-2.07, .76), (-1.94, .91), (-1.72, .975), (-1.3, 1.0), (1.6, 1.0), (1.98, .985), (2.09, .95), (2.13, .86), (2.145, .6), (2.15, .0)],
)


def prism(name, points, axis):
    """An outline drawn out along one axis, in vehicle coordinates x, up, back."""
    reach = 3.0
    rows = []
    for way in (-reach, reach):
        for a, b in points:
            rows.append({"x": (way, b, a), "z": (a, b, way), "y": (a, way, b)}[axis])
    count = len(points)
    faces = [tuple(range(count)), tuple(range(2 * count - 1, count - 1, -1))]
    faces += [(i, i + count, (i + 1) % count + count, (i + 1) % count) for i in range(count)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x, -z, y) for x, y, z in rows], [], faces)
    mesh.validate()
    item = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(item)
    bpy.context.view_layer.objects.active = item
    bpy.ops.object.select_all(action="DESELECT")
    item.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    return item


def combine(item, other, how):
    mod = item.modifiers.new("b", "BOOLEAN")
    mod.operation, mod.object, mod.solver = how, other, "EXACT"
    bpy.context.view_layer.objects.active = item
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(other, do_unlink=True)


def mirrored(half):
    return half + [(-x, y) for x, y in reversed(half) if x > 0]


def hull(shape):
    item = prism("Hull", shape["side"], "x")
    combine(item, prism("Front", mirrored(shape["front"]), "z"), "INTERSECT")
    plan = [(w, z) for z, w in shape["plan"]]
    combine(item, prism("Plan", plan + [(-w, z) for w, z in reversed(plan) if w > 0], "y"), "INTERSECT")
    bevel = item.modifiers.new("v", "BEVEL")
    bevel.width, bevel.segments, bevel.limit_method, bevel.angle_limit = 0.028, 3, "ANGLE", math.radians(24)
    bevel.use_clamp_overlap = True
    bpy.ops.object.modifier_apply(modifier=bevel.name)
    for z in AXLES:
        for side in (-1, 1):
            bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=0.408, depth=1.0, location=(side * 1.04, -z, WHEEL), rotation=(0, math.pi / 2, 0))
            combine(item, bpy.context.active_object, "DIFFERENCE")
    return item


class Kit:
    """Extra parts as plain triangles with a place in the atlas where their colour is."""

    def __init__(self):
        self.verts, self.faces, self.uvs, self.smooth = [], [], [], []

    def face(self, points, swatch, smooth=False):
        first = len(self.verts)
        self.verts += [tuple(p) for p in points]
        self.faces.append(tuple(range(first, first + len(points))))
        self.uvs.append(swatch)
        self.smooth.append(smooth)

    def box(self, lo, hi, swatch, slant=0.0):
        """`slant` moves the top back."""
        (x0, y0, z0), (x1, y1, z1) = lo, hi
        c = [(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1), (x0, y1, z0 + slant), (x1, y1, z0 + slant), (x1, y1, z1 + slant), (x0, y1, z1 + slant)]
        for f in ((0, 1, 2, 3), (7, 6, 5, 4), (4, 5, 1, 0), (6, 7, 3, 2), (5, 6, 2, 1), (7, 4, 0, 3)):
            self.face([c[i] for i in f], swatch)

    def pillow(self, lo, hi, swatch, r=0.35, steps=5):
        """A box with soft corners: a superellipse in every section."""
        middle = [(a + b) / 2 for a, b in zip(lo, hi)]
        half = [(b - a) / 2 for a, b in zip(lo, hi)]
        def bend(v):
            return math.copysign(abs(v) ** r, v)
        rings = []
        for i in range(steps * 2 + 1):
            t = math.pi * (i / (steps * 2) - 0.5)
            ring = []
            for k in range(steps * 4):
                a = math.tau * (k + 0.5) / (steps * 4)
                ring.append((middle[0] + half[0] * bend(math.cos(t)) * bend(math.cos(a)), middle[1] + half[1] * bend(math.sin(t)),
                             middle[2] + half[2] * bend(math.cos(t)) * bend(math.sin(a))))
            rings.append(ring)
        for a, b in zip(rings, rings[1:]):
            for k in range(len(a)):
                n = (k + 1) % len(a)
                self.face((a[k], b[k], b[n], a[n]), swatch, True)

    def tube(self, points, r, swatch, sides=8):
        rings = []
        for i, p in enumerate(points):
            along = Vector(points[min(i + 1, len(points) - 1)]) - Vector(points[max(i - 1, 0)])
            turn = along.normalized().to_track_quat("Z", "Y").to_matrix()
            rings.append([Vector(p) + turn @ Vector((math.cos(math.tau * k / sides) * r, math.sin(math.tau * k / sides) * r, 0)) for k in range(sides)])
        for a, b in zip(rings, rings[1:]):
            for k in range(sides):
                n = (k + 1) % sides
                self.face((a[k], a[n], b[n], b[k]), swatch, True)
        self.face(rings[0][::-1], swatch)
        self.face(rings[-1], swatch)

    def arch(self, z, r0, r1, x, out, swatch):
        """The flared lip around a wheel, on both sides of the car."""
        steps = 22
        for side in (-1, 1):
            rows = []
            for i in range(steps + 1):
                t = math.radians(-14 + 208 * i / steps)
                c, s = math.cos(t), math.sin(t)
                rows.append([(side * (x - 0.03), WHEEL + s * r0, z + c * r0), (side * (x + out), WHEEL + s * r0, z + c * r0),
                             (side * (x + out), WHEEL + s * (r0 + r1) / 2, z + c * (r0 + r1) / 2), (side * (x - 0.02), WHEEL + s * r1, z + c * r1)])
            for a, b in zip(rows, rows[1:]):
                for k in range(3):
                    quad = (a[k], a[k + 1], b[k + 1], b[k])
                    self.face(quad if side > 0 else quad[::-1], swatch, True)

    def mesh(self, name):
        data = bpy.data.meshes.new(name)
        data.from_pydata([(x, -z, y) for x, y, z in self.verts], [], self.faces)
        layer = data.uv_layers.new(name="UVMap")
        for poly, uv in zip(data.polygons, self.uvs):
            poly.use_smooth = self.smooth[poly.index]
            for loop in poly.loop_indices:
                layer.data[loop].uv = uv
        data.validate()
        item = bpy.data.objects.new(name, data)
        bpy.context.scene.collection.objects.link(item)
        bpy.context.view_layer.objects.active = item
        bpy.ops.object.select_all(action="DESELECT")
        item.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.remove_doubles(threshold=0.0005)
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.object.mode_set(mode="OBJECT")
        return item


# The atlas: the side on top, below it the front, the back and a row of plain swatches.
# A swatch is colour, share of paint, roughness, glass, glow and metal.
SWATCHES = dict(paint=((255, 255, 255), 1, .25, 0, 0, .3), rubber=((16, 17, 19), 0, .8, 0, 0, 0), trim=((30, 32, 35), 0, .55, 0, 0, 0),
                chrome=((188, 192, 198), 0, .2, 0, 0, .9), red=((200, 14, 8), 0, .2, .3, 1, 0), white=((245, 244, 236), 0, .2, .3, .5, 0),
                amber=((255, 128, 10), 0, .2, .3, .6, 0), glass=((10, 14, 18), 0, .05, 1, 0, 0), box=((44, 47, 52), 0, .35, 0, 0, .1),
                alu=((150, 154, 160), 0, .4, 0, 0, .7), wood=((168, 96, 44), 0, .4, 0, 0, 0), yellow=((222, 158, 20), 0, .4, 0, 0, 0))
NAMES = list(SWATCHES)


def swatch(name):
    i = NAMES.index(name)
    return ((i + 0.5) / 16, 1.0 - (SIZE - 32) / SIZE)


class Sheet:
    """Drawing in metres on one of the three views."""

    def __init__(self, height):
        big = SIZE * DRAW
        self.h = height
        self.look = Image.new("RGB", (big, big), (255, 255, 255))
        self.paint = Image.new("L", (big, big), 255)
        self.maps = {k: Image.new("L", (big, big), v) for k, v in dict(rough=64, glass=0, glow=0, metal=76).items()}
        for i, name in enumerate(NAMES):
            box = (i * big // 16, big - 64 * DRAW, (i + 1) * big // 16, big)
            self._fill(lambda d, v: d.rectangle(box, fill=v), SWATCHES[name])

    def _fill(self, draw, kind):
        color, paint, rough, glass, glow, metal = kind
        draw(ImageDraw.Draw(self.look), tuple(color))
        draw(ImageDraw.Draw(self.paint), int(paint * 255))
        for key, value in (("rough", rough), ("glass", glass), ("glow", glow), ("metal", metal)):
            draw(ImageDraw.Draw(self.maps[key]), int(value * 255))

    def at(self, view, a, y):
        """Pixel of a point. Side: a is the place along the car. Ends: a is x."""
        if view == "side":
            return ((a + 2.2) * PX * DRAW, (2.1 - y) * PX * DRAW)
        left = 1.1 if view == "front" else 3.3
        return ((a + left) * PX * DRAW, (2.1 + 2.1 - y) * PX * DRAW)

    def poly(self, view, points, kind, both=False):
        kind = SWATCHES[kind] if isinstance(kind, str) else kind
        for way in ((1, -1) if both else (1,)):
            dots = [self.at(view, a * way, y) for a, y in points]
            self._fill(lambda d, v: d.polygon(dots, fill=v), kind)

    def soft(self, points, r=0.05, steps=6):
        """Round the corners of an outline."""
        out = []
        for i, p in enumerate(points):
            p, a, b = Vector(p), Vector(points[i - 1]), Vector(points[(i + 1) % len(points)])
            ra = min(r, (a - p).length * 0.45)
            rb = min(r, (b - p).length * 0.45)
            start, end = p + (a - p).normalized() * ra, p + (b - p).normalized() * rb
            for k in range(steps + 1):
                t = k / steps
                q = start * (1 - t) ** 2 + p * 2 * t * (1 - t) + end * t * t
                out.append((q.x, q.y))
        return out

    def line(self, view, points, width, shade, both=False, closed=False):
        """A seam: dark in the paint, and nothing else changes."""
        for way in ((1, -1) if both else (1,)):
            dots = [self.at(view, a * way, y) for a, y in points]
            if closed:
                dots.append(dots[0])
            ImageDraw.Draw(self.look).line(dots, fill=(shade,) * 3, width=max(1, round(width * PX * DRAW)), joint="curve")

    def text(self, view, words, a, y, size, color, paint=0):
        font = ImageFont.truetype(FONT, round(size * PX * DRAW))
        x, top = self.at(view, a, y)
        ImageDraw.Draw(self.look).text((x, top), words, font=font, fill=color, anchor="mm")
        ImageDraw.Draw(self.paint).text((x, top), words, font=font, fill=int(paint * 255), anchor="mm")

    def window(self, view, points, both=False, r=0.05):
        """Glass in a black frame, with a hint of the room behind it."""
        points = self.soft(points, r)
        middle = Vector((sum(a for a, _ in points) / len(points), sum(y for _, y in points) / len(points)))
        def grown(by):
            return [tuple(Vector(p) + (Vector(p) - middle).normalized() * by) for p in points]
        self.poly(view, grown(0.026), ((12, 13, 15), 0, .5, 0, 0, 0), both)
        self.poly(view, points, "glass", both)

    def save(self, folder, name):
        small = lambda image: image.resize((SIZE, SIZE), Image.LANCZOS)
        look = small(self.look)
        look.putalpha(small(self.paint))
        look.save(folder / f"{name}_look.png", optimize=True)
        Image.merge("RGBA", [small(self.maps[k]) for k in ("rough", "glass", "glow", "metal")]).save(folder / f"{name}_kind.png", optimize=True)


def plate(sheet, view, y, words, wide=0.26):
    sheet.poly(view, sheet.soft([(-wide - .012, y - .067), (wide + .012, y - .067), (wide + .012, y + .067), (-wide - .012, y + .067)], .015), "trim")
    sheet.poly(view, sheet.soft([(-wide, y - .055), (wide, y - .055), (wide, y + .055), (-wide, y + .055)], .012), ((232, 232, 224), 0, .4, 0, 0, 0))
    sheet.text(view, words, 0.0, y, 0.085, (20, 24, 34))


def room(sheet, view, spots, y, both=False):
    """Headrests and seats as dark shapes in the glass."""
    for a, size in spots:
        sheet.poly(view, sheet.soft([(a - .10 * size, y - .15), (a + .10 * size, y - .15), (a + .085 * size, y + .08), (a - .085 * size, y + .08)], .05), ((3, 4, 5), 0, .5, .35, 0, 0), both)


def draw_estate(folder):
    s = Sheet(1.65)
    grey = ((34, 36, 39), 0, .7, 0, 0, 0)
    # Dark lower flank and wheel surrounds, as on a car made for bad roads.
    s.poly("side", [(-2.2, .2), (2.2, .2), (2.2, .46), (-2.2, .46)], grey)
    for z in AXLES:
        ring = [(z + math.cos(t) * .50, WHEEL + math.sin(t) * .50) for t in np.linspace(-.3, math.pi + .3, 40)]
        s.poly("side", ring, grey)
    s.line("side", [(-2.1, .66), (2.1, .66)], .035, 40)
    s.poly("side", [(-.92, .645), (.93, .645), (.93, .685), (-.92, .685)], "trim")
    # Glass: front door, rear door, luggage bay.
    s.window("side", [(-.74, 1.07), (-.27, 1.475), (.09, 1.50), (.09, 1.07)], r=.035)
    s.window("side", [(.19, 1.07), (.19, 1.50), (.86, 1.50), (.94, 1.07)], r=.035)
    s.window("side", [(1.05, 1.07), (.97, 1.495), (1.60, 1.47), (1.79, 1.07)], r=.05)
    room(s, "side", [(.0, .9), (.78, .9)], 1.24)
    s.line("side", [(-.80, 1.03), (1.88, 1.03)], .012, 120)
    for door in ([(-.86, 1.035), (-.88, .70), (-.80, .36), (.14, .36), (.14, 1.53)], [(.14, .36), (.72, .36), (.86, .62), (1.0, .88), (1.0, 1.53)]):
        s.line("side", s.soft(door + [], .08)[7:-7], .010, 28)
    s.line("side", [(.14, .36), (.14, 1.53)], .010, 28)
    s.line("side", [(-.88, 1.0), (-.95, .96), (-1.9, .86)], .008, 60)
    s.line("side", [(-1.0, .48), (-.93, 1.02)], .008, 50)
    for z in (.0, .86):
        s.poly("side", s.soft([(z - .11, .875), (z + .07, .875), (z + .07, .915), (z - .11, .915)], .018), "trim")
        s.poly("side", s.soft([(z - .10, .888), (z + .06, .888), (z + .06, .908), (z - .10, .908)], .01), "chrome")
    s.poly("side", s.soft([(1.52, .80), (1.68, .80), (1.68, .95), (1.52, .95)], .03), ((215, 215, 215), 1, .25, 0, 0, .3))
    s.line("side", s.soft([(1.52, .80), (1.68, .80), (1.68, .95), (1.52, .95)], .03), .007, 40, closed=True)
    # Lamps wrap around both ends.
    s.poly("side", [(1.94, .68), (2.2, .68), (2.2, .97), (1.97, .97)], "red")
    s.poly("side", [(-2.2, .68), (-1.93, .70), (-1.91, .86), (-2.2, .86)], "white")
    s.poly("side", [(-1.93, .70), (-1.86, .705), (-1.845, .855), (-1.91, .86)], "amber")
    # Front: lamps, a wide grille with bars, bumper with slots.
    s.poly("front", [(-.96, .665), (.96, .665), (.96, .885), (-.96, .885)], "trim")
    for way in (-1, 1):
        s.poly("front", s.soft([(way * .50, .685), (way * .93, .685), (way * .93, .87), (way * .50, .87)], .03), ((150, 155, 160), 0, .15, .5, .1, .6))
        for cx, r in ((.61, .075), (.79, .075)):
            disc = lambda k: [(way * cx + math.cos(t) * r * k, .778 + math.sin(t) * r * k) for t in np.linspace(0, math.tau, 40)]
            s.poly("front", disc(1.12), "chrome")
            s.poly("front", disc(1.0), ((236, 238, 240), 0, .1, .3, .75, 0))
            s.poly("front", disc(.45), ((255, 252, 240), 0, .1, .3, 1, 0))
    for k in range(5):
        y = .695 + k * .038
        s.poly("front", [(-.47, y), (.47, y), (.47, y + .012), (-.47, y + .012)], "chrome")
    s.poly("front", s.soft([(-.05, .74), (.05, .74), (.05, .82), (-.05, .82)], .03), "chrome")
    s.poly("front", [(-1.05, .2), (1.05, .2), (1.05, .60), (-1.05, .60)], grey)
    s.poly("front", s.soft([(-.55, .30), (.55, .30), (.55, .39), (-.55, .39)], .02), "rubber")
    for way in (-1, 1):
        s.poly("front", s.soft([(way * .66, .31), (way * .84, .31), (way * .84, .41), (way * .66, .41)], .03), ((240, 236, 214), 0, .15, .3, .4, 0))
    plate(s, "front", .495, "PR 218")
    s.window("front", [(-.80, 1.075), (-.665, 1.50), (.665, 1.50), (.80, 1.075)], r=.05)
    room(s, "front", [(-.36, 1.3), (.36, 1.3)], 1.25)
    for x0, x1 in ((-.62, -.02), (.04, .66)):
        s.line("front", [(x0, 1.085), (x1, 1.115)], .014, 6)
    # Back: tailgate, upright lamps, bumper.
    s.window("back", [(-.72, 1.10), (-.62, 1.475), (.62, 1.475), (.72, 1.10)], r=.05)
    room(s, "back", [(-.38, 1.4), (.0, .9), (.38, 1.4)], 1.24)
    for k in range(7):
        s.line("back", [(-.64 + k * .008, 1.15 + k * .045), (.64 - k * .008, 1.15 + k * .045)], .003, 26)
    s.line("back", [(-.03, 1.12), (.38, 1.19)], .015, 5)
    for way in (-1, 1):
        s.poly("back", s.soft([(way * .70, .67), (way * 1.02, .67), (way * 1.02, .985), (way * .74, .985)], .03), "trim")
        s.poly("back", s.soft([(way * .72, .79), (way * 1.02, .79), (way * 1.02, .975), (way * .75, .975)], .02), "red")
        s.poly("back", [(way * .72, .735), (way * 1.02, .735), (way * 1.02, .782), (way * .72, .782)], "amber")
        s.poly("back", [(way * .72, .685), (way * 1.02, .685), (way * 1.02, .728), (way * .72, .728)], ((225, 225, 222), 0, .2, .3, .15, 0))
        for k in range(4):
            s.line("back", [(way * .74, .81 + k * .04), (way * 1.0, .81 + k * .04)], .004, 70)
    s.line("back", s.soft([(-.68, .64), (.68, .64), (.70, 1.03), (.66, 1.53), (-.66, 1.53), (-.70, 1.03)], .05), .010, 28, closed=True)
    s.poly("back", s.soft([(-.33, .87), (.33, .87), (.33, .91), (-.33, .91)], .015), "chrome")
    plate(s, "back", .775, "PR 218")
    s.poly("back", [(-1.05, .2), (1.05, .2), (1.05, .60), (-1.05, .60)], grey)
    s.line("back", [(-1.0, .50), (1.0, .50)], .012, 60)
    for way in (-1, 1):
        s.poly("back", s.soft([(way * .62, .40), (way * .84, .40), (way * .84, .45), (way * .62, .45)], .012), "red")
    s.text("back", "RIDGE 4", .50, .705, .055, (190, 194, 200))
    s.save(folder, "estate")


def draw_van(folder):
    s = Sheet(2.0)
    grey = ((40, 42, 45), 0, .7, 0, 0, 0)
    s.poly("side", [(-2.2, .2), (2.2, .2), (2.2, .44), (-2.2, .44)], grey)
    for z in AXLES:
        ring = [(z + math.cos(t) * .465, WHEEL + math.sin(t) * .465) for t in np.linspace(-.25, math.pi + .25, 40)]
        s.poly("side", ring, grey)
    s.poly("side", [(-.86, .72), (.96, .72), (.96, .79), (-.86, .79)], grey)
    s.window("side", [(-1.20, 1.22), (-.80, 1.72), (-.26, 1.74), (-.26, 1.22)], r=.05)
    room(s, "side", [(-.42, 1.1)], 1.46)
    s.poly("side", [(-1.30, 1.215), (-1.235, 1.215), (-.86, 1.70), (-.92, 1.70)], "trim")
    seam = 30
    s.line("side", [(-1.02, .78), (-1.12, 1.16), (-.84, 1.80), (-.17, 1.83), (-.17, .40), (-.80, .40)], .011, seam)
    # A sliding door with its rail, and the side wall with pressed ribs.
    s.line("side", s.soft([(-.13, .40), (-.13, 1.83), (.84, 1.83), (.84, .62), (.76, .40)], .05), .011, seam, closed=True)
    s.line("side", [(.84, 1.17), (1.95, 1.17)], .030, 40)
    s.line("side", [(.0, 1.17), (.70, 1.17)], .006, 170)
    for box in (((-.03, 1.26), (.74, 1.72)), ((.95, 1.26), (1.92, 1.72))):
        (a0, y0), (a1, y1) = box
        s.line("side", s.soft([(a0, y0), (a1, y0), (a1, y1), (a0, y1)], .05), .009, 185, closed=True)
        s.line("side", s.soft([(a0 + .012, y0 - .012), (a1 + .012, y0 - .012), (a1 + .012, y1 - .012), (a0 + .012, y1 - .012)], .05), .006, 120, closed=True)
    for z in (-.33, .02):
        s.poly("side", s.soft([(z - .10, .985), (z + .08, .985), (z + .08, 1.03), (z - .10, 1.03)], .02), "rubber")
    s.poly("side", s.soft([(1.02, .90), (1.16, .90), (1.16, 1.05), (1.02, 1.05)], .025), ((215, 215, 215), 1, .25, 0, 0, .3))
    s.line("side", s.soft([(1.02, .90), (1.16, .90), (1.16, 1.05), (1.02, 1.05)], .025), .007, 40, closed=True)
    s.poly("side", [(1.99, .86), (2.2, .86), (2.2, 1.42), (2.03, 1.42)], "red")
    s.poly("side", [(-2.2, .80), (-1.87, .84), (-1.80, 1.05), (-2.2, .95)], "white")
    s.poly("side", [(-1.87, .84), (-1.79, .85), (-1.72, 1.06), (-1.80, 1.05)], "amber")
    # Front
    s.poly("front", [(-1.05, .2), (1.05, .2), (1.05, .68), (-1.05, .68)], grey)
    for way in (-1, 1):
        s.poly("front", s.soft([(way * .52, .78), (way * .97, .80), (way * .95, 1.02), (way * .60, .97)], .04), ((165, 170, 176), 0, .15, .5, .1, .6))
        disc = lambda k: [(way * .73 + math.cos(t) * .078 * k, .893 + math.sin(t) * .078 * k) for t in np.linspace(0, math.tau, 40)]
        s.poly("front", disc(1.12), "chrome")
        s.poly("front", disc(1.0), ((238, 240, 242), 0, .1, .3, .8, 0))
        s.poly("front", disc(.45), ((255, 252, 240), 0, .1, .3, 1, 0))
        s.poly("front", s.soft([(way * .66, .36), (way * .86, .36), (way * .86, .45), (way * .66, .45)], .03), ((240, 236, 214), 0, .15, .3, .3, 0))
    s.poly("front", s.soft([(-.47, .76), (.47, .76), (.54, .93), (-.54, .93)], .03), "rubber")
    for y in (.80, .845, .89):
        s.poly("front", [(-.48, y), (.48, y), (.48, y + .014), (-.48, y + .014)], ((120, 124, 130), 0, .3, 0, 0, .6))
    s.poly("front", s.soft([(-.06, .79), (.06, .79), (.06, .90), (-.06, .90)], .035), "chrome")
    s.poly("front", s.soft([(-.50, .32), (.50, .32), (.50, .43), (-.50, .43)], .02), "rubber")
    plate(s, "front", .56, "PR 731")
    s.window("front", [(-.86, 1.24), (-.765, 1.79), (.765, 1.79), (.86, 1.24)], r=.06)
    room(s, "front", [(-.40, 1.4), (.40, 1.4)], 1.46)
    for x0, x1 in ((-.70, .0), (.06, .74)):
        s.line("front", [(x0, 1.255), (x1, 1.30)], .016, 6)
    s.line("front", [(-.86, 1.10), (.86, 1.10)], .008, 60)
    # Back: two doors with windows, tall lamps, hinges.
    for way in (-1, 1):
        s.window("back", [(way * .09, 1.28), (way * .74, 1.28), (way * .69, 1.72), (way * .09, 1.72)], r=.05)
        s.poly("back", s.soft([(way * .845, .84), (way * 1.02, .84), (way * 1.00, 1.45), (way * .83, 1.45)], .03), "trim")
        s.poly("back", s.soft([(way * .855, 1.17), (way * 1.02, 1.17), (way * 1.00, 1.435), (way * .84, 1.435)], .02), "red")
        s.poly("back", [(way * .858, 1.06), (way * 1.02, 1.06), (way * 1.02, 1.16), (way * .855, 1.16)], "amber")
        s.poly("back", [(way * .865, .96), (way * 1.02, .96), (way * 1.02, 1.05), (way * .86, 1.05)], ((225, 225, 222), 0, .2, .3, .15, 0))
        s.poly("back", [(way * .865, .86), (way * 1.02, .86), (way * 1.02, .95), (way * .865, .95)], ((140, 8, 5), 0, .2, .3, .5, 0))
        for y in (.84, 1.60):
            s.poly("back", s.soft([(way * .74, y), (way * .86, y), (way * .86, y + .05), (way * .74, y + .05)], .012), "trim")
        s.line("back", s.soft([(way * .012, .50), (way * .80, .50), (way * .82, 1.1), (way * .79, 1.84), (way * .012, 1.84)], .04), .010, 28, closed=True)
        s.line("back", s.soft([(way * .12, .58), (way * .70, .58), (way * .70, .70), (way * .12, .70)], .03), .007, 150, closed=True)
    s.poly("back", s.soft([(-.10, 1.04), (.13, 1.04), (.13, 1.09), (-.10, 1.09)], .02), "rubber")
    plate(s, "back", .86, "PR 731", .24)
    s.poly("back", [(-1.05, .2), (1.05, .2), (1.05, .49), (-1.05, .49)], grey)
    for way in (-1, 1):
        s.poly("back", s.soft([(way * .66, .36), (way * .86, .36), (way * .86, .41), (way * .66, .41)], .012), "red")
    s.save(folder, "van")


def estate_parts():
    kit = Kit()
    for z in AXLES:
        kit.arch(z, .404, .47, .975, .035, swatch("trim"))
    bumpers(kit)
    mirrors(kit, -.66, 1.10, .93, "paint")
    for side in (-1, 1):
        x = side * .665
        kit.tube([(x, 1.60, -.02), (x, 1.665, .06), (x, 1.685, .5), (x, 1.675, 1.2), (x, 1.625, 1.52), (x, 1.585, 1.58)], .016, swatch("alu"))
        kit.pillow((side * .96 - .03, .28, -.84), (side * .96 + .03, .345, .86), swatch("trim"), .4, 3)
    kit.tube([(.45, 1.60, 1.42), (.45, 1.82, 1.62)], .006, swatch("rubber"), 5)
    pipe(kit, .52)
    return kit


def estate_box():
    """A box on the roof rails for the holidays."""
    kit = Kit()
    for z in (.12, .98):
        kit.box((-.70, 1.685, z - .025), (.70, 1.712, z + .025), swatch("alu"))
    kit.pillow((-.42, 1.70, -.28), (.40, 2.03, 1.50), swatch("box"), .42, 7)
    kit.pillow((-.43, 1.835, -.29), (.41, 1.85, 1.51), swatch("alu"), .42, 6)
    return kit


def estate_boards():
    """Two surf boards, strapped to the roof."""
    kit = Kit()
    for z in (.10, 1.0):
        kit.box((-.70, 1.685, z - .025), (.70, 1.712, z + .025), swatch("alu"))
    for x, y, color in ((-.27, 1.735, "white"), (.27, 1.735, "yellow"), (-.05, 1.80, "wood")):
        rows = []
        for i in range(17):
            t = i / 16
            w = .25 * math.sin(math.pi * min(1, max(.02, t))) ** .55
            z = -.55 + 2.25 * t
            lift = .10 * max(0, .25 - t) / .25
            rows.append([(x - w, y + lift, z), (x - w * .6, y + .03 + lift, z), (x + w * .6, y + .03 + lift, z), (x + w, y + lift, z), (x, y - .025 + lift, z)])
        for a, b in zip(rows, rows[1:]):
            for k in range(5):
                n = (k + 1) % 5
                kit.face((a[k], b[k], b[n], a[n]), swatch("alu" if color == "white" else color), True)
    return kit


def van_parts():
    kit = Kit()
    for z in AXLES:
        kit.arch(z, .404, .455, .98, .022, swatch("trim"))
    bumpers(kit)
    mirrors(kit, -1.10, 1.26, .975, "trim", .25)
    kit.pillow((-.93, .33, 2.07), (.93, .385, 2.19), swatch("rubber"), .35, 4)
    pipe(kit, -.5)
    return kit


def van_ladder():
    """A rack with a ladder and two pipes, for a craftsman."""
    kit = Kit()
    for z in (-.35, .65, 1.65):
        kit.box((-.80, 2.06, z - .025), (.80, 2.09, z + .025), swatch("alu"))
        for side in (-1, 1):
            kit.box((side * .79 - .02, 1.93, z - .03), (side * .79 + .02, 2.09, z + .03), swatch("alu"))
    for x in (-.52, -.14):
        kit.box((x - .018, 2.095, -.95), (x + .018, 2.155, 2.02), swatch("alu"))
    for i in range(11):
        z = -.82 + i * .27
        kit.tube([(-.52, 2.125, z), (-.14, 2.125, z)], .014, swatch("alu"), 6)
    for x, r, color in ((.25, .05, "amber"), (.42, .06, "box"), (.58, .045, "box")):
        kit.tube([(x, 2.095 + r, -.75), (x, 2.095 + r, 1.95)], r, swatch("wood" if color == "amber" else color), 12)
    return kit


def van_beacon():
    """A high roof box with a cooler for fresh goods."""
    kit = Kit()
    kit.pillow((-.55, 1.97, -.62), (.55, 2.19, .02), swatch("alu"), .3, 5)
    for k in range(5):
        kit.box((-.42, 2.02 + k * .028, -.632), (.42, 2.032 + k * .028, -.60), swatch("rubber"))
    return kit


def bumpers(kit):
    kit.pillow((-.97, .285, -2.175), (.97, .425, -2.02), swatch("trim"), .30, 5)
    kit.pillow((-.97, .285, 2.02), (.97, .425, 2.175), swatch("trim"), .30, 5)


def mirrors(kit, z, y, x, color, tall=.16):
    for side in (-1, 1):
        kit.box((side * (x + .03) - .05, y, z), (side * (x + .03) + .05, y + .035, z + .07), swatch("rubber"))
        a, b = sorted((side * (x + .05), side * (x + .25)))
        kit.pillow((a, y, z - .06), (b, y + tall, z + .09), swatch(color), .4, 4)
        kit.face([(a + .02, y + .02, z + .093), (b - .02, y + .02, z + .093), (b - .02, y + tall - .02, z + .093), (a + .02, y + tall - .02, z + .093)], swatch("chrome"))


def pipe(kit, x):
    kit.tube([(x, .285, 1.8), (x, .285, 2.12), (x, .27, 2.19)], .032, swatch("chrome"), 12)
    kit.tube([(x, .27, 2.188), (x, .27, 2.1925)], .025, swatch("rubber"), 12)


def project(item, height):
    """Give every face of the hull its place in the atlas."""
    mesh = item.data
    while mesh.uv_layers:
        mesh.uv_layers.remove(mesh.uv_layers[0])
    layer = mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        n = poly.normal
        x, up, back = n.x, n.z, -n.y
        c = poly.center
        inside = any(math.hypot(-c.y - z, c.z - WHEEL) < 0.42 for z in AXLES) and abs(c.x) < 0.97
        for loop in poly.loop_indices:
            v = mesh.vertices[mesh.loops[loop].vertex_index].co
            px, py, pz = v.x, v.z, -v.y
            if inside or up < -0.7:
                uv = swatch("rubber")
            elif abs(x) > 0.55 and abs(x) >= abs(back):
                uv = ((pz + 2.2) * PX / SIZE, 1 - (2.1 - py) * PX / SIZE)
            elif abs(back) > 0.35:
                left = 1.1 if back < 0 else 3.3
                uv = ((px * (1 if back > 0 else 1) + left) * PX / SIZE, 1 - (4.2 - py) * PX / SIZE)
            else:
                uv = swatch("paint")
            layer.data[loop].uv = uv
    del height


def finish(item, angle=38):
    for poly in item.data.polygons:
        poly.use_smooth = True
    bpy.context.view_layer.objects.active = item
    bpy.ops.object.select_all(action="DESELECT")
    item.select_set(True)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(angle))
    mod = item.modifiers.new("n", "WEIGHTED_NORMAL")
    mod.keep_sharp = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    mod = item.modifiers.new("t", "TRIANGULATE")
    bpy.ops.object.modifier_apply(modifier=mod.name)


def main():
    folder = Path(sys.argv[1])
    folder.mkdir(parents=True, exist_ok=True)
    draw_estate(folder)
    draw_van(folder)
    for name, shape, parts in (("estate", ESTATE, dict(Trim=estate_parts, RoofBox=estate_box, Boards=estate_boards)),
                               ("van", VAN, dict(Trim=van_parts, Ladder=van_ladder, Cooler=van_beacon))):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        item = hull(shape)
        project(item, 2.0)
        finish(item)
        item.name = "Hull"
        count = [len(item.data.polygons)]
        for part, make in parts.items():
            extra = make().mesh(part)
            finish(extra, 50)
            extra.name = part
            count.append(len(extra.data.polygons))
        bpy.ops.export_scene.gltf(filepath=str(folder / f"{name}.glb"), export_format="GLB", export_yup=True, export_materials="NONE", export_apply=True)
        print("CAR", name, count)


if __name__ == "__main__":
    main()
