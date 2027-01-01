# Verification in an AI-assisted game project

Pacific Rush used ADRs, design principles and a project plan to give AI agents a shared starting point. Behaviour-driven scenarios made gameplay expectations concrete. For example, a race should reach the result screen when the player finishes and allow another race to start. An automated replay can check that sequence on every change. [Project experiment](../EXPERIMENT.md) · [Development checkpoints](../DEVELOPMENT_PLAN.md)

Project checks and package checks serve different purposes. `task check` runs checks against the project. `task release` runs the project checks, builds the package and runs an automated test using the unpacked executable. This exercises the exported files and launch path that players receive. A checksum can then verify the downloaded archive against the one built by CI. [Package build issue](https://github.com/orltom/rush/issues/14)

Use manual play for questions the replay cannot answer, such as whether steering feels responsive, traffic is easy to read at dusk, or rival behaviour feels fair over a full race. Check frame rate and memory on the hardware you care about. Keep those observations separate from automated results so the evidence is clear.

The experiment shows what this workflow produced in three days. It did not compare the same task with and without upfront documentation, so the experiment cannot isolate how much time the planning saved.
