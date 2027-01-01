# Code style and checks

Follow the [Godot GDScript style guide](https://docs.godotengine.org/en/4.5/tutorials/scripting/gdscript/gdscript_styleguide.html)
and the [code principles](principles/code.md).

| Area | Convention |
| --- | --- |
| Files, folders, functions, variables and signals | `snake_case` |
| Classes, node types and enums | `PascalCase` |
| Constants and enum members | `UPPER_SNAKE_CASE` |
| Formatting | Use tabs in GDScript. Keep UTF-8, LF and a final newline. |
| Types | Type public interfaces and data. Infer local types where clear. Avoid blanket use of `Variant` in core interfaces. |
| Language | Write code, comments, test output, tasks, workflows, README, ADRs, Conventional Commits and PRs in English. |
| Units | Use SI in physics and km/h in the UI. Include units in names such as `speed_mps` where useful. |
| Configuration | Keep car and track tuning in their definitions. Give reusable values clear names. |
| Structure | Write focused functions and small public interfaces. Use comments to explain why. |
| Errors | Validate data at module boundaries, log useful context and recover safely from invalid settings. |

Keep formatting changes scoped to the project sources. Document any necessary
exception for a generated or third-party file.

## Checks

Use `task format` to format code locally and `task check` to run the
same checks as CI. The project pins gdformat and gdlint (gdtoolkit 4.5.0),
actionlint 1.7.9 and Godot 4.5.1 for the import check. Python and linters are development
tools. See [Taskfile.yml](../Taskfile.yml) and [requirements.txt](../scripts/requirements.txt).

CI reports format, lint and import failures without fixing files. Validate
the failure path with an isolated case that returns a nonzero exit code.
Keep any compatibility exceptions narrow and documented. Use quick checks
for routine changes and verify native packages and artifact E2E before a
release. The owner merges through a pull request after the required checks
and approvals pass.

## Integration tests

Name the scenario after the situation in the game. Use **Given** for the setup,
**When** for the action and **Then** for the observable result. In seeded
scenarios, keep the seed loop separate from the checks. Check ongoing behaviour
at the relevant physics step. Helpers can prepare the setup while the main
action and assertions stay visible.

The [route scenarios](../game/tests/test_short_coast.gd) check track data,
lane positions and road collision. The [driving scenarios](../game/tests/test_arcade_driving.gd)
check steering, braking, nitro, recovery and reaching the finish. The [race field scenarios](../game/tests/test_race_field.gd) check seeded rivals,
traffic, overtaking and car contact. The [body motion scenarios](../game/tests/test_body_motion.gd)
check suspension, drift and chase camera recovery. The [coastal look scenarios](../game/tests/test_coastal_look.gd)
check that the tunnel and ridge load and dusk resets on retry. The [race audio scenarios](../game/tests/test_race_audio.gd)
check which sounds an event plays, the volume and mute keys, and that the music
keeps playing. The [car scenarios](../game/tests/test_cars.gd) check that the three
cars drive, look and sound different, that the menu picks the right one, and that
racers and traffic follow the light. These scenarios run headless with `task check`.

## End-to-end tests

The [short race replay](../game/tests/test_short_race.gd) sends key events
through the same input path as the player. It checks the start menu, countdown,
finish result and retry. It runs headless with `task check`.
The [release package checks](https://github.com/orltom/rush/issues/14) will
run an automated replay from the unpacked build.

Add a regression test when a bug or a risk shows up. Headless tests prove the game
flow. Check picture, sound and performance on a device and record them separately.
