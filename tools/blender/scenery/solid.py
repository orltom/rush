"""Collects faces for one building and turns them into a Blender mesh.

x runs along the front, y into the building, z up. The front stands at y = 0 and looks
towards -y. Lengths are in metres. Every face knows its surface, its shade and whether the
game may paint it."""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

# Order and tile size of the sheets made by surfaces.py.
PLASTER, RUBBLE, ASHLAR, CLAY, SLATE, PLANKS, PAINTWOOD, COBBLE, IRON, RUST, STUCCO = range(11)
TILE = [2.6, 2.0, 2.4, 2.6, 3.0, 2.0, 1.8, 2.4, 2.4, 2.4, 3.2]
# Surfaces without a picture. The shader draws them.
GLASS, LAMP, LEAVES, CLOTH, STEEL, POSTER = 20, 21, 22, 23, 24, 25
# What the game may paint: nothing, the walls, or the woodwork.
KEEP, WALL, WOOD = 0.0, 1.0, 0.5
WHITE = (1.0, 1.0, 1.0)


def grey(value):
    return (value, value, value)


class Solid:
    # Far away nobody sees slats and tile waves. The builders leave them out if this is set.
    coarse = False

    def __init__(self):
        self.verts, self.faces, self.uvs = [], [], []
        self.kinds, self.shades, self.smooth = [], [], []
        self.matrix = Matrix.Identity(4)

    def move(self, x=0.0, y=0.0, z=0.0, turn=0.0):
        """A copy of the pen at another place. Both write into the same mesh."""
        pen = Solid.__new__(Solid)
        pen.__dict__.update(self.__dict__)
        pen.matrix = self.matrix @ Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Z")
        return pen

    def face(self, points, kind, shade=WHITE, paint=KEEP, uvs=None, smooth=False):
        points = [Vector(p) for p in points]
        if uvs is None:
            normal = (points[1] - points[0]).cross(points[2] - points[1])
            tile = TILE[kind] if kind < len(TILE) else 1.0
            nx, ny, nz = abs(normal.x), abs(normal.y), abs(normal.z)
            if nz > nx and nz > ny:
                uvs = [(p.x / tile, p.y / tile) for p in points]
            elif nx > ny:
                uvs = [(p.y / tile, p.z / tile) for p in points]
            else:
                uvs = [(p.x / tile, p.z / tile) for p in points]
        start = len(self.verts)
        self.verts.extend(tuple(self.matrix @ p) for p in points)
        self.faces.append(tuple(range(start, start + len(points))))
        self.uvs.append(uvs)
        self.kinds.append(kind)
        self.shades.append((*shade, paint))
        self.smooth.append(smooth)

    def box(self, x0, x1, y0, y1, z0, z1, kind, shade=WHITE, paint=KEEP, skip=""):
        a, b, c, d = (x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)
        e, f, g, h = (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)
        for name, corners in (("f", (a, b, f, e)), ("r", (b, c, g, f)), ("b", (c, d, h, g)),
                              ("l", (d, a, e, h)), ("t", (e, f, g, h)), ("u", (d, c, b, a))):
            if name not in skip:
                self.face(corners, kind, shade, paint)

    def tube(self, points, radius, kind, shade=WHITE, sides=6, paint=KEEP):
        """A round bar along a line of points."""
        if Solid.coarse:
            if radius < 0.05:
                return
            points = points[::max(1, len(points) - 1)]
            sides = min(sides, 4)
        rings = []
        for index, point in enumerate(points):
            here = Vector(point)
            ahead = Vector(points[min(index + 1, len(points) - 1)])
            behind = Vector(points[max(index - 1, 0)])
            along = (ahead - behind).normalized()
            side = along.cross(Vector((0, 0, 1)) if abs(along.z) < 0.9 else Vector((1, 0, 0)))
            side.normalize()
            up = side.cross(along)
            rings.append([here + (side * math.cos(t) + up * math.sin(t)) * radius
                          for t in (math.tau * s / sides for s in range(sides))])
        for last, ring in zip(rings, rings[1:]):
            for s in range(sides):
                n = (s + 1) % sides
                self.face((last[s], last[n], ring[n], ring[s]), kind, shade, paint,
                          [(s / sides, 0), ((s + 1) / sides, 0), ((s + 1) / sides, 1), (s / sides, 1)],
                          True)

    def wall(self, x0, x1, z0, z1, holes, kind=PLASTER, shade=WHITE, paint=WALL, step=0.85):
        """A wall at y = 0 with rectangular holes, cut into small cells for its shading."""
        coarse = Solid.coarse
        step = 5.0 if coarse else step

        def lines(low, high, edges):
            marks = sorted({low, high, *[e for e in edges if low < e < high]})
            cuts = [low]
            for a, b in zip(marks, marks[1:]):
                count = max(1, math.ceil((b - a) / step))
                cuts += [a + (b - a) * (i + 1) / count for i in range(count)]
            return cuts
        xs = lines(x0, x1, [e for h in holes for e in ((h[0], h[1]) if coarse
                                                        else (h[0], h[1], h[0] - 0.2, h[1] + 0.2))])
        zs = lines(z0, z1, [e for h in holes for e in ((h[2], h[3]) if coarse
                                                        else (h[2], h[3], h[2] - 0.25, h[3] + 0.2))]
                   + ([] if coarse else [z0 + 0.5, z1 - 0.3]))
        for a, b in zip(xs, xs[1:]):
            for c, d in zip(zs, zs[1:]):
                mx, mz = (a + b) / 2, (c + d) / 2
                if not any(h[0] < mx < h[1] and h[2] < mz < h[3] for h in holes):
                    self.face(((a, 0, c), (b, 0, c), (b, 0, d), (a, 0, d)), kind, shade, paint)

    def build(self, name, bake=True, samples=24):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.verts, [], self.faces)
        for polygon, smooth in zip(mesh.polygons, self.smooth):
            polygon.use_smooth = smooth
        first = mesh.uv_layers.new(name="UVMap")
        second = mesh.uv_layers.new(name="Surface")
        shade = mesh.color_attributes.new("Shade", "FLOAT_COLOR", "CORNER")
        heights = np.array(self.verts)[:, 2]
        loop = 0
        for face, uvs, kind, color in zip(self.faces, self.uvs, self.kinds, self.shades):
            for vertex, uv in zip(face, uvs):
                first.data[loop].uv = uv
                second.data[loop].uv = (kind, 1.0 - max(0.0, heights[vertex]))
                shade.data[loop].color = color
                loop += 1
        thing = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(thing)
        if bake:
            _shade_corners(thing, samples)
        # Smooth faces share their normals only where they share corners.
        form = bmesh.new()
        form.from_mesh(mesh)
        bmesh.ops.remove_doubles(form, verts=form.verts, dist=0.0004)
        form.to_mesh(mesh)
        form.free()
        return thing


