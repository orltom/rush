"""Build the town kit and write one GLB per kind of town.

Usage: make_town.py <folder> [file]...
Pieces with a far shape get a second mesh with `_far` at the end of its name. The middle of
the front stands at the origin and looks towards +z in Godot."""
import json
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
import kit  # noqa: E402
from solid import RUBBLE, Solid, grey  # noqa: E402

CENTRED = ("gate_", "crane", "lantern", "goods_", "lighthouse", "boat_", "water_tower", "bollard", "planter_",
           "table", "mast", "billboard", "canopy", "truck_", "stop_sign", "chevron", "cactus_", "tent_", "campfire", "vulture")


def piece(name, coarse):
    Solid.coarse = coarse
    pen = kit.PIECES[name]()
    middle = 0.0
    if not name.startswith(CENTRED):
        low = min(v[0] for v in pen.verts)
        high = max(v[0] for v in pen.verts)
        middle = (low + high) / 2
        if name != "container":
            # A foot in the ground, so a slope never shows under a house.
            deep = max(v[1] for v in pen.verts) - 0.8
            pen.box(low + 0.6, high - 0.6, 0.0, deep, -5.0, 0.0, RUBBLE, grey(0.8), skip="tu")
    pen.verts = [(x - middle, y, z) for x, y, z in pen.verts]
    # Bake twice as long as needed for a noise-free shade.
    return pen.build(name + ("_far" if coarse else ""), samples=48)


def main():
    folder = Path(sys.argv[1])
    look = None
    for file, names in kit.FILES.items():
        if sys.argv[2:] and file not in sys.argv[2:]:
            continue
        bpy.ops.wm.read_factory_settings(use_empty=True)
        look = bpy.data.materials.new("Town")
        for name in names:
            for coarse in ((False, True) if name.startswith(kit.FAR) else (False,)):
                thing = piece(name, coarse)
                thing.data.materials.clear()
                thing.data.materials.append(look)
                count = sum(len(p.vertices) - 2 for p in thing.data.polygons)
                print("PIECE", thing.name, count, json.dumps([round(v, 1) for v in thing.dimensions]))
        bpy.ops.export_scene.gltf(filepath=str(folder / f"{file}.glb"), export_format="GLB", export_yup=True,
                                  export_apply=False, export_tangents=False, export_normals=True,
                                  export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                                  export_materials="PLACEHOLDER", export_animations=False)


main()
