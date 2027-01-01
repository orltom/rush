"""Build a 14 m cruising sloop, bow to the left. Blender Z is up."""
from math import cos, pi, sin
from pathlib import Path
import hashlib
import json

import bpy
from mathutils import Vector

if bpy.app.version != (4, 5, 9):
    raise RuntimeError("Use Blender 4.5.9")
bpy.ops.wm.read_factory_settings(use_empty=True)
here = Path(__file__).resolve().parent
target = here.parents[2] / "game/tracks/pacific_coast/art/coastal_details/sloop.glb"
vertices, faces, colors = [], [], []
navy, glass, teak = (.027, .048, .09), (.023, .10, .15), (.56, .26, .105)
ivory, red, alloy = (.97, .80, .55), (.77, .115, .045), (.23, .24, .27)


def face(points, tint):
    n = len(vertices)
    vertices.extend(points)
    faces.append(tuple(range(n, len(vertices))))
    colors.append(tint)


def bridge(a, b, tint):
    for j in range(len(a)):
        face([a[j-1], a[j], b[j], b[j-1]], tint)


def spar(a, b, radius, tint, sides=6):
    axis = (Vector(b) - Vector(a)).normalized()
    u = axis.orthogonal().normalized() * radius
    v = axis.cross(u)
    ring = [cos(i*2*pi/sides)*u + sin(i*2*pi/sides)*v for i in range(sides)]
    bridge([Vector(a)+p for p in ring], [Vector(b)+p for p in ring], tint)


# Waterlines narrow to a fine bow and a raked transom.
stations = [(-7.4, .035, 1.68), (-5.2, 1.18, 1.36), (-2, 2, 1.19),
            (1.2, 2.17, 1.14), (4.8, 1.94, 1.20), (6.55, 1.57, 1.32)]
last = None
for scale, height, tint in [(.48, -.42, navy), (.77, .18, navy), (.93, .36, red),
                            (1, .85, navy), (1, .94, ivory), (.99, 1, teak)]:
    rim = [(x*(.86+.14*scale), side*w*scale, h*height)
           for side in (-1, 1) for x, w, h in stations[::side]]
    if last:
        bridge(last, rim, tint)
    last = rim
face(rim[::-1], teak)
last = None
for z, length, beam, tint in [(1.12, 3.3, 1.4, ivory), (1.52, 3, 1.34, ivory),
                              (1.96, 2.2, 1.16, glass), (2.09, 2.25, 1.18, ivory)]:
    roof = [(.36+x*length, y*beam, z) for x, y in
            [(-1, 0), (-.7, -1), (1, -1), (1, 1), (-.7, 1)]]
    if last:
        bridge(last, roof, tint)
    last = roof
face(roof, ivory)
for x in [-.5, .9, 2.1]:
    for side in [-1, 1]:
        spar((x, side*1.35, 1.5), (x, side*1.16, 1.98), .06, ivory)
spar((-.78, 0, 1.9), (-.78, 0, 18.2), .095, alloy)
spar((-.78, 0, 3.18), (5.68, -1.65, 3.18), .105, alloy)
spar((-7.3, 0, 1.67), (-.78, 0, 17.6), .025, alloy)
spar((-.78, 0, 18), (6.45, 0, 1.4), .022, alloy)
for z in [7.5, 12.8]:
    spar((-.78, -1.15, z), (-.78, 1.15, z), .045, alloy)
face([(-.78, 0, 18.2), (.85, -.42, 17.95), (-.78, 0, 17.63)], red)

# Cross sections with draft forward of mid-chord and twist towards the head.
for main in [False, True]:
    last = None
    for row in range(13):
        t = row / 12
        section = []
        for col in range(9):
            u = col / 8
            camber = sin(pi*u) * (1.2 - .4*u)
            if main:
                x = -.64 + u*(6.22*(1-t)**.75 + .13)
                y = -(1-t)*((1.65+t)*u + 1.38*camber)
                z = 3.32 + 14.52*t + .38*u*(1-u)*(1-t)
            else:
                x = -7.04 + 6.13*t + u*(5.68*(1-t) + .06)
                y = -(1-t)*(1.17*u + 1.6*camber)
                z = 2.04 + 14.99*t + .68*u*(1-t)
            section.append((x, y, z))
        if last:
            for j in range(8):
                tint = red if main and row in (3, 4) else ivory
                shade = (.68 + .3*sin(pi*(j+.5)/8)) * (1 if main else .83)
                face([last[j], last[j+1], section[j+1], section[j]],
                     tuple(c*shade for c in tint))
        last = section

mesh = bpy.data.meshes.new("Sloop")
mesh.from_pydata(vertices, [], faces)
obj = bpy.data.objects.new("Sloop", mesh)
bpy.context.collection.objects.link(obj)
paint = mesh.color_attributes.new(name="Color", type='FLOAT_COLOR', domain='CORNER')
for poly, rgb in zip(mesh.polygons, colors):
    for i in poly.loop_indices:
        paint.data[i].color = (*rgb, 1)
bpy.ops.export_scene.gltf(filepath=str(target), export_format="GLB", export_yup=True,
                          export_vertex_color='ACTIVE', export_animations=False)
manifest = {"blender": bpy.app.version_string, "sha256": hashlib.sha256(target.read_bytes()).hexdigest(),
            "triangles": len(mesh.loop_triangles)}
(here / "sloop.json").write_text(json.dumps(manifest, indent=2) + "\n")
