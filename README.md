# Pacific Rush

[![Build and tests](https://github.com/orltom/rush/actions/workflows/ci.yml/badge.svg)](../../actions/workflows/ci.yml)
[![Code license: MIT](https://img.shields.io/badge/code-MIT-blue)](LICENSE.md)
[![Media and docs license: CC BY 4.0](https://img.shields.io/badge/media%20%26%20docs-CC%20BY%204.0-lightgrey)](LICENSE.md)

Pacific Rush is a Godot arcade racer I built through 100% vibe coding in a three-day hobby experiment. Could I get two cloud AI coding agents to build a playable game in parallel while I coordinated their work from my phone?

Pick one of three sports cars and race five rivals through Pacific Highway, Alpine Pass or Red Canyon.

![Pacific Rush gameplay on Pacific Highway](docs/media/pacific-highway.jpg)

## Game evolution

![28-second development montage showing the test course, first race, full grid, coastal scenery, car selection and three full-length tracks](docs/media/pacific-rush-evolution.gif)

## The experiment

Game development was new territory for me. I used Claude Code on the web and Codex Cloud with different AI models, and managed the work through their mobile apps.

Before coding, I prepared [ADRs](docs/adr/) (short records of technical decisions), [design principles](docs/principles/) (rules for how the game should play, look and be built), an [architecture overview](docs/ARCHITECTURE.md), and [work packages](../../issues) with clear goals and checks. Would that preparation help the agents make good decisions on their own, or get in their way?

The agents did all the coding. During implementation, I focused on three things: checking the race flow with Given/When/Then integration tests, reviewing the code, and playing the game myself. The [experiment notes](docs/EXPERIMENT.md) describe what we tried.

### What I learned

- **I would write fewer, shorter ADRs and principles.** When I gave the agents too many detailed rules, we spent time going back and forth over decisions that had little impact on the game. Next time I’d keep the written guidance focused on decisions that matter to the implementation.
- **Research and discussion before coding helped me most.** Upfront planning took hours. The most valuable part for me was asking the agents to research options and discussing the trade-offs with them before they wrote code.
- **Clear working agreements made feedback fast.** Claude and Codex could work on separate tasks and push changes early. I could playtest and give feedback while they kept going, and they only paused when they needed a decision from me.
- **Working in the cloud was convenient.** Running builds and tests remotely felt slower than running them locally, but I could check progress and steer the work from my phone. Being able to check in from anywhere also made it harder to switch off.
- **Visual references helped me work with little game engine knowledge.** I described what I wanted using examples and comparisons. I was surprised by how well the agents translated them into changes to the game and how much of the Blender work they handled on their own.
- **Code structure needed a separate review.** I sometimes had to ask for a second pass to check whether the code belonged in the right components and whether the interfaces between them made sense, even after a change played well.
- **The agents helped manage the project.** They turned discussions into GitHub issues, broke work into smaller tasks and kept the project board up to date.

These are my impressions from one project. I don’t know how much the ADRs, design principles or work packages each contributed to the result.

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
