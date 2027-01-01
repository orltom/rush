# Sports cars

[export.py](export.py) generates the three bodies in vehicle coordinates and
converts them to Blender coordinates in metres. Godot uses the named
parts at their exported scale. Body provides the surface for rear lights
and trim. Glazing, Carbon*, Seats and Exhaust each use their own material.
The remaining parts share the paint shader. The game provides the wheels,
wheel openings and driving physics.

[plate.py](plate.py) builds the brackets, rolled edges, screws, emblems
and raised letters in millimetres. The six final digits are separate
meshes. Godot picks the digit by grid slot and uses the vertex colours
from the GLB.

Run from the project root with Python 3.11 and bpy 4.5.9 in a separate
environment. Use Godot 4.5.1 and a graphical session for the stills.

```sh
python tools/blender/sports_cars/export.py
python tools/blender/sports_cars/plate.py
python tools/blender/sports_cars/bake.py
.tools/godot --headless --path game --import
.tools/godot --path game --rendering-method gl_compatibility --audio-driver Dummy --script "$PWD/tools/blender/sports_cars/stills.gd"
.tools/godot --headless --path game --import
```

The [manifest](manifest.json) records the Linux wheel checksum and export
checksums. Its geometry counts cover the GLBs before Godot imports them.
The three 480 × 210 PNGs show the catalog cars. Pixel values can differ
between drivers. Update the manifest checksums after changing the exports.

## Plates

| Body | Series | Motif |
| --- | --- | --- |
| Balanced | PACIFIC · PR | Sunset on ivory |
| Power | RIDGE · RG | Mountain ridge on gold |
| Handling | TIDE · TD | Waves on turquoise |

The series follows the body and the number follows the grid slot, even
when two cars have the same body or different paint. The selection image
shows the player's plate, which ends in 1.

## Grille bake

[bake.py](bake.py) uses bpy and NumPy to build a detailed grille with
rolled edges. It projects a ray per pixel for height and normals and
estimates occlusion from the horizon in eight directions. The result is
two linear 256 × 256 RGB tiles in `game/vehicles/materials/`.
The normal map uses +Y up. Red, green and blue in the ORM map store
occlusion, roughness and metalness. The paint shader projects both
mipmapped tiles onto the rear grille in vehicle coordinates. The game
uses only the baked maps.
