"""Photograph scanned plants from all sides, so the game can show them on a flat card.

Usage: plants.py <folder with the .blend files> <output folder> [sheet]...

A scanned fir has millions of triangles. Every sheet shows some plants, one per row, seen
from VIEWS directions. <sheet>_color.webp holds colour and coverage, <sheet>_normal.webp the
direction of the surface as the camera sees it, with the height in a leaf-soft shade in blue.
The size of every plant in metres goes to plants.json."""
import json
import math
import sys
import tempfile
from pathlib import Path

import bpy
import numpy as np
import OpenEXR
from mathutils import Matrix, Vector
from PIL import Image

VIEWS = 8
# Per sheet: width and height of one picture, and file and object of every plant.
SHEETS = {
    "fir": (256, 640, [
        ("fir_tree_01", "fir_tree_01_a_LOD0"),
        ("fir_tree_01", "fir_tree_01_b_LOD0"),
        ("fir_tree_01", "fir_tree_01_c_LOD0"),
        ("fir_sapling_medium", "fir_sapling_medium_a_LOD0"),
        ("fir_sapling_medium", "fir_sapling_medium_b_LOD0"),
        ("fir_sapling_medium", "fir_sapling_medium_c_LOD0"),
    ]),
    "coast": (384, 512, [
        ("island_tree_01", "island_tree_01_LOD0"),
        ("island_tree_02", "island_tree_02_LOD0"),
        ("tree_small_02", "tree_small_02_LOD0"),
        ("pine_sapling_medium", "pine_sapling_medium_a_LOD0"),
        ("pine_sapling_medium", "pine_sapling_medium_b_LOD0"),
    ]),
    "scrub": (256, 256, [
        ("searsia_lucida", "searsia_lucida_a_LOD0"),
        ("searsia_lucida", "searsia_lucida_b_LOD0"),
        ("searsia_lucida", "searsia_lucida_c_LOD0"),
        ("didelta_spinosa", "didelta_spinosa_large_LOD0"),
        ("didelta_spinosa", "didelta_spinosa_small_LOD0"),
        ("fern_02", "fern_02_b"),
    ]),
    "desert": (320, 384, [
        ("quiver_tree_01", "quiver_tree_01_LOD0"),
        ("quiver_tree_02", "quiver_tree_02_LOD0"),
        ("searsia_burchellii", "searsia_burchellii_medium_LOD0"),
        ("othonna_cerarioides", "othonna_cerarioides_a_LOD0"),
        ("othonna_cerarioides", "othonna_cerarioides_c_LOD0"),
        ("didelta_spinosa", "didelta_spinosa_medium_LOD0"),
    ]),
}


