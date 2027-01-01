# Pacific Rush

[![Build and tests](https://github.com/orltom/rush/actions/workflows/ci.yml/badge.svg)](../../actions/workflows/ci.yml)
[![Code license: MIT](https://img.shields.io/badge/code-MIT-blue)](LICENSE.md)
[![Media and docs license: CC BY 4.0](https://img.shields.io/badge/media%20%26%20docs-CC%20BY%204.0-lightgrey)](LICENSE.md)

Pacific Rush is a personal hobby project and a 3D arcade racer built with Godot. Pick one of three sports cars and race five rivals through Pacific Highway, Alpine Pass or Red Canyon.

![Pacific Rush gameplay on Pacific Highway](docs/media/pacific-highway.jpg)

[Watch the game evolve in 28 seconds](docs/media/pacific-rush-evolution.mp4), from the test road and first playable race to three full-length tracks.

## The experiment

How far could I get in three days of vibe coding with no game development experience? I wanted to see if I could run different AI models in parallel with Claude Code on the web and Codex Cloud, manage the work remotely through the mobile apps, and step in only when needed.

Before coding, I prepared [ADRs](docs/adr/) (short records of technical decisions), [design principles](docs/principles/) (rules for how the game should play, look and be built), an [architecture overview](docs/ARCHITECTURE.md), and [work packages](../../issues) with clear goals and checks. Would that preparation help the agents make good decisions on their own, or get in their way?

I used Given/When/Then tests to check the race flow. The [experiment notes](docs/EXPERIMENT.md) describe what we tried. I'll add my own assessment after reviewing the experiment.

## Download and play

When a build is published, download the Linux `.tar.gz` or macOS `.zip` from [Releases](../../releases). Extract the whole archive. On Linux, run `./PacificRush` alongside its `.pck` file. On macOS, open `PacificRush.app`.

- **Menu:** use the arrow keys to choose a car and track. Press **Enter** to race. **G** changes graphics quality, **R** changes resolution mode, **F11** toggles fullscreen and **N** toggles sound.
- **Race:** use **WASD** or the **arrow keys** to drive, **Shift** for nitro, **Space** for the handbrake and **Esc** to pause.

The game runs offline and keeps settings and the ten best times for each track on your device. The 3D view targets at least 1920 × 1080 pixels.

## Repository

`game/` contains the Godot project and tests, `tools/blender/` the asset generators, and `scripts/` the setup and check tools. See the [requirements](docs/REQUIREMENTS.md), [development plan](docs/DEVELOPMENT_PLAN.md) and [storybook](docs/STORYBOOK.md).

## Contributing

Bug reports, ideas, examples, documentation and code are welcome. Use [GitHub Issues](../../issues) and see the [project guidelines](AGENTS.md) before opening a pull request.

## Run from source

On Linux x86-64 or Apple Silicon macOS, install Python 3 with venv support and run these commands from the repository root. The tasks fetch the pinned tools.

```sh
scripts/bootstrap task
.tools/task setup
.tools/task run
```

Use `.tools/task check` to run the project checks.

If you use direnv, run `direnv allow` to put the local tools on your path. See [code style and checks](docs/CODE_STYLE.md).

Run `task package` to make a package for your system in `build/`. Unpack it and start `PacificRush` on Linux or `PacificRush.app` on macOS. The macOS app is not notarized, so macOS asks before the first start.

See [Licensing](LICENSE.md) for the code and media terms, [Third-party notices](THIRD_PARTY_NOTICES.md) and [Sound credits](docs/SOUND_CREDITS.md) for the authors of the sounds.
