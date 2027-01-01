# Everyday cars

[export.py](export.py) generates the estate and the delivery van that drive as
civilian traffic. The hull is what the side, front and plan outlines have in
common. Glass, lamps, seams, trim and plates are drawn on the same outlines and
projected onto the hull. All shapes, names and drawings are original.

The export needs Blender's Python module 5.2.6, Pillow, NumPy and the DejaVu Sans
Bold font. Run from the project root:

```sh
python tools/blender/everyday_cars/export.py game/vehicles/models/everyday
.tools/godot --headless --path game --import
```

It writes one GLB and two textures per car. `look` holds the colour and, in its
alpha, the share of body paint. `kind` holds roughness, glass, glow and metal. The
game adds the wheels and picks paint and roof load from the fleet in
`everyday_car.gd`.

The [manifest](manifest.json) records the versions, geometry counts and
checksums. A second export on the same machine gave identical files.
