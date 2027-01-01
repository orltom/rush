class_name KeyboardInput
extends RefCounted


static func bind_keys() -> void:
	var bindings := {
		"throttle": [KEY_W, KEY_UP],
		"brake": [KEY_S, KEY_DOWN],
		"nitro": [KEY_SHIFT],
		"restart": [KEY_R],
		"handbrake": [KEY_SPACE],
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


static func read() -> DrivingCommand:
	var command := DrivingCommand.new()
	command.handbrake = Input.is_action_pressed("handbrake")
	command.nitro = Input.is_action_pressed("nitro")
	command.steer = Input.get_axis("left", "right")
	command.throttle = Input.get_action_strength("throttle")
	command.brake = Input.get_action_strength("brake")
	return command
