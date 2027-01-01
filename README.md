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

Run `.tools/task run` and pick a car with A and D or the left and right arrow keys. Press Enter to start a short race against five rivals. Watch for slower civilian traffic. After finishing, pick another car if you like and press Enter to race again. Use WASD or the arrow keys to steer, accelerate and brake. Hold Shift for nitro, use Space for the handbrake, and press R to restart.

Press 1 and 2 to turn the music down and up, 3 and 4 for the effects, and N to mute the game. The bottom of the screen shows the current values.

If you use direnv, run `direnv allow` to put the local tools on your path. See [code style and checks](docs/CODE_STYLE.md).

See [Licensing](LICENSE.md) for the code and media terms and [Sound credits](docs/SOUND_CREDITS.md) for the authors of the sounds.