def _shade_corners(thing, samples):
    """Darken the shades where little sky reaches a corner."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    if scene.world is None:
        scene.world = bpy.data.worlds.new("World")
    scene.world.light_settings.distance = 1.6
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, -0.01))
    ground = bpy.context.object
    mesh = thing.data
    if not mesh.materials:
        mesh.materials.append(bpy.data.materials.new("Town"))
    baked = mesh.color_attributes.new("Baked", "FLOAT_COLOR", "CORNER")
    mesh.color_attributes.active_color = baked
    for other in bpy.context.selected_objects:
        other.select_set(False)
    thing.select_set(True)
    bpy.context.view_layer.objects.active = thing
    bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")
    count = len(mesh.loops) * 4
    light, shade = np.zeros(count), np.zeros(count)
    baked.data.foreach_get("color", light)
    own = mesh.color_attributes["Shade"]
    own.data.foreach_get("color", shade)
    light, shade = light.reshape(-1, 4), shade.reshape(-1, 4)
    corners = np.zeros(len(mesh.loops), dtype=int)
    mesh.loops.foreach_get("vertex_index", corners)
    heights = np.array([v.co.z for v in mesh.vertices])[corners]
    light[heights < -0.5, 0] = 0.8
    shade[:, :3] *= (0.30 + 0.70 * np.clip(light[:, :1], 0, 1) ** 1.1)
    own.data.foreach_set("color", shade.ravel())
    mesh.color_attributes.remove(mesh.color_attributes["Baked"])
    mesh.color_attributes.active_color = mesh.color_attributes["Shade"]
    bpy.data.objects.remove(ground, do_unlink=True)
