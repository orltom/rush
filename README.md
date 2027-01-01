# Pacific Rush

[![Build and tests](https://github.com/orltom/rush/actions/workflows/ci.yml/badge.svg)](https://github.com/orltom/rush/actions/workflows/ci.yml)
[![Code license: MIT](https://img.shields.io/badge/code-MIT-blue)](LICENSE.md)
[![Media and docs license: CC BY 4.0](https://img.shields.io/badge/media%20%26%20docs-CC%20BY%204.0-lightgrey)](LICENSE.md)

Pacific Rush is a personal hobby project. This Godot arcade racer grew out of a three-day experiment with Claude Code and ChatGPT Cloud. The experiment asked how far someone without game development experience could get with AI, a project plan, architecture decisions and design principles.

See the [requirements](docs/REQUIREMENTS.md), [architecture](docs/ARCHITECTURE.md), [storybook](docs/STORYBOOK.md), [development plan](docs/DEVELOPMENT_PLAN.md) and [research notes](docs/research/). The [experiment notes](docs/EXPERIMENT.md) describe how the game took shape.

## Development setup

On Linux x86_64 or Apple Silicon macOS, install Python 3 with venv support. The bootstrap script fetches the pinned Task binary.

```sh
scripts/bootstrap task
.tools/task setup
.tools/task check
```

Run `.tools/task run` to play.

- **Menu:** choose a row with up and down, and change it with left and right. Pick one of three cars and one of three tracks: Pacific Highway, Alpine Pass or Red Canyon. Press Enter to race against five rivals. G changes the graphics preset, R the resolution mode, F11 fullscreen and N the sound.
- **Race:** use WASD or the arrow keys to steer, accelerate and brake. Hold Shift for nitro and Space for the handbrake. Esc pauses the race and opens the pause menu.

The game keeps your settings and the ten best times of each track on your device. The 3D view needs a window of at least 1920 × 1080 pixels.

If you use direnv, run `direnv allow` to put the local tools on your path. See [code style and checks](docs/CODE_STYLE.md).

Run `task package` to make a package for your system in `build/`. Unpack it and start `PacificRush` on Linux or `PacificRush.app` on macOS. The macOS app is not notarized, so macOS asks before the first start.

See [Licensing](LICENSE.md) for the code and media terms, [Third-party notices](THIRD_PARTY_NOTICES.md) and [Sound credits](docs/SOUND_CREDITS.md) for the authors of the sounds.
