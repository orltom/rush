# Coastal scenery details

## Regenerate the gull

From the repository root use the Blender 4.5.9 LTS Linux authoring build in
[Roadside kit](../roadside_kit/README.md) or its official Python module. No Blender
installation is needed for the game, import, tests or CI.

```sh
python3.11 -m venv /tmp/gull-venv
/tmp/gull-venv/bin/python -m pip install bpy==4.5.9
/tmp/gull-venv/bin/python tools/blender/coastal_details/export.py
.tools/godot --headless --path game --import
```

The [CPython 3.11 Linux wheel](https://pypi.org/project/bpy/4.5.9/#files)
has SHA-256 `0bca32fe0658388f5ef669631220d7147fc2544bb0103a0042603519552b6b6a`.
Compare the regenerated GLB with the checked-in manifest. The metres-based
lofts share an origin at the shoulders. Blender +Y becomes Godot −Z.
Keep the names Left and Right, which Godot uses as wing pivots.
The GLB includes simple colour assignments for inspection in Blender.
Godot supplies one dark silhouette material at this viewing distance.

## Regenerate the sloop

Use the same pinned Blender Python environment as for the gull. Run
`python tools/blender/coastal_details/sloop.py` from the repository root, then import
the game. The generator writes `sloop.glb` and `sloop.json`. Keep the Sloop
mesh at the origin, with the waterline at Blender Z = 0. One vertex colour
layer carries the hull stripes, cabin glass and sail panels. The sails are
open curved surfaces so the Godot material renders both sides.
