class_name TrafficFlow
extends RefCounted
## Occasional civilian cars that travel with the race. They are no race entrants: they
## hold no grid slot, have no rank and no finish time. They drive with the shared
## vehicle model through DrivingCommand, so racers meet them through the same contact
## rules and the same view of other cars as they meet each other.

const CAR_PATH := "res://race/traffic/civilian.tres"
# The first car starts this far ahead of the grid, the others follow at this pitch.
const FIRST_M := 150.0
const PITCH_M := 70.0
const SCATTER_M := 24.0
# A long road carries one such group per stretch of this length. A group waits until the
# race comes this close, so it is neither met in a bunch nor computed out of sight.
const GROUP_PITCH_M := 1500.0
const WAKE_M := 600.0
# Cars are neither placed nor kept close to the finish line or far behind the race.
const FINISH_MARGIN_M := 60.0
const BEHIND_M := 140.0
const CRUISE_MPS := Vector2(21.0, 27.0)
# On a long road paces differ more, and drivers change lanes now and then.
const LONG_ROAD_M := 2000.0
const LONG_CRUISE_MPS := Vector2(17.0, 32.0)
const CHANGE_EVERY_S := Vector2(5.0, 14.0)
const CHANGE_MPS := 1.7
const CHANGE_AHEAD_M := 24.0
const CHANGE_BEHIND_M := 34.0
const HEADWAY_S := 1.2
const GAP_M := 8.0
const TURN_OFF_M := 260.0
# Drivers leave a lane that ends within this distance and slow down if they cannot.
const MERGE_M := 260.0
const MERGE_MPS := 13.0
const NO_TRAFFIC_M := 700.0

## Every car of the fixture, in the order it was placed. The order never changes.
var fleet: Array[VehicleController] = []
## The cars that are on the road right now. Those further up wait in `_ahead`.
var cars: Array[VehicleController] = []
var _ahead: Array[VehicleController] = []
var _lanes: Dictionary[VehicleController, float] = {}
var _cruise: Dictionary[VehicleController, float] = {}
# When a driver next thinks about another lane, in seconds of driving, and a seed for it.
var _change_at: Dictionary[VehicleController, float] = {}
var _habit: Dictionary[VehicleController, int] = {}
var _target: Dictionary[VehicleController, float] = {}
var _lanes_of_road: Array[float] = []
var _road: TrackQuery
# Nobody but the racers takes the broken bridge. Traffic turns off this far before it.
var _turn_off: Array[float] = []


## The seed fixes place, lane and pace of every car. In each group one lane stays free of
## traffic, so there is a way past wherever the cars are.
func _init(road: TrackQuery, seed_value: int, count: int) -> void:
	var definition := load(CAR_PATH) as VehicleDefinition
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 17
	_road = road
	# A lane that comes and goes is left to the racers.
	_lanes_of_road = road.lanes.slice(0, road.definition.lane_count)
	for gap in road.gaps:
		_turn_off.append(gap.x - TURN_OFF_M)
	for place in road.rockfalls:
		_turn_off.append(place - TURN_OFF_M)
	var is_long := road.length_m > LONG_ROAD_M
	var paces := LONG_CRUISE_MPS if is_long else CRUISE_MPS
	var group_m := 0.0
	# A long road belongs to the race. Everyday cars come one at a time.
	var per_group := 1 if is_long else mini(count, _lanes_of_road.size() - 1)
	while group_m + FIRST_M <= road.length_m - FINISH_MARGIN_M:
		var free_lane := rng.randi_range(0, _lanes_of_road.size() - 1)
		for index in range(mini(count, per_group)):
			var distance := group_m + FIRST_M + index * PITCH_M + rng.randf_range(0.0, SCATTER_M)
			var lane := rng.randi_range(0, _lanes_of_road.size() - 2)
			var cruise := rng.randf_range(paces.x, paces.y)
			if distance > road.length_m - FINISH_MARGIN_M or _near_gap(road, distance):
				continue
			var car := VehicleController.new(definition)
			car.distance_m = distance
			lane += int(lane >= free_lane)
			if road.lane_left(lane, distance, MERGE_M) < INF:
				lane -= 1
			car.offset_m = road.lanes[lane]
			car.speed_mps = cruise
			_lanes[car] = car.offset_m
			_cruise[car] = cruise
			if is_long:
				_change_at[car] = rng.randf_range(CHANGE_EVERY_S.x, CHANGE_EVERY_S.y)
				_habit[car] = rng.randi()
			fleet.append(car)
			if group_m == 0.0:
				cars.append(car)
			else:
				_ahead.append(car)
		if not is_long:
			break
		group_m += GROUP_PITCH_M


