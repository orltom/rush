#!/usr/bin/env python3
"""Fetch photographed surfaces from Poly Haven (CC0) and pack them for a landscape or town.

Usage: surfaces.py <cache folder> <target folder> <town|land>

One picture per kind of map holds all surfaces below each other. Godot imports it as a
texture array, so a whole house needs a single material. Surfaces that get painted in
the game are evened out to a light grey first."""
import hashlib
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 1024
# Asset, whether it is painted in the game, and the size of one tile in metres.
SETS = {
    "town": [
        ("painted_plaster_wall", True, 2.6),
        ("rustic_stone_wall_02", False, 2.0),
        ("sandstone_blocks_05", False, 2.4),
        ("clay_roof_tiles_02", False, 2.6),
        ("roof_slates_03", False, 3.0),
        ("weathered_brown_planks", False, 2.0),
        ("distressed_painted_planks", True, 1.8),
        ("cobblestone_floor_08", False, 2.4),
        ("corrugated_iron_02", True, 2.4),
        ("worn_corrugated_iron", False, 2.4),
        ("white_plaster_02", True, 3.2),
    ],
    # The order is the one of land.gdshader.
    "land": [
        ("marble_cliff_03", False, 9.0),
        ("marble_cliff_05", False, 20.0),
        ("cliff_side", False, 8.0),
        ("aerial_rocks_02", False, 24.0),
        ("rocky_terrain_02", False, 24.0),
        ("rocks_ground_02", False, 3.0),
        ("dry_ground_rocks", False, 5.0),
        ("grass_ground", False, 3.5),
        ("red_laterite_soil_stones", False, 3.0),
        ("snow_02", False, 5.0),
    ],
}
MAPS = {"diff": ("Diffuse",), "normal": ("nor_gl",), "arm": ("arm",)}


def fetch(asset, cache):
    listing = json.loads(subprocess.check_output(
        ["curl", "-sf", "-m", "40", f"https://api.polyhaven.com/files/{asset}"]))
    paths = {}
    for kind, names in MAPS.items():
        entry = next(listing[name] for name in names if name in listing)["1k"]["jpg"]
        target = cache / f"{asset}_{kind}.jpg"
        if not target.exists():
            subprocess.run(["curl", "-sf", "-m", "90", "-o", target, entry["url"]], check=True)
        if hashlib.md5(target.read_bytes()).hexdigest() != entry["md5"]:
            sys.exit(f"{target} does not match the checksum of Poly Haven")
        paths[kind] = target
    return paths


def main():
    cache, target, name = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
    target.mkdir(parents=True, exist_ok=True)
    cache.mkdir(parents=True, exist_ok=True)
    sheets = {kind: [] for kind in MAPS}
    for asset, painted, _ in SETS[name]:
        for kind, path in fetch(asset, cache).items():
            image = Image.open(path).convert("RGB").resize((SIZE, SIZE), Image.LANCZOS)
            if kind == "diff" and painted:
                grey = np.asarray(image.convert("L"), dtype=float)
                even = grey / grey.mean() * 0.74 * 255
                tone = np.asarray(image, dtype=float)
                # Keep a little of the stains, lose the paint of the original.
                mixed = 0.8 * even[..., None] + 0.2 * tone / tone.mean((0, 1)) * 0.74 * 255
                image = Image.fromarray(np.clip(mixed, 0, 255).astype(np.uint8))
            sheets[kind].append(np.asarray(image))
    for kind, rows in sheets.items():
        path = target / f"{name}_{kind}.jpg"
        Image.fromarray(np.concatenate(rows)).save(path, quality=90)
        print(path, f"{path.stat().st_size / 1e6:.1f} MB",
              hashlib.sha256(path.read_bytes()).hexdigest()[:16])


if __name__ == "__main__":
    main()
