"""Thin out scanned rocks for the game and write them into one GLB per landscape.

Usage: rocks.py <folder with the .blend files> <output folder>

The scans have 20 000 to 360 000 triangles. The game gets a few hundred to a few thousand,
and the normal map of the scan keeps the fine cracks."""
import sys
from pathlib import Path

import bpy

# File, object, name in the game, triangles.
ROCKS = {
    "moss": [
        ("rock_moss_set_01", "rock_moss_set_01_rock01", "Boulder0", 900),
        ("rock_moss_set_01", "rock_moss_set_01_rock02", "Boulder1", 900),
        ("rock_moss_set_01", "rock_moss_set_01_rock04", "Boulder2", 900),
        ("rock_moss_set_01", "rock_moss_set_01_rock06", "Boulder3", 900),
        ("rock_face_01", "rock_face_01", "Crag0", 3200),
        ("rock_face_02", "rock_face_02", "Crag1", 3200),
    ],
    "dry": [
        ("boulder_01", "boulder_01_LOD0", "Boulder0", 900),
        ("namaqualand_boulder_02", "namaqualand_boulder_02_LOD0", "Boulder1", 900),
        ("namaqualand_boulder_03", "namaqualand_boulder_03_LOD0", "Boulder2", 1100),
        ("namaqualand_boulder_05", "namaqualand_boulder_05_LOD0", "Boulder3", 700),
        ("namaqualand_cliff_01", "namaqualand_cliff_01_LOD0", "Crag0", 3200),
        ("namaqualand_cliff_02", "namaqualand_cliff_02_LOD0", "Crag1", 4500),
    ],
}


def main():
    folder, out = Path(sys.argv[1]), Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    for name, rocks in ROCKS.items():
        bpy.ops.wm.read_factory_settings(use_empty=True)
        for file, thing, label, target in rocks:
            with bpy.data.libraries.load(str(folder / file / f"{file}.blend")) as (_, here):
                here.objects = [thing]
            rock = here.objects[0]
            bpy.context.scene.collection.objects.link(rock)
            rock.location = (0, 0, 0)
            rock.name = rock.data.name = label
            for modifier in list(rock.modifiers):
                rock.modifiers.remove(modifier)
            count = sum(len(p.vertices) - 2 for p in rock.data.polygons)
            thin = rock.modifiers.new("Thin", "DECIMATE")
            thin.ratio = min(1.0, target / count)
            for other in bpy.context.selected_objects:
                other.select_set(False)
            rock.select_set(True)
            bpy.context.view_layer.objects.active = rock
            bpy.ops.object.modifier_apply(modifier="Thin")
            print("ROCK", name, label, thing, count, "->", len(rock.data.polygons), [round(v, 1) for v in rock.dimensions],
                  [m.name for m in rock.data.materials], [u.name for u in rock.data.uv_layers])
        bpy.ops.export_scene.gltf(filepath=str(out / f"{name}.glb"), export_format="GLB", export_yup=True,
                                  export_tangents=True, export_image_format="JPEG", export_jpeg_quality=85,
                                  export_animations=False, export_vertex_color="NONE")


main()
