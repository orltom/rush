# Pacific Rush

[![Build and tests](https://github.com/orltom/rush/actions/workflows/ci.yml/badge.svg)](../../actions/workflows/ci.yml)
[![Code license: MIT](https://img.shields.io/badge/code-MIT-blue)](LICENSE.md)
[![Media and docs license: CC BY 4.0](https://img.shields.io/badge/media%20%26%20docs-CC%20BY%204.0-lightgrey)](LICENSE.md)

Pacific Rush is a Godot arcade racer from a three-day hobby experiment. Could I build a playable game with two cloud AI coding agents in parallel, coordinating their work from my phone and stepping in only when needed?

Pick one of three sports cars and race five rivals through Pacific Highway, Alpine Pass or Red Canyon.

![Pacific Rush gameplay on Pacific Highway](docs/media/pacific-highway.jpg)

## Game evolution

![28-second development montage showing the test course, first race, full grid, coastal scenery, car selection and three full-length tracks](docs/media/pacific-rush-evolution.gif)

## The experiment

I had no game development experience. I used Claude Code on the web and Codex Cloud with different AI models, and managed the work through their mobile apps.

Before coding, I prepared [ADRs](docs/adr/) (short records of technical decisions), [design principles](docs/principles/) (rules for how the game should play, look and be built), an [architecture overview](docs/ARCHITECTURE.md), and [work packages](../../issues) with clear goals and checks. Would that preparation help the agents make good decisions on their own, or get in their way?

I used Given/When/Then tests to check the race flow. The [experiment notes](docs/EXPERIMENT.md) describe what we tried. I'll add my own assessment after reviewing the experiment.

## Download and play

When a build is published, download the Linux `.tar.gz` or macOS `.zip` under **Assets** on the [Releases page](../../releases). Extract the whole archive. On Linux, run `./PacificRush` alongside its `.pck` file. On macOS, open `PacificRush.app`.

- **Menu:** use the arrow keys to choose a car and track. Press **Enter** to race. **G** changes graphics quality, **R** changes resolution mode, **F11** toggles fullscreen and **N** toggles sound.
- **Race:** use **WASD** or the **arrow keys** to drive, **Shift** for nitro, **Space** for the handbrake and **Esc** to pause.

The game runs offline and keeps settings and the ten best times for each track on your device. The 3D view targets at least 1920 × 1080 pixels.

## Repository

```text
.
├── .github/workflows/  # GitHub Actions
├── docs/               # Requirements, ADRs and design principles
├── game/               # Godot project
│   ├── race/           # Race flow, rivals and traffic
│   ├── tracks/         # Routes and scenery
│   ├── ui/             # Menus
│   ├── vehicles/       # Car models and driving physics
│   └── tests/          # Automated game checks
├── licenses/           # License texts
├── scripts/            # Setup and checks
├── tools/blender/      # Asset generators
└── Taskfile.yml        # Development commands
```

See the [requirements](docs/REQUIREMENTS.md), [development plan](docs/DEVELOPMENT_PLAN.md) and [storybook](docs/STORYBOOK.md).

## Run from source

### Requirements

- [Python 3](https://www.python.org/downloads/) with `venv` support
- [Go Task](https://taskfile.dev/docs/installation) (the `task` command)
- [direnv](https://direnv.net/docs/installation.html) with its shell hook enabled

From the repository root:

```sh
direnv allow
task setup
task run
```

The tasks fetch the pinned development tools.

## Contributing

Bug reports, ideas, examples, documentation and code are welcome. Use [GitHub Issues](../../issues) and see the [project guidelines](AGENTS.md) before opening a pull request.

## License

See [Licensing](LICENSE.md) for the code and media terms, [Third-party notices](THIRD_PARTY_NOTICES.md) for bundled components, and [Sound credits](docs/SOUND_CREDITS.md) for audio attribution.
