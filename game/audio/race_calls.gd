class_name RaceCalls
extends AudioStreamPlayer
## The signals of a race: one tone per count, a brighter one for GO and a chord at the end.

const COUNT := preload("res://audio/count.wav")
const GO := preload("res://audio/go.wav")
const FINISH := preload("res://audio/finish.wav")

var _shown := 0


func _init() -> void:
	bus = &"Effects"
	volume_db = -7.0


func reset() -> void:
	_shown = 0


## The number on screen: 3, 2, 1. It sounds once each time it changes.
func count(number: int) -> void:
	if number != _shown and number > 0:
		_say(COUNT)
	_shown = number


func go() -> void:
	_say(GO)


func finish() -> void:
	_say(FINISH)


func _say(call: AudioStream) -> void:
	stream = call
	play()
