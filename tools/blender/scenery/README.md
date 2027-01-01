# Scenery and title picture

These scripts make the towns, ground, plants, rocks and pictures along the long
road. They need Blender's Python module 5.2.6, NumPy and Pillow. `plants.py` also
needs OpenEXR. The game, `task setup`, `task check` and CI use the committed files.

| Script | Makes | From |
| --- | --- | --- |
| [make_town.py](make_town.py) | `tracks/scenery/town/*.glb` | Original models. [kit.py](kit.py) lists every piece. |
| [surfaces.py](surfaces.py) | `town_*.jpg` and `land_*.jpg` | Photographed surfaces from Poly Haven, downloaded and checked |
| [plants.py](plants.py) | `plants/*.webp` and `plants.json` | Scanned plants from Poly Haven, rendered from eight sides |
| [rocks.py](rocks.py) | `rocks/dry.glb` | Scanned rocks from Poly Haven with fewer triangles |
| [portrait.py](portrait.py), [posters.py](posters.py) | `ui/title.jpg` and `posters/posters.jpg` | Our own car models and pictures of the game |

Run them from the project root, for example:

```sh
python tools/blender/scenery/make_town.py game/tracks/scenery/town coast harbour street rest
.tools/godot --headless --path game --import
```

Each script explains its arguments at the top. [preview.py](preview.py) renders
single buildings for a quick look. All brands on the billboards are made up.

The [manifest](manifest.json) records the Blender version and the checksums of the
files. A second run of `make_town.py` on the same machine gave identical files. The
other scripts need the original downloads and were not run again for this check.
Sources and licenses are in the [asset register](../../../docs/ASSET_REGISTER.md).
