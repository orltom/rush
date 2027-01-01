class_name FallingRock
extends VehicleController
## A rock that comes down when the race gets close and then blocks a lane. Drivers see it
## like a parked car, so nobody needs to learn anything new to steer around it.

const SETTLE_S := 1.7
## Hitting it faster than this wrecks the car. Below, the car is stopped or thrown aside.
const SMASH_MPS := 13.0
## The share of the radius that is solid. The corners give way.
const SOLID := 0.8
# A car that pushes against a rock slides around it by this much per step.
const GLIDE_M := 0.06
const OUTER_M := 2.0

var radius_m := 1.2:
	set(value):
		radius_m = value
		body_m = Vector2.ONE * value * 2.0 * SOLID
## The side of the slope it comes from.
var from_side := 1.0
## It breaks loose when the player is this many seconds away.
var wake_s := 4.0
## Seconds since it broke loose, below zero while it still hangs in the wall.
var fallen_s := -1.0


func _init(data: VehicleDefinition, station_m: float, lane_m: float, side: float) -> void:
	super(data)
	distance_m = station_m
	offset_m = lane_m
	from_side = side
	radius_m = radius_m


func roll(dt: float) -> void:
	if fallen_s >= 0.0:
		fallen_s += dt


## Where the rock is seen, from 0 up in the wall to 1 at rest on the road.
func progress() -> float:
	return clampf(fallen_s / SETTLE_S, 0.0, 1.0)


## A car runs into it. The rock does not give way.
func strike(car: VehicleController) -> void:
	if fallen_s < SETTLE_S * 0.6 or car.reset_s > 0.0 or car.lift_m > radius_m:
		return
	var x := offset_m - car.offset_m
	var z := distance_m - car.distance_m
	var wide := (CAR_WIDTH + body_m.x) * 0.5
	var long := (CAR_LENGTH + body_m.y) * 0.5
	if absf(x) >= wide or absf(z) >= long:
		return
	var side := 1.0 if x >= 0.0 else -1.0
	if wide - absf(x) < 0.75 or absf(z) < CAR_LENGTH * 0.3:
		# A glancing blow throws the car aside.
		var blow := maxf(2.0, absf(car.lateral_mps))
		car._report(blow + 4.0, Vector2(side * CAR_WIDTH * 0.5, clampf(z, -2.0, 2.0)))
		car.offset_m = offset_m - side * wide
		car.lateral_mps = -side * minf(blow, 5.0)
		car.speed_mps = maxf(0.0, car.speed_mps * 0.82)
		car._knock(-side * 4.0)
	elif car.speed_mps > SMASH_MPS:
		car._crash(car.speed_mps * 0.4, -side * 5.0)
	elif z > 0.0:
		car._report(car.speed_mps, Vector2(x * 0.5, CAR_LENGTH * 0.5))
		car.distance_m = distance_m - long
		car.speed_mps = 0.0
		# Beside a rock at the edge of the road there is only one way round.
		var away := -signf(offset_m) if absf(offset_m) > OUTER_M else -side
		car.offset_m += away * GLIDE_M
