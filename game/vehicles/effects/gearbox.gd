class_name Gearbox
extends RefCounted
## Engine speed and gear for the ear, worked out from the road speed. It reads the car and
## never changes how it drives.

const UP_AT := 0.97
## A gear is left downwards once the next lower one would turn at this share of its top.
const DOWN_AT := 0.72
const HOLD_S := 0.2

var voice: VehicleSound
var gear := 0
var rpm := 0.0
## 1 or -1 in the tick of a gear change, otherwise 0.
var shifted := 0
## Time left without drive while the gear changes.
var shift_s := 0.0
var _hold_s := 0.0


func _init(sound: VehicleSound) -> void:
	voice = sound
	rpm = voice.idle_rpm


func advance(dt: float, speed_mps: float, throttle: float) -> void:
	shifted = 0
	shift_s = maxf(0.0, shift_s - dt)
	_hold_s = maxf(0.0, _hold_s - dt)
	var tops := voice.gear_tops_mps
	if _hold_s == 0.0:
		if gear < tops.size() - 1 and speed_mps > tops[gear] * UP_AT:
			_shift(1)
		elif gear > 0 and speed_mps < tops[gear - 1] * DOWN_AT:
			_shift(-1)
	var turning := voice.redline_rpm * speed_mps / tops[gear]
	# Below walking pace the clutch slips, so the engine answers the throttle on its own.
	var free := lerpf(voice.idle_rpm, voice.redline_rpm * 0.55, throttle)
	var slip := 1.0 - smoothstep(2.0, 9.0, speed_mps) if gear == 0 else 0.0
	var target := clampf(
		lerpf(turning, maxf(turning, free), slip), voice.idle_rpm, voice.redline_rpm * 1.02
	)
	rpm = lerpf(rpm, target, 1.0 - exp(-dt * (22.0 if gear > 0 else 12.0)))


func _shift(step: int) -> void:
	gear += step
	shifted = step
	shift_s = voice.shift_s
	_hold_s = HOLD_S
