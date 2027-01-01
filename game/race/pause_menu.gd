class_name PauseMenu
extends VBoxContainer
## What the player can do while the race stands still. Up and down pick a line, Enter
## chooses it.

signal chosen(action: StringName)

const RESUME := &"RESUME"
const RESTART := &"RESTART"
const MAIN_MENU := &"MAIN MENU"
const SOUND := &"SOUND"
const QUIT := &"QUIT"
const PICKED := Color("ffc21a")
const OTHER := Color("f1f3f6")

var actions: Array[StringName] = []
var focus := 0


## Offer only what works here: a race without a menu around it has no way back to one.
func offer(with_menu: bool, with_sound: bool) -> void:
	actions = [RESUME, RESTART]
	if with_menu:
		actions.append(MAIN_MENU)
	if with_sound:
		actions.append(SOUND)
	actions.append(QUIT)
	while get_child_count() < actions.size():
		var line := Label.new()
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_theme_font_size_override("font_size", 46)
		add_child(line)


## Show the lines. The first one is picked whenever the menu opens.
func refresh(open: bool, muted: bool) -> void:
	if open and not visible:
		focus = 0
	visible = open
	for index in range(get_child_count()):
		var line: Label = get_child(index)
		line.visible = index < actions.size()
		if not line.visible:
			continue
		line.text = String(actions[index])
		if actions[index] == SOUND:
			line.text += "  OFF" if muted else "  ON"
		line.add_theme_color_override("font_color", PICKED if index == focus else OTHER)


## Returns whether the key belonged to the menu.
func take(key: Key) -> bool:
	match key:
		KEY_UP, KEY_W:
			focus = posmod(focus - 1, actions.size())
		KEY_DOWN, KEY_S:
			focus = posmod(focus + 1, actions.size())
		KEY_ENTER, KEY_KP_ENTER:
			chosen.emit(actions[focus])
		_:
			return false
	return true
