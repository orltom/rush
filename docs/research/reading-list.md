# Game development reading list

These sources explain techniques that informed Pacific Rush. Use the Godot 4.5 documentation when checking an API or a renderer feature.

| Topic | What to take from it | Sources |
| --- | --- | --- |
| Prototypes and vertical slices | Test the riskiest part first. Build one short race from start to finish before producing more tracks. | [Vancouver Film School](https://vfs.edu/news/game-development-pipeline-from-first-idea-to-launch-and-beyond) |
| Components and data | Keep input, physics and presentation separate. Describe cars and tracks as data so they can share race logic. | [Component](https://gameprogrammingpatterns.com/component.html) · [Type Object](https://gameprogrammingpatterns.com/type-object.html) |
| Organizing a Godot game | Group scenes and resources by feature. Use typed resources and stable IDs for cars and tracks. | [Project organization](https://docs.godotengine.org/en/4.5/tutorials/best_practices/project_organization.html) · [Scene organization](https://docs.godotengine.org/en/4.5/tutorials/best_practices/scene_organization.html) · [Resources](https://docs.godotengine.org/en/4.5/tutorials/scripting/resources.html) |
| Input | Map keys and controllers to actions. Convert those actions into commands the car understands. | [Godot InputMap](https://docs.godotengine.org/en/4.5/classes/class_inputmap.html) |
| Physics and rendering | Use a fixed physics step and interpolate visible motion. Check behaviour within tolerances across platforms. | [Fix Your Timestep!](https://gafferongames.com/post/fix_your_timestep/) · [Godot physics interpolation](https://docs.godotengine.org/en/4.5/tutorials/physics/interpolation/physics_interpolation_introduction.html) |
| Arcade handling | Try steering, braking and grip on one car before tuning a fleet. Godot documents limitations of its built-in vehicle model. | [Godot VehicleBody3D](https://docs.godotengine.org/en/4.5/classes/class_vehiclebody3d.html) |
| Rendering cost | Measure on the target device. Compare shadows, draw distance and asset detail at the same resolution. | [Godot 3D performance](https://docs.godotengine.org/en/4.5/tutorials/performance/optimizing_3d_performance.html) |
| Further examples | Use the community tutorial list when you need a focused example of a Godot feature. | [Godot tutorials and resources](https://docs.godotengine.org/en/4.5/community/tutorials.html) |
