class_name RaceDirector
extends RefCounted
## Owns the grid, countdown, race clock and result. Cars share the same driving model.

enum Phase { COUNTDOWN, RACING, FINISHED }

const COUNTDOWN_S := 3.0
const RIVAL_COUNT := 5
const GRID_SPACING_M := 8.0
const REAR_GRID_M := 4.0

var road: TrackQuery
var phase := Phase.COUNTDOWN
var countdown_s := COUNTDOWN_S
var time_s := 0.0
var result_rank := 0
var player: RaceEntrant
var traffic: TrafficFlow
var entrants: Array[RaceEntrant] = []


## `offer` lists the cars of the rivals. They take turns through it, so the seed decides only
## how each of them drives.
func _init(
	course: TrackQuery, own: VehicleDefinition, offer: Array[VehicleDefinition], seed_value := 123
) -> void:
	road = course
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var styles := DriverStyle.styles()
	var inner := road.lanes.size() >> 1
	for slot in range(RIVAL_COUNT + 1):
		var profile := own if slot == RIVAL_COUNT else offer[slot % offer.size()]
		var entrant := RaceEntrant.new(VehicleController.new(profile, road))
		var lane := inner - 1 + slot % 2
		entrant.vehicle.distance_m = REAR_GRID_M + (RIVAL_COUNT - slot) * GRID_SPACING_M
		entrant.vehicle.offset_m = road.lanes[lane]
		if slot < RIVAL_COUNT:
			var style := styles[rng.randi_range(0, styles.size() - 1)]
			entrant.driver = AiDriver.new(rng.randi(), style, lane, road)
		entrants.append(entrant)
	player = entrants.back()
	traffic = TrafficFlow.new(road, seed_value)


func advance(delta: float, command: DrivingCommand) -> void:
	if phase == Phase.COUNTDOWN:
		countdown_s = maxf(0.0, countdown_s - delta)
		if countdown_s < 0.000001:
			countdown_s = 0.0
			phase = Phase.RACING
		return
	if phase == Phase.FINISHED:
		return
	time_s += delta
	_drive_field(delta, command)
	_record_finishes()


func rank(entrant: RaceEntrant) -> int:
	var order := entrants.duplicate()
	order.sort_custom(_is_ahead)
	return order.find(entrant) + 1


func _drive_field(delta: float, player_command: DrivingCommand) -> void:
	var cars: Array[VehicleController] = []
	var commands: Array[DrivingCommand] = []
	for entrant in entrants:
		if not entrant.finished():
			cars.append(entrant.vehicle)
	for car in traffic.cars:
		if car.distance_m < road.length_m:
			cars.append(car)
	for entrant in entrants:
		if entrant.finished():
			continue
		var driver := entrant.driver
		commands.append(
			driver.drive(delta, entrant.vehicle, road, cars) if driver else player_command
		)
	for car in traffic.cars:
		if car.distance_m < road.length_m:
			commands.append(traffic.command(car, cars))
	for index in range(cars.size()):
		cars[index].step(commands[index], delta)
	for first in range(cars.size()):
		if cars[first].distance_m >= road.length_m:
			continue
		for second in range(first + 1, cars.size()):
			if cars[second].distance_m < road.length_m:
				cars[first].contact(cars[second])


func _record_finishes() -> void:
	for entrant in entrants:
		if not entrant.finished() and entrant.vehicle.distance_m >= road.length_m:
			entrant.finish_s = time_s
	if player.finished():
		result_rank = rank(player)
		phase = Phase.FINISHED


func _is_ahead(first: RaceEntrant, second: RaceEntrant) -> bool:
	if first.finished() != second.finished():
		return first.finished()
	if first.finished() and first.finish_s != second.finish_s:
		return first.finish_s < second.finish_s
	if not first.finished() and first.vehicle.distance_m != second.vehicle.distance_m:
		return first.vehicle.distance_m > second.vehicle.distance_m
	return entrants.find(first) < entrants.find(second)
