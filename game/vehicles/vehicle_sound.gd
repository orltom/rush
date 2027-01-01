class_name VehicleSound
extends Resource
## The voice of one car as data: its engine loops, its gearbox and how it shifts. The gears
## exist for the ear only. The driving model has none.

## Loops under load and off the throttle, from low to high, recorded at `loop_rpm`.
@export var on_load: Array[AudioStream] = []
@export var off_load: Array[AudioStream] = []
@export var loop_rpm := PackedFloat32Array()
@export var idle_rpm := 900.0
@export var redline_rpm := 7000.0
## The road speed at which each gear reaches the redline.
@export var gear_tops_mps := PackedFloat32Array()
@export var shift_s := 0.14
@export var shift_up: AudioStream
@export var shift_down: AudioStream
## The tail pipe under power, a loop at the middle entry of `loop_rpm`.
@export var exhaust: AudioStream
## Single bangs from the pipe when the throttle closes at high engine speed.
@export var pops: Array[AudioStream] = []
## The balance of this car, 1 is neutral: a loud pipe, a quiet engine or talkative tyres.
@export_range(0.0, 2.0) var engine_gain := 1.0
@export_range(0.0, 2.0) var exhaust_gain := 1.0
@export_range(0.0, 2.0) var pop_gain := 1.0
@export_range(0.0, 2.0) var tyre_gain := 1.0


func validation_error() -> String:
	var count := loop_rpm.size()
	if count == 0 or on_load.size() != count or off_load.size() != count:
		return "Engine loops do not match their speeds"
	if on_load.has(null) or off_load.has(null) or shift_up == null or shift_down == null:
		return "Missing sound"
	if exhaust == null or pops.is_empty() or pops.has(null):
		return "Missing exhaust sound"
	if not _rising(loop_rpm) or not _rising(gear_tops_mps):
		return "Loops and gears must rise"
	return _range_error()


func _range_error() -> String:
	if idle_rpm <= 0.0 or redline_rpm <= idle_rpm or shift_s <= 0.0 or shift_s > 0.5:
		return "Engine speed or shift time out of range"
	for gain: float in [engine_gain, exhaust_gain, pop_gain, tyre_gain]:
		if not is_finite(gain) or gain < 0.0 or gain > 2.0:
			return "Gain out of range"
	return ""


func _rising(values: PackedFloat32Array) -> bool:
	var last := 0.0
	for value in values:
		if not is_finite(value) or value <= last:
			return false
		last = value
	return not values.is_empty()
