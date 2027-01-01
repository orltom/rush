class_name KeyboardInput
extends RefCounted

## Digits are bound by position, so they work on every layout and while Shift fires nitro.
const SOUND_KEYS := {
	"music_down": KEY_1,
	"music_up": KEY_2,
	"effects_down": KEY_3,
	"effects_up": KEY_4,
}


static func bind_keys() -> void:
	var bindings := {
		"throttle": [KEY_W, KEY_UP],
		"brake": [KEY_S, KEY_DOWN],
		"nitro": [KEY_SHIFT],
		"restart": [KEY_R],
		"handbrake": [KEY_SPACE],
		"mute": [KEY_N],
		"left": [KEY_A, KEY_LEFT],
		"right": [KEY_D, KEY_RIGHT],
	}
	for action: String in bindings:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: int in bindings[action]:
			var event := InputEventKey.new()
			event.keycode = key
			InputMap.action_add_event(action, event)
	for action: String in SOUND_KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var event := InputEventKey.new()
		event.physical_keycode = SOUND_KEYS[action]
		InputMap.action_add_event(action, event)


static func read() -> DrivingCommand:
	var command := DrivingCommand.new()
	command.handbrake = Input.is_action_pressed("handbrake")
	command.nitro = Input.is_action_pressed("nitro")
	command.steer = Input.get_axis("left", "right")
	command.throttle = Input.get_action_strength("throttle")
	command.brake = Input.get_action_strength("brake")
	return command