static func _near_gap(road: TrackQuery, distance_m: float) -> bool:
	for gap in road.gaps:
		if distance_m > gap.x - NO_TRAFFIC_M and distance_m < gap.y + 40.0:
			return true
	for place in road.rockfalls:
		if distance_m > place - NO_TRAFFIC_M and distance_m < place + 80.0:
			return true
	return false


## Let the cars roll that the first racer is getting close to.
func wake(first_racer_m: float) -> void:
	while not _ahead.is_empty() and _ahead[0].distance_m < first_racer_m + WAKE_M:
		cars.append(_ahead.pop_front())


## What a civilian driver does: hold the lane and the pace, and slow down behind a
## slower car instead of running into it.
func command(car: VehicleController, others: Array[VehicleController]) -> DrivingCommand:
	var pace := _cruise[car]
	if _change_at.has(car):
		_think_about_lanes(car, others)
		if not _target.has(car) and _lane_ends(car):
			pace = minf(pace, MERGE_MPS)
	for other in others:
		var gap := other.distance_m - car.distance_m - VehicleController.CAR_LENGTH
		var beside := absf(other.offset_m - car.offset_m) >= VehicleController.CAR_WIDTH + 0.4
		if other == car or beside or gap < -VehicleController.CAR_LENGTH:
			continue
		if gap < GAP_M + car.speed_mps * HEADWAY_S:
			pace = minf(pace, other.speed_mps if gap > GAP_M else 0.0)
	var drive := DrivingCommand.new()
	drive.throttle = clampf((pace - car.speed_mps) * 0.3, 0.0, 1.0)
	drive.brake = clampf((car.speed_mps - pace - 1.0) * 0.3, 0.0, 1.0)
	drive.steer = clampf((_lanes[car] - car.offset_m) * 0.22, -1.0, 1.0)
	return drive


## Now and then a driver moves to a neighbouring lane, but only when nobody is close there.
## The move is slow, so everybody sees it coming.
func _think_about_lanes(car: VehicleController, others: Array[VehicleController]) -> void:
	if _target.has(car):
		_lanes[car] = move_toward(_lanes[car], _target[car], CHANGE_MPS / 60.0)
		if _lanes[car] == _target[car]:
			_target.erase(car)
		return
	var ends := _lane_ends(car)
	if car.reset_s > 0.0 or car.time_s < _change_at[car] and not ends:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = _habit[car]
	_habit[car] = rng.randi()
	_change_at[car] = car.time_s + rng.randf_range(CHANGE_EVERY_S.x, CHANGE_EVERY_S.y)
	var index := _lanes_of_road.find(_lanes[car])
	var next := index + (1 if rng.randf() < 0.5 else -1)
	if ends:
		next = index - 1
	if index < 0 or next < 0 or next >= _lanes_of_road.size():
		return
	if _road.lane_left(next, car.distance_m, MERGE_M) < INF:
		return
	for other in others:
		var gap := other.distance_m - car.distance_m
		var near := absf(other.offset_m - _lanes_of_road[next]) < VehicleController.CAR_WIDTH + 0.8
		if other != car and near and gap > -CHANGE_BEHIND_M and gap < CHANGE_AHEAD_M:
			return
	_target[car] = _lanes_of_road[next]


func _lane_ends(car: VehicleController) -> bool:
	var index := _lanes_of_road.find(_lanes[car])
	return index > 0 and _road.lane_left(index, car.distance_m, MERGE_M) < INF


## Take cars off the road that left the course or fell far behind the last racer.
## Both happen out of reach of every racer.
func retire(leave_m: float, last_racer_m: float) -> void:
	for car: VehicleController in cars.duplicate():
		if _turn_off.any(func(at: float) -> bool: return absf(car.distance_m - at) < 20.0):
			cars.erase(car)
		elif car.distance_m >= leave_m or car.distance_m < last_racer_m - BEHIND_M:
			cars.erase(car)
