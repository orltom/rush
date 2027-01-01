# Architecture

## From Blender to Godot

Blender is used to author cars, buildings and scenery. The scripts in
[tools/blender](../tools/blender/) generate models and textures. Godot
imports the exported GLB files and images. Godot runs the game, including
input, simulation, rendering, audio and menus. Players only need the
packaged game.

## Game components

Pacific Highway, Alpine Pass and Red Canyon share these components. They differ in
their sections, landscape and music.

| Component | Interface |
| --- | --- |
| Track and car catalogs | Provide validated `TrackDefinition` and `VehicleDefinition` resources with stable IDs. The selection screen passes the chosen resources to the race. |
| Input and AI | Produce a `DrivingCommand` for steering, throttle, brake and other controls. The vehicle controller consumes the same command from each source. |
| Track | `TrackQuery` gives physics, AI and scenery the same road geometry and lane layout. A long track is a list of `TrackSection` resources. |
| Landscape | Each track names a `CourseView` scene. Land, plants and towns follow from the sections of the track. |
| Simulation | `VehicleController` advances the car. `RaceDirector` owns the grid, race clock, ranking and result. |
| Presentation | The camera, models, audio and HUD read simulation state and show it to the player. |
| Local profile | `LocalProfile` keeps settings and best times in one versioned file under `user://`. It writes a temporary file and then replaces the old one. A file it cannot read is set aside, and the game starts with defaults. |

Add a car through a `VehicleDefinition` and an entry in `VehicleCatalog`, and a
track through a `TrackDefinition` and an entry in `TrackCatalog`. Add an input source
by supplying a driving command. Each extension uses the existing race and
vehicle logic. See the [ADRs](adr/) for the decisions behind these interfaces.

## Build and release

CI calls the same tasks as a developer. Pull requests run `task check`.
`task package` makes the package for the current system and lets the unpacked
game play itself. In a public repository, a version tag such as `v0.1.0` runs all
checks, builds and tests the Linux and macOS packages and then publishes them with their
checksums. If one of them fails, nothing is published.
