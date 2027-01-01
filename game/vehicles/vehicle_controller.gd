class_name VehicleController
extends RefCounted

const CAPACITY_S := 4.0
const REFILL_S := 20.0
const BOOST_MPS2 := 8.0
const IMPACT_MPS := 10.2
const RESET_S := 1.0
const HALF_WIDTH_M := 1.05

var profile: VehicleDefinition
var track: TrackQuery
var distance_m := 0.0
var offset_m := 0.0
var speed_mps := 0.0
var lateral_mps := 0.0
var steer := 0.0
var nitro_s := CAPACITY_S
var boost := false
var reset_s := 0.0


func _init(vehicle: VehicleDefinition, course: TrackQuery) -> void:
	profile = vehicle
	track = course
	restart()


func restart() -> void:
	distance_m = 4.0
	offset_m = track.lanes[0]
	nitro_s = CAPACITY_S
	reset_s = 0.0
	_stop()


func step(command: DrivingCommand, delta: float) -> void:
	if reset_s > 0.0:
		reset_s = maxf(0.0, reset_s - delta)
		if is_zero_approx(reset_s):
			reset_s = 0.0
			offset_m = track.lanes[track.lanes.size() / 2]
		return
	if distance_m >= track.length_m:
		_stop()
		return
	_update_speed(command, delta)
	_update_steering(command.steer, delta)
	distance_m = minf(track.length_m, distance_m + speed_mps * delta)
	if distance_m == track.length_m:
		_stop()


func _update_speed(command: DrivingCommand, delta: float) -> void:
	var throttle := clampf(command.throttle, 0.0, 1.0)
	var brake := clampf(command.brake, 0.0, 1.0)
	boost = command.nitro and throttle > 0.0 and brake == 0.0 and nitro_s > 0.0
	var boost_time := minf(nitro_s, delta) if boost else 0.0
	if boost:
		nitro_s -= boost_time
	elif not command.nitro:
		nitro_s = minf(CAPACITY_S, nitro_s + CAPACITY_S * delta / REFILL_S)

	var drive := throttle * profile.acceleration_mps2 * clampf(1.0 - speed_mps / 65.0, 0.1, 1.0)
	var resistance := profile.coast_mps2 * (1.0 - throttle) + brake * profile.braking_mps2
	var limit := profile.top_speed_mps + (12.0 if boost else 0.0)
	var next_speed := speed_mps + (drive - resistance) * delta + BOOST_MPS2 * boost_time
	if speed_mps > limit:
		next_speed = minf(next_speed, move_toward(speed_mps, limit, 7.0 * delta))
	speed_mps = clampf(next_speed, 0.0, maxf(limit, speed_mps))


func _update_steering(input_steer: float, delta: float) -> void:
	var target := clampf(input_steer, -1.0, 1.0)
	var response := profile.steer_response * (2.0 if target * steer < 0.0 else 1.0)
	steer = move_toward(steer, target, response * delta)
	var outward := -track.curvature(distance_m) * speed_mps * speed_mps / profile.grip
	var side_speed := steer * speed_mps * 0.40 + outward
	lateral_mps = move_toward(lateral_mps, side_speed, profile.grip * 8.0 * delta)
	var edge := track.half_width_m - HALF_WIDTH_M
	var next_offset := offset_m + lateral_mps * delta
	offset_m = clampf(next_offset, -edge, edge)
	if absf(next_offset) > edge:
		if absf(lateral_mps) >= IMPACT_MPS:
			reset_s = RESET_S
			_stop()
		else:
			speed_mps *= 0.88
			lateral_mps *= -0.3


func _stop() -> void:
	speed_mps = 0.0
	lateral_mps = 0.0
	steer = 0.0
	boost = false
