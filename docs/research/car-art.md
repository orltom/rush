# Car art from the chase camera

Judge car models from the angles the player sees most often. In Pacific Rush, rear and rear three-quarter views make the roofline, wheel openings, tail lights, rear glass and plate easy to compare. Give each car a distinct silhouette first. Use roughness, paint, glass and lighting to make the shape readable in motion.

Use Blender for large forms such as fenders, vents and lamp housings. Use baked normal maps or material detail for shallow features such as seams and trim. Check the exported model in Godot because the game lighting, especially at dusk and in the tunnel, determines how much of that detail is visible. [Blender glTF export](https://docs.blender.org/manual/en/latest/addons/import_export/scene_gltf2.html) · [Godot standard materials](https://docs.godotengine.org/en/4.5/tutorials/3d/standard_material_3d.html)

Compare the player car, rivals and traffic under the same lighting. The project feedback favoured darker rear glass when visible seats distracted from the shape, and varied fictional plates that read clearly from behind. Reviewing all cars in the chase camera helps show where a detail works on one model but disappears on another.
