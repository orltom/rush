# Coastal roadside kit

`export.py` generates the roadside kit for the 180–280 m study section of the
Pacific Coast and exports it for Godot. The script is the source. No `.blend`
file is kept. The game, `task setup`, `task check` and CI never call Blender.
They use the committed files in `game/tracks/pacific_coast/art/roadside_kit/`.

## Regenerate

Use Blender 4.5.9 LTS. The script refuses other versions. The official
Linux x64 archive has this SHA-256:

    dcdc3eca6c9825bb35a8033b689c053f3cb5a9b0cd2a61b2eac2a49436b4ad3d  blender-4.5.9-linux-x64.tar.xz

Download it from <https://download.blender.org/release/Blender4.5/>, verify
the checksum and unpack it outside Git, for example into `.tools/`. Run
from the repository root:

```sh
blender --background --factory-startup --python-exit-code 1 \
  --python tools/blender/roadside_kit/export.py
```

The export takes about 45 seconds on a 22-thread laptop CPU. It writes
`coast_kit.glb` and `road_detail.png` and updates `manifest.json` next to
this file. Run `task check` afterwards so Godot reimports both files.

## Verify a second export

```sh
blender --background --factory-startup --python-exit-code 1 \
  --python tools/blender/roadside_kit/export.py -- --out /tmp/roadside-kit-second
diff tools/blender/roadside_kit/manifest.json /tmp/roadside-kit-second/manifest.json
sha256sum game/tracks/pacific_coast/art/roadside_kit/coast_kit.glb /tmp/roadside-kit-second/coast_kit.glb
```

The manifest lists dimensions, triangle counts, materials and a geometry
hash for each object. On the same machine both files were also identical
byte for byte. Cycles bakes on other CPUs may differ in the last texture bit.

## Contract with Godot

| Item | Value |
| --- | --- |
| Units and axes | Metres, Z up in Blender, converted to Y up on export |
| Origin | On the ground plane. Rocks extend 0.4 to 0.8 m below it |
| Transforms | Applied. Godot scales and rotates instances |
| Objects | Rocks `Boulder`, `Crag`, `Bluff`. Plants `GrassPatch`, `Rosette`, `Scrub`, `Cypress` |
| Materials | `RockBoulder`, `RockCrag`, `RockBluff` with colour, OpenGL normal and occlusion-roughness-metallic maps. `CoastFoliage` with linear vertex colours. Godot draws the plants with `foliage.gdshader` |
| Rock textures | 512 px for the boulder, 1024 px for crag and bluff, baked with Cycles from detailed source meshes, embedded in the GLB |
| Road detail | 512 px, tileable. RG normal (OpenGL), B roughness, A tint per stone |
| Rock vertex colours | Linear multipliers. Soil darkens the base, lichen warms the tops. Godot multiplies them with the baked colour |
| Seed | 123 for geometry, placement of details and Cycles |

`coast_kit.glb.import` embeds the textures as Basis Universal so that Godot
does not extract loose copies. `road_detail.png.import` enables mipmaps and
keeps the channels unchanged.

## Change the kit

Shapes and colours are plain Python. `ROCKS` lists the rock models and
`rock_radius` shapes them, `source_material` is the stone that is baked, and
`grass_patch`, `rosette`, `scrub` and `cypress` are the plants. Keep object and material names stable, or update
`roadside_dressing.gd` and the import test together with them.
