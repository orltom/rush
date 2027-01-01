"""Build a small gliding gull, in metres, with two shoulder pivots."""
import hashlib
import json
from pathlib import Path

import bpy

if bpy.app.version != (4, 5, 9):
    raise RuntimeError("Use Blender 4.5.9")
bpy.ops.wm.read_factory_settings(use_empty=True)
here = Path(__file__).resolve().parent
target = here.parents[2] / "game/tracks/pacific_coast/art/coastal_details/gull.glb"


def material(name, color):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_backface_culling = False
    return mat


ivory = material("Breast", (0.85, 0.80, 0.73))
slate = material("Mantle", (0.36, 0.41, 0.48))
ink = material("Primaries", (0.035, 0.04, 0.055))
gold = material("Bill", (0.94, 0.48, 0.06))


def loft(name, rings, colors):
    faces = [(3, 2, 1, 0)]
    for i in range(len(rings) - 1):
        for j in range(4):
            a = i * 4 + j
            b = i * 4 + (j + 1) % 4
            faces.append((a, b, b + 4, a + 4))
    faces.append(tuple(range(len(rings) * 4 - 4, len(rings) * 4)))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([v for ring in rings for v in ring], [], faces)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    palette = list(dict.fromkeys(colors))
    for mat in palette:
        mesh.materials.append(mat)
    for face in mesh.polygons:
        band = min(max(0, (face.index - 1) // 4), len(colors) - 1)
        face.material_index = palette.index(colors[band])


# Tail fan, belly, neck, head and tapered bill. Forward is +Y before glTF export.
body = []
for y, z, w, h in [(-.35, .01, .105, .006), (-.18, 0, .06, .032),
                   (0, 0, .078, .085), (.13, .015, .057, .06),
                   (.21, .045, .049, .047), (.25, .038, .024, .017),
                   (.32, .026, .003, .004)]:
    body.append([(w, y, z), (0, y, z+h), (-w, y, z), (0, y, z-h)])
loft("Body", body, [ivory, ivory, ivory, ivory, ivory, gold])

# Slightly cambered section. Narrow swept tips give a broken M silhouette.
for name, side in [("Left", -1), ("Right", 1)]:
    wing = []
    for x, y, z, chord in [(0, 0, 0, .18), (.24, .018, .105, .205),
                           (.39, .065, .128, .15), (.55, .01, .077, .12),
                           (.70, -.08, .046, .075), (.82, -.19, .068, .006)]:
        ring = [(side*x, y+chord*a, z+chord*b)
                for a, b in [(.5, 0), (.18, .105), (-.5, 0), (.05, -.035)]]
        wing.append(ring if side > 0 else ring[::-1])
    loft(name, wing, [slate, slate, slate, ink, ink])

bpy.ops.export_scene.gltf(filepath=str(target), export_format="GLB", export_yup=True,
                          export_animations=False, export_cameras=False, export_lights=False)
manifest = {"blender": bpy.app.version_string, "sha256": hashlib.sha256(target.read_bytes()).hexdigest(),
            "triangles": {m.name: len(m.loop_triangles) for m in bpy.data.meshes}}
(here / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