def stage(folder, name, thing):
    """An empty scene with one plant standing on the origin."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with bpy.data.libraries.load(str(folder / name / f"{name}.blend")) as (_, here):
        here.objects = [thing]
    plant = here.objects[0]
    scene = bpy.context.scene
    scene.collection.objects.link(plant)
    plant.hide_render = False
    plant.location = (0, 0, 0)
    bpy.context.view_layer.update()
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 0
    scene.cycles.transparent_max_bounces = 24
    scene.render.film_transparent = True
    scene.render.image_settings.media_type = "MULTI_LAYER_IMAGE"
    scene.render.image_settings.file_format = "OPEN_EXR_MULTILAYER"
    scene.world = bpy.data.worlds.new("World")
    scene.world.light_settings.distance = 1.2
    layer = bpy.context.view_layer
    layer.use_pass_diffuse_color = True
    layer.use_pass_transmission_color = True
    layer.use_pass_normal = True
    layer.use_pass_ambient_occlusion = True
    return plant


def shoot(plant, size, view, width, height, path):
    """One picture. The plant stands on the lower edge of it."""
    scene = bpy.context.scene
    if scene.camera is None:
        scene.camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
        scene.collection.objects.link(scene.camera)
        scene.camera.data.type = "ORTHO"
        scene.camera.data.clip_end = 200
    tall, wide = size
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.camera.data.sensor_fit = "VERTICAL"
    scene.camera.data.ortho_scale = tall
    turn = math.tau * view / VIEWS
    scene.camera.matrix_world = (Matrix.Rotation(turn, 4, "Z")
                                 @ Matrix.Translation((0, -60, tall / 2))
                                 @ Matrix.Rotation(math.pi / 2, 4, "X"))
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    with OpenEXR.File(path + ".exr", separate_channels=True) as shot:
        channels = {name: channel for part in shot.parts for name, channel in part.channels.items()}
        read = lambda end: next(np.array(c.pixels, dtype=np.float32) for n, c in channels.items() if n.endswith(end))
        alpha = read("Combined.A")
        cover = np.maximum(alpha, 1e-3)
        color = np.stack([read(f"Diffuse Color.{c}") for c in "RGB"], -1)
        through = np.stack([read(f"Transmission Color.{c}") for c in "RGB"], -1)
        color = np.where(through.sum(-1, keepdims=True) > color.sum(-1, keepdims=True), through, color) / cover[..., None]
        normal = np.stack([read(f"Normal.{c}") for c in "XYZ"], -1) / cover[..., None]
        shade = read("Ambient Occlusion.R") / cover
    eye = np.array(scene.camera.matrix_world.to_3x3().inverted())
    normal = normal @ eye.T
    # Leaves seen from behind face away. For the light they count as facing the camera.
    normal[..., 2] = np.abs(normal[..., 2])
    normal /= np.maximum(np.linalg.norm(normal, axis=-1, keepdims=True), 1e-3)
    color *= (0.35 + 0.65 * np.clip(shade, 0, 1))[..., None]
    srgb = np.clip(color, 0, 1) ** (1 / 2.2)
    return srgb, alpha, normal


def spread(picture, alpha, rounds=24):
    """Carry colours outwards into the empty parts, so small mip levels keep no dark rim."""
    known = alpha > 0.25
    result = np.where(known[..., None], picture, 0)
    for _ in range(rounds):
        total, count = np.zeros_like(result), np.zeros(known.shape, dtype=np.float32)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            near = np.roll(known, (dy, dx), (0, 1))
            total += np.where(near[..., None], np.roll(result, (dy, dx), (0, 1)), 0)
            count += near
        fresh = ~known & (count > 0)
        result[fresh] = total[fresh] / count[fresh][:, None]
        known |= fresh
    mean = picture[alpha > 0.5].mean(0) if (alpha > 0.5).any() else 0
    result[~known] = mean
    return result


def main():
    folder, out = Path(sys.argv[1]), Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    book = out / "plants.json"
    sizes = json.loads(book.read_text()) if book.exists() else {}
    for sheet in sys.argv[3:] or SHEETS:
        width, height, plants = SHEETS[sheet]
        colors = np.zeros((height * len(plants), width * VIEWS, 4), np.float32)
        normals = np.zeros((height * len(plants), width * VIEWS, 3), np.float32)
        sizes[sheet] = []
        for row, (name, thing) in enumerate(plants):
            plant = stage(folder, name, thing)
            points = np.empty(len(plant.data.vertices) * 3, np.float32)
            plant.data.vertices.foreach_get("co", points)
            points = points.reshape(-1, 3) * np.array(plant.scale)
            reach = float(np.quantile(np.linalg.norm(points[:, :2], axis=1), 0.9995)) * 1.03
            tall = max(float(points[:, 2].max()) * 1.02, 2 * reach * height / width)
            for view in range(VIEWS):
                color, alpha, normal = shoot(plant, (tall, 2 * reach), view, width, height,
                                             tempfile.gettempdir() + f"/{sheet}")
                there = (slice(row * height, (row + 1) * height), slice(view * width, (view + 1) * width))
                colors[there] = np.concatenate([spread(color, alpha), alpha[..., None]], -1)
                normals[there] = spread(normal, alpha) * 0.5 + 0.5
            sizes[sheet].append([round(tall * width / height, 3), round(tall, 3), round(float(points[:, 2].max()), 3)])
            print("PLANT", thing, sizes[sheet][-1], flush=True)
        Image.fromarray((np.clip(colors, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(
            out / f"{sheet}_color.webp", quality=90, method=6, exact=True)
        Image.fromarray((np.clip(normals, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB").save(
            out / f"{sheet}_normal.webp", quality=88, method=6)
        book.write_text(json.dumps(sizes, indent=1) + "\n")


main()
