# Architecture

Godot will run the game, including input, simulation, rendering, audio and menus. Blender will be used to author art. Godot will import the exported models and textures.

| Component | Interface |
| --- | --- |
| Input and rivals | Send the same driving commands to the vehicle controller. |
| Track and car catalogs | Supply validated definitions with stable IDs to the race. |
| Track | Share road geometry and lane data with vehicles, rivals and scenery. |
| Race and vehicle simulation | Handle the grid, clock, standings, result and car motion. |
| Presentation | Read race and vehicle state to show the camera, HUD, audio and effects. |
| Local profile | Save settings and best times on the device. Use safe defaults if the save cannot be read. |

Start with one short course and one car. Add cars and tracks through the catalogs as their issues are reached.
