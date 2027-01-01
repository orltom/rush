# Code principles

| ID | Principle |
| --- | --- |
| DP01 | Test the riskiest assumption early. Use small experiments before committing to expensive work. |
| DP02 | Build the simplest solution that meets the current need. Add an abstraction when a real second use calls for it. |
| DP03 | Give each rule one home. Derive lanes, collisions and reset points from the same track data. |
| DP04 | Group files by feature. Use small typed interfaces and compose scenes from parts. Put only shared dependencies in `shared/`. |
| DP05 | Add tracks and cars through validated catalogs with stable IDs. Add input through adapters. |
| DP06 | Run formatting, lint and Godot import checks locally and in CI. Follow the [code style](../CODE_STYLE.md). |
| DP07 | Test behaviour and likely regressions. Record headless, visual and hardware results separately. |
| DP08 | Profile on the target device before tuning. Use the budgets in the [requirements](../REQUIREMENTS.md). |
| DP10 | Keep the game offline and portable. Pin tools and dependencies and record the build revision. |
| DP11 | Check provenance, rights, cost and access early. Use the minimum permissions and keep credentials out of the repository. |
| DP12 | Make small, reversible changes. Report what you tested and what still needs review in the issue. |
| DP13 | Agree on interfaces and file ownership before working in parallel. Use separate branches and one integration lead. |
| DP14 | Use readable, typed code with clear names and units. Keep changes focused on the task. |
