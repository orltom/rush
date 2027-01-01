# Asset register

Third-party material used in the game. See the [project license](../LICENSE.md) for original work.

| Asset or use | Source | Terms and changes |
| --- | --- | --- |
| Asphalt texture | Rob Tuytel, Poly Haven 2020, [Khronos license metadata](https://github.com/KhronosGroup/glTF-Sample-Assets/blob/6927e3f720516e33929f0361d564a2c075f4b3d2/Models/TrafficCone/metadata.json), [Original](https://github.com/KhronosGroup/glTF-Sample-Assets/blob/6927e3f720516e33929f0361d564a2c075f4b3d2/Models/TrafficCone/glTF/asphalt_02_diff_1k.jpg) | [CC0 1.0](../licenses/CC0-1.0.txt). The shader uses only the green channel as a mask. SHA-256 `1aa5ce99f58a625c71d48cfc3e68b65ca85ccb00f39e045c0a928608a0ea25ed`. |
| Car, tyre, wind, nitro and impact sounds | [Sound credits](SOUND_CREDITS.md) and [source manifest](../tools/audio/sources.json) | CC BY 4.0, CC BY 3.0 and CC0. The [preparation script](../tools/audio/prepare_samples.py) edits and mixes the samples. |
| Text on the plates and badges of everyday cars | DejaVu Sans Bold in the [export script](../tools/blender/everyday_cars/export.py) | [DejaVu Fonts terms](https://dejavu-fonts.github.io/License.html). The images contain rendered text. The font file is not part of this project. |

The music of the short coast and the countdown, GO and finish signals are original work. Their scripts are in [tools/audio](../tools/audio/).

The coastal kit, gull and sloop are original models for Pacific Rush. Their Blender sources and export manifests are in [tools/blender](../tools/blender/).

## Original vehicles and images

Balanced, Power and Handling are original designs. So are the estate and the van in traffic, all plates, names and badges. The [sports car tools](../tools/blender/sports_cars/README.md) build the three bodies, the plates and the selection images. The [everyday car tools](../tools/blender/everyday_cars/README.md) build the traffic. Each folder has a manifest with checksums. The approval to share the designs is tracked in [issue #13](https://github.com/orltom/rush/issues/13).
