# Code style and checks

Use typed GDScript and keep scripts with their feature. Follow the [code principles](principles/code.md).

Run `task format` to format GDScript. Run `task check` to check formatting, lint scripts and GitHub Actions, import the Godot project, and run the headless scenarios. Pull requests run the same check.

The [route scenarios](../game/tests/test_short_coast.gd) check track data, lane positions and road collision. The [driving scenarios](../game/tests/test_arcade_driving.gd) check steering, braking, nitro, recovery and reaching the finish. Use `task run` for a manual drive to assess handling and camera feel.

Add automated checks with the features they cover. Write end-to-end scenarios in Given, When and Then form so a reader can see the starting state, the action and the expected result.
