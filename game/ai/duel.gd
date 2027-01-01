class_name Duel
extends RefCounted
## How a driver defends a place against the racers around it: cover the lane, lift in front
## of a car that sits on the bumper, or lean on one that is next to the rail. Any of it costs
## the driver time as well. Every racer is treated alike, whoever drives it.

enum Move { NONE, BLOCK, BRAKE_TEST, SQUEEZE }

const LENGTH := VehicleController.CAR_LENGTH
const WIDTH := VehicleController.CAR_WIDTH
# An attack from behind is seen within this distance.
const SIGHT_M := 34.0
const BUMPER_M := 9.0
const BLOCK_S := 1.1
const BRAKE_TEST_S := 0.45
const SQUEEZE_S := 2.2
# Pause after a move, before the driver thinks of the next one.
const REST_S := Vector2(4.0, 9.0)
# Nobody plays games in a sharp bend, at low speed or on the last metres to the line.
const CALM_BEND := 0.006
const MIN_SPEED_MPS := 28.0
const LINE_M := 120.0

var move := Move.NONE
## Lateral place the driver leans towards while it squeezes another car.
var line_m := 0.0
## The car being squeezed.
var victim: VehicleController
var _rng := RandomNumberGenerator.new()
var _left_s := 0.0
var _rest_s := 3.0


func _init(seed_value: int) -> void:
	_rng.seed = seed_value * 31 + 5


## Decide what to do about the racers nearby. Returns the lane to cover, or -1.
func think(
	dt: float,
	car: VehicleController,
	road: TrackQuery,
	racers: Array[VehicleController],
	style: DriverStyle
) -> int:
	_left_s = maxf(0.0, _left_s - dt)
	_rest_s = maxf(0.0, _rest_s - dt)
	if _left_s > 0.0 and _calm(car, road):
		return -1
	if move != Move.NONE:
		move = Move.NONE
		_rest_s = _rng.randf_range(REST_S.x, REST_S.y)
	if _rest_s > 0.0 or not _calm(car, road):
		return -1
	for other in racers:
		if other == car or other.reset_s > 0.0:
			continue
		var behind := car.distance_m - other.distance_m
		var beside := other.offset_m - car.offset_m
		if absf(behind) < LENGTH * 0.8 and _against_rail(car, other, road):
			if _start(Move.SQUEEZE, style.squeeze, SQUEEZE_S):
				# Lean over until the doors touch, and no further.
				victim = other
				line_m = other.offset_m - signf(beside) * (WIDTH - 1.1)
			return -1
		if behind < LENGTH or behind > SIGHT_M:
			continue
		var closing := other.speed_mps - car.speed_mps
		if absf(beside) < WIDTH * 0.7:
			if behind < LENGTH + BUMPER_M and closing > -1.0:
				_start(Move.BRAKE_TEST, style.brake_test, BRAKE_TEST_S)
				return -1
		elif closing > 1.0:
			var wanted := _lane_of(other, road)
			if absi(wanted - _lane_of(car, road)) == 1 and _start(Move.BLOCK, style.block, BLOCK_S):
				return wanted
	return -1


## Speed that keeps the car level with the one it squeezes.
func pace(car: VehicleController) -> float:
	return maxf(0.0, victim.speed_mps + 0.6 * (victim.distance_m - car.distance_m))


## One throw of the dice per chance. A driver that lets it pass rests a while too.
func _start(kind: Move, chance: float, lasts_s: float) -> bool:
	if _rng.randf() > chance:
		_rest_s = _rng.randf_range(1.5, 3.0)
		return false
	move = kind
	_left_s = lasts_s
	return true


func _calm(car: VehicleController, road: TrackQuery) -> bool:
	return (
		car.speed_mps > MIN_SPEED_MPS
		and absf(road.curvature(car.distance_m + 20.0)) < CALM_BEND
		and road.length_m - car.distance_m > LINE_M
	)


## The other car is in the outermost lane, with this one on its open side.
func _against_rail(car: VehicleController, other: VehicleController, road: TrackQuery) -> bool:
	var beside := other.offset_m - car.offset_m
	var rail := road.edge_at(other.distance_m, other.offset_m) - absf(other.offset_m)
	return (
		signf(beside) == signf(other.offset_m)
		and rail < 4.0
		and absf(beside) > WIDTH * 0.9
		and absf(beside) < WIDTH + 3.4
	)


func _lane_of(car: VehicleController, road: TrackQuery) -> int:
	var best := 0
	for index in range(road.lanes.size()):
		if absf(road.lanes[index] - car.offset_m) < absf(road.lanes[best] - car.offset_m):
			best = index
	return best
