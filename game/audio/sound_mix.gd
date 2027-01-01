class_name SoundMix
extends RefCounted
## Volumes and mute for this session. The player changes them with the keyboard.

const VOLUME_STEPS := 10

## Volumes in steps from 0 to VOLUME_STEPS.
var music := 7
var effects := 7
var muted := false


func apply() -> void:
	_set_bus(&"Music", music)
	_set_bus(&"Effects", effects)
	AudioServer.set_bus_mute(0, muted)


## Returns true when the key belongs to the sound controls.
func handle(event: InputEvent) -> bool:
	if event.is_action_pressed("mute"):
		muted = not muted
	elif event.is_action_pressed("music_down", true):
		music = maxi(music - 1, 0)
	elif event.is_action_pressed("music_up", true):
		music = mini(music + 1, VOLUME_STEPS)
	elif event.is_action_pressed("effects_down", true):
		effects = maxi(effects - 1, 0)
	elif event.is_action_pressed("effects_up", true):
		effects = mini(effects + 1, VOLUME_STEPS)
	else:
		return false
	apply()
	return true


func summary() -> String:
	return (
		"1/2: music %d   3/4: effects %d   N: sound %s" % [music, effects, "off" if muted else "on"]
	)


func _set_bus(bus_name: StringName, steps: int) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	var share := float(steps) / VOLUME_STEPS
	AudioServer.set_bus_volume_linear(bus, share * share)
	AudioServer.set_bus_mute(bus, steps == 0)
