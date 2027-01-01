# Pacific Rush

Pacific Rush is a personal hobby project. This Godot arcade racer grew out of a three-day experiment with Claude Code and ChatGPT Cloud. The experiment asked how far someone without game development experience could get with AI, a project plan, architecture decisions and design principles.

See the [requirements](docs/REQUIREMENTS.md), [architecture](docs/ARCHITECTURE.md), [storybook](docs/STORYBOOK.md), [development plan](docs/DEVELOPMENT_PLAN.md) and [research notes](docs/research/). The [experiment notes](docs/EXPERIMENT.md) describe how the game took shape.

## Development setup

On Linux x86_64 or Apple Silicon macOS, install Python 3 with venv support. The bootstrap script fetches the pinned Task binary.

```sh
scripts/bootstrap task
.tools/task setup
.tools/task check
```

If you use direnv, run `direnv allow` to put the local tools on your path. See [code style and checks](docs/CODE_STYLE.md).

See [Licensing](LICENSE.md) for the code and media terms.
