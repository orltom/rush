# Pacific Rush

Pacific Rush is a personal hobby project. The original Godot arcade racer was built in three days with Claude Code and ChatGPT Cloud. The experiment asked how far someone without game development experience could get with AI, a project plan, architecture decisions and design principles.

This repository ports that game in small steps. See the [requirements](docs/REQUIREMENTS.md), [architecture](docs/ARCHITECTURE.md), [storybook](docs/STORYBOOK.md), [porting plan](docs/RESTART_PLAN.md) and [research notes](docs/research/). The [experiment notes](docs/EXPERIMENT.md) describe what happened in the original project.

## Development setup

On Linux x86_64 or Apple Silicon macOS, install Python 3 with venv support. The bootstrap script fetches the pinned Task binary.

```sh
scripts/bootstrap task
.tools/task setup
.tools/task check
```

If you use direnv, run `direnv allow` to put the local tools on your path. See [code style and checks](docs/CODE_STYLE.md).

See [Licensing](LICENSE.md) for the code and media terms.
