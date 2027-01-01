class_name Suspension
extends RefCounted
## The springs of one car, for the picture only. Each corner of the body rides on its own
## spring, so the axles move apart: the tail squats under power, the nose dives under the
## brakes, the body leans out of a bend and a hit lifts the struck end first. It watches
## the car and never changes how it drives.

const Wheel := preload("res://vehicles/models/sport_wheel.gd")
const NAMES: Array[String] = ["FrontLeft", "FrontRight", "RearLeft", "RearRight"]
const GRAVITY := 9.81
## Natural frequency of the front and rear springs. The rear is a little quicker, so both
## ends come to rest together after a bump.
const RATE_HZ := Vector2(1.9, 2.2)
const DAMPING := 0.34
## How far a corner sinks or rises before the wheel stop, in metres.
const BUMP_M := 0.085
const DROOP_M := 0.075
## Travel per m/s² of acceleration along and across the car.
const SQUAT := 0.0026
const LEAN := 0.0032
const FELT_MPS2 := 13.0
## Extra weight on the rear axle while nitro pushes, and the nose that lifts for it.
const NITRO_SQUAT_M := 0.034
const NITRO_RISE_M := 0.014
## Upward speed of the corner nearest to the hardest hit.
const HOP_MPS := 3.9
## Share of a side hit that reaches the axle further away from it.
const FAR_AXLE := 0.22

## Height of each corner over its rest, in the order of NAMES.
var travel := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
## Which end of the car a wreck throws up first: 1 the nose, -1 the tail.
var lead := -1.0
## True after a hit on the side. The axles then leave the road one after the other.
var from_side := false
var _speed := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _last_mps := 0.0
var _last_lateral := 0.0
var _push := 0.0


func advance(dt: float, car: VehicleController, curvature: float) -> void:
	if car.reset_s > 0.0:
		rest()
		return
	var pace := car.speed_mps
	var along := clampf((pace - _last_mps) / dt, -FELT_MPS2, FELT_MPS2)
	var across := (car.lateral_mps - _last_lateral) / dt + curvature * pace * pace
	_last_mps = pace
	_last_lateral = car.lateral_mps
	# Arcade grip pulls far harder than real tyres. The springs feel a believable share.
	across = FELT_MPS2 * tanh(across / (FELT_MPS2 * 1.6))
	_push = move_toward(_push, 1.0 if car.boost else 0.0, dt * 5.0)
	var soft := 1.0 / car.profile.ride_stiffness
	for corner in range(4):
		var front := corner < 2
		var side := -1.0 if corner % 2 == 0 else 1.0
		var target := along * SQUAT * (1.0 if front else -1.0)
		# Steering right throws the weight to the left, so the left side sinks.
		target += across * LEAN * side
		target += _push * (NITRO_RISE_M if front else -NITRO_SQUAT_M)
		target = clampf(target * soft, -BUMP_M, DROOP_M)
		target += _road(car.distance_m, front, side, pace)
		var rate := TAU * (RATE_HZ.x if front else RATE_HZ.y) * sqrt(car.profile.ride_stiffness)
		var pull := (target - travel[corner]) * rate * rate - 2.0 * DAMPING * rate * _speed[corner]
		# Once a wheel hangs free, only gravity brings that corner down.
		if travel[corner] > DROOP_M:
			pull = -GRAVITY
		_speed[corner] += pull * dt
		travel[corner] += _speed[corner] * dt
		if travel[corner] < -BUMP_M:
			travel[corner] = -BUMP_M
			_speed[corner] = maxf(_speed[corner], 0.0)


## A contact kicks the corners. `at` is the contact point: x to the right, y ahead.
func hit(strength_mps: float, at: Vector2, yaw: float) -> void:
	var kick := HOP_MPS * pow(clampf(strength_mps / VehicleController.WRECK_MPS, 0.0, 1.0), 0.8)
	from_side = absf(at.x) >= VehicleController.CAR_WIDTH * 0.5 - 0.01
	if not from_side:
		# The struck end dips and the other one comes up.
		lead = -1.0
		for corner in range(4):
			var end := 1.0 if corner < 2 else -1.0
			_speed[corner] += kick * (-0.35 if end * at.y > 0.0 else 0.6)
		return
	var side := signf(at.x)
	# A rail touches the corner the car points or slides into it with, not its middle.
	var end := clampf(at.y * 1.2 + yaw * side * 7.0, -1.0, 1.0)
	lead = 1.0 if end >= 0.0 else -1.0
	for corner in range(4):
		var near := (corner < 2) == (lead > 0.0)
		var struck := (corner % 2 == 1) == (side > 0.0)
		var share := 1.0 if near else FAR_AXLE
		_speed[corner] += kick * share * (1.0 if struck else 0.15)


## The car comes down after a flight and sinks into its springs.
func land(strength_mps: float) -> void:
	for corner in range(4):
		_speed[corner] -= minf(strength_mps * 0.6, 3.6)


func rest() -> void:
	travel.fill(0.0)
	_speed.fill(0.0)
	_last_mps = 0.0
	_last_lateral = 0.0
	_push = 0.0


## The body over its wheels: heave, pitch and roll of the four corners.
func body() -> Transform3D:
	var nose := (travel[0] + travel[1]) * 0.5
	var tail := (travel[2] + travel[3]) * 0.5
	var left := (travel[0] + travel[2]) * 0.5
	var right := (travel[1] + travel[3]) * 0.5
	var pitch := atan((nose - tail) / (Wheel.AXLES.y - Wheel.AXLES.x))
	var roll := atan((right - left) / (Wheel.CENTER_X * 2.0))
	return Transform3D(
		Basis.from_euler(Vector3(pitch, 0, roll)), Vector3(0, (nose + tail) * 0.5, 0)
	)


## Keep the wheels on the road while the body moves above them. A wheel only leaves the
## road when its corner has risen further than the spring reaches.
func set_wheels(car: Node3D, steer_angle: float) -> void:
	var pose := body()
	var back := pose.affine_inverse()
	for corner in range(4):
		var wheel := car.get_node_or_null(NAMES[corner]) as Node3D
		if wheel == null:
			continue
		var front := corner < 2
		var side := -1.0 if corner % 2 == 0 else 1.0
		var hub := Vector3(
			Wheel.CENTER_X * side, Wheel.RADIUS, Wheel.AXLES.x if front else Wheel.AXLES.y
		)
		hub.y += maxf(0.0, (pose * hub).y - hub.y - DROOP_M)
		var turn := Basis(Vector3.UP, steer_angle if front else 0.0)
		wheel.transform = back * Transform3D(turn, hub)
	var shadow := car.get_node_or_null("Contact") as Node3D
	if shadow:
		shadow.transform = back * Transform3D(Basis(), Vector3(0, 0.035, 0))


## Coarse asphalt keeps the body alive at speed. The rear axle meets the same bump later.
func _road(distance_m: float, front: bool, side: float, pace: float) -> float:
	var at := distance_m - (Wheel.AXLES.x if front else Wheel.AXLES.y)
	var wave := sin(at * 0.43 + side * 0.9) + 0.6 * sin(at * 0.97 + side * 2.1)
	return 0.0035 * smoothstep(8.0, 45.0, pace) * wave
