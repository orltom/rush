# Code style and checks

Use typed GDScript and keep scripts with their feature. Follow the [code principles](principles/code.md).

Run `task format` to format GDScript. Run `task check` to check formatting, lint scripts and GitHub Actions, import the Godot project, and test the short coastal route in headless mode. Pull requests run the same check.

Add automated checks with the features they cover. Write end-to-end scenarios in Given, When and Then form so a reader can see the starting state, the action and the expected result.
