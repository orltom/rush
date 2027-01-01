class_name NameEntry
extends RefCounted
## Typing a name with the keyboard. The last name is offered, and the first letter typed
## replaces it, so several people can take turns without deleting.

const LONGEST := 12
const NOBODY := "PLAYER"

var text := ""
var open := false
var _fresh := true


func start(name_now: String) -> void:
	text = name_now
	open = true
	_fresh = true


## Returns whether the key belonged to the name. Enter and Escape close the entry.
func take(key: InputEventKey) -> bool:
	if not open:
		return false
	match key.keycode:
		KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE:
			open = false
		KEY_BACKSPACE:
			text = "" if _fresh else text.left(-1)
			_fresh = false
		_:
			var letter := clean(char(key.unicode)) if key.unicode > 32 else ""
			if key.unicode == 32 and not _fresh and text != "":
				letter = " "
			if letter != "" and (_fresh or text.length() < LONGEST):
				text = letter if _fresh else text + letter
				_fresh = false
	return true


## Letters of any language, digits and a few signs, in capitals and not too long.
static func clean(raw: String) -> String:
	var kept := ""
	for letter in raw.to_upper():
		var is_letter := letter.to_lower() != letter or letter.is_valid_int()
		if is_letter or letter in " -_.":
			kept += letter
	return kept.strip_edges().left(LONGEST)


## What goes into the list, also if nothing was typed.
func result() -> String:
	var name_now := clean(text)
	return name_now if name_now != "" else NOBODY
