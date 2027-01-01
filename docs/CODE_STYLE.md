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

Pull requests that only change files in `docs/` or Markdown files skip the automated game checks.

## Integration tests

Name the scenario after the situation in the game. Use **Given** for the setup,
**When** for the action and **Then** for the observable result. In seeded
scenarios, keep the seed loop separate from the checks. Check ongoing behaviour
at the relevant physics step. Helpers can prepare the setup while the main
action and assertions stay visible.

`task test` runs the [component scenarios](../game/tests/integration/) side by side. They
cover handling at 30 and 120 steps per second, crashes, rivals, traffic, road sections,
body motion, sound, the catalogs and the picture settings. Use `task test CASE=crash` for
a single one.

`task drives` runs whole races. The [long track scenarios](../game/tests/integration/test_long_track.gd)
drive every long track with each car and check the race time, the road, the land and the
buildings. The [selection scenarios](../game/tests/integration/test_selection.gd) cover the
menu, settings, best times and a damaged save.

`task check` runs both. Every case gets a user folder of its own, and
[scripts/verify](../scripts/verify) also fails on engine errors in the log. The short coast
track is a fixture for these checks and is not offered to players. `task soak` drives 100
seeded races and is not part of CI.

## End-to-end tests

[SliceReplay](../game/ui/slice_replay.gd) plays the real game from launch to exit. It sends
key events and reads the game state, so it follows the same rules as a player. The cases
`slice` and `slice30` run it with `task check`. The
case `artifact` runs it from an unpacked package, see `task package`.

Add a regression test when a bug or a risk shows up. Headless tests prove the game
flow. Check picture, sound and performance on a device and record them separately.
