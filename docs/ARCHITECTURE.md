# Architecture

## From Blender to Godot

Blender is used to author cars, buildings and scenery. The scripts in
[tools/blender](../tools/blender/) generate models and textures. Godot
imports the exported GLB files and images. Godot runs the game, including
input, simulation, rendering, audio and menus. Players only need the
packaged game.

## Game components

This table describes the target architecture. The short course currently has
three cars to choose from, five rivals, civilian traffic, sound and keyboard controls.

| Component | Interface |
| --- | --- |
| Track and car catalogs | Provide validated `TrackDefinition` and `VehicleDefinition` resources with stable IDs. The selection screen passes the chosen resources to the race. |
| Input and AI | Produce a `DrivingCommand` for steering, throttle, brake and other controls. The vehicle controller consumes the same command from each source. |
| Track | `TrackQuery` gives physics, AI and scenery the same road geometry and lane layout. |
| Simulation | `VehicleController` advances the car. The race director owns the grid, race clock, ranking and result. |
| Presentation | `CarView` shows one car from its definition and follows its controller. The camera, models, audio and HUD read simulation state and show it to the player. |
| Local profile | Stores settings and best times on the device. The game uses safe defaults if it cannot read the save. |

Add a car through a `VehicleDefinition` and an entry in `VehicleCatalog`, and a
track in the same way once the track catalog exists. Add an input source
by supplying a driving command. Each extension uses the existing race and
vehicle logic. See the [ADRs](adr/) for the decisions behind these interfaces.

## Build and release

CI calls the same tasks as a developer. Pull requests run `task check`.
Native packaging, tests of the unpacked game and publication are covered by
the [release package issue](https://github.com/orltom/rush/issues/14).
