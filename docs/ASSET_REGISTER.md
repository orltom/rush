# Asset register

Third-party material used in the game. See the [project license](../LICENSE.md) for original work.

| Asset or use | Source | Terms and changes |
| --- | --- | --- |
| Asphalt texture | Rob Tuytel, Poly Haven 2020, [Khronos license metadata](https://github.com/KhronosGroup/glTF-Sample-Assets/blob/6927e3f720516e33929f0361d564a2c075f4b3d2/Models/TrafficCone/metadata.json), [Original](https://github.com/KhronosGroup/glTF-Sample-Assets/blob/6927e3f720516e33929f0361d564a2c075f4b3d2/Models/TrafficCone/glTF/asphalt_02_diff_1k.jpg) | [CC0 1.0](../licenses/CC0-1.0.txt). The shader uses only the green channel as a mask. SHA-256 `1aa5ce99f58a625c71d48cfc3e68b65ca85ccb00f39e045c0a928608a0ea25ed`. |
| Car, tyre, wind, nitro and impact sounds | [Sound credits](SOUND_CREDITS.md) and [source manifest](../tools/audio/sources.json) | CC BY 4.0, CC BY 3.0 and CC0. The [preparation script](../tools/audio/prepare_samples.py) edits and mixes the samples. |
| Town surfaces | Poly Haven: [painted_plaster_wall](https://polyhaven.com/a/painted_plaster_wall) (Amal Kumar), [rustic_stone_wall_02](https://polyhaven.com/a/rustic_stone_wall_02) (Amal Kumar), [sandstone_blocks_05](https://polyhaven.com/a/sandstone_blocks_05) (Rob Tuytel), [clay_roof_tiles_02](https://polyhaven.com/a/clay_roof_tiles_02) (Amal Kumar), [roof_slates_03](https://polyhaven.com/a/roof_slates_03) (Rob Tuytel), [weathered_brown_planks](https://polyhaven.com/a/weathered_brown_planks) (Dimitrios Savva, Rico Cilliers), [distressed_painted_planks](https://polyhaven.com/a/distressed_painted_planks) (Rob Tuytel), [cobblestone_floor_08](https://polyhaven.com/a/cobblestone_floor_08) (Rob Tuytel), [corrugated_iron_02](https://polyhaven.com/a/corrugated_iron_02) (Jenelle van Heerden, Sergej Majboroda), [worn_corrugated_iron](https://polyhaven.com/a/worn_corrugated_iron) (Jenelle van Heerden, Dimitrios Savva), [white_plaster_02](https://polyhaven.com/a/white_plaster_02) (Rob Tuytel) | [CC0 1.0](../licenses/CC0-1.0.txt). The [texture script](../tools/blender/scenery/surfaces.py) packs the maps into three atlases. SHA-256 prefixes: `c97f3012` (ARM), `e3c2afa5` (albedo), `70eece34` (normal). |
| Ground beside the road | Poly Haven: marble_cliff_03, marble_cliff_05, cliff_side, aerial_rocks_02, rocky_terrain_02, rocks_ground_02, dry_ground_rocks, grass_ground, red_laterite_soil_stones and snow_02 | [CC0 1.0](../licenses/CC0-1.0.txt). Packed with the [texture script](../tools/blender/scenery/surfaces.py). |
| Plants | Poly Haven models listed in [plants.py](../tools/blender/scenery/plants.py) | [CC0 1.0](../licenses/CC0-1.0.txt). Rendered from eight angles. |
| Rocks | Poly Haven models listed in [rocks.py](../tools/blender/scenery/rocks.py) | [CC0 1.0](../licenses/CC0-1.0.txt). Simplified geometry and 1K textures. |
| Lettering on the billboards | [Montserrat](https://github.com/google/fonts/tree/main/ofl/montserrat) in [posters.py](../tools/blender/scenery/posters.py) | SIL OFL 1.1 applies to the font. The image contains rendered text. The font file is not part of this project. |
| Text on the plates and badges of everyday cars | DejaVu Sans Bold in the [export script](../tools/blender/everyday_cars/export.py) | [DejaVu Fonts terms](https://dejavu-fonts.github.io/License.html). The images contain rendered text. The font file is not part of this project. |

The music of Pacific Highway and the countdown, GO and finish signals are original work. Their scripts are in [tools/audio](../tools/audio/).

The coastal kit, gull and sloop are original models for Pacific Rush. Their Blender sources and export manifests are in [tools/blender](../tools/blender/).

## Original vehicles and images

Balanced, Power and Handling are original designs. So are the estate and the van in traffic, all plates, names and badges. The [sports car tools](../tools/blender/sports_cars/README.md) build the three bodies, the plates and the selection images. The [everyday car tools](../tools/blender/everyday_cars/README.md) build the traffic. Each folder has a manifest with checksums. The towns, harbours, bridge, billboards and the title picture are original as well. Their [scenery tools](../tools/blender/scenery/README.md) combine them with the photographed surfaces above. The approval to share the designs is tracked in [issue #13](https://github.com/orltom/rush/issues/13).
