class_name RaceDirector
extends RefCounted
## Owns the rules of one race: grid, countdown, clock, contacts, ranking and result.
## Civilian traffic shares the road but is no part of grid, ranking or result.
## It steps every car with the shared vehicle model. It never alters what a car can do.

enum Phase { COUNTDOWN, RACING, FINISHED }

const COUNTDOWN_S := 3.0
const GRID_SPACING_M := 8.0
# Finished rivals brake on the road that continues behind the line.
const RUNOFF_M := 70.0

var road: TrackQuery
var phase := Phase.COUNTDOWN
var countdown_s := COUNTDOWN_S
var time_s := 0.0
## Grid order, pole position first. The player takes the last slot.
var entrants: Array[RaceEntrant] = []
var rock_fall: RockFall
var player: RaceEntrant
## Civilian cars on the course. Empty without traffic.
var traffic: TrafficFlow
## Final position of the player. Zero until the player crosses the line.
var result_rank := 0
## Drives the player's car on behind the line. It has no part in the race.
var _pilot := AiDriver.new(0)
var _result: Array[RaceEntrant] = []


func _init(
	track: TrackQuery,
	own: VehicleDefinition,
	rivals: Array[VehicleDefinition],
	seed_value: int,
	civilians := 0
) -> void:
	road = track
	traffic = TrafficFlow.new(track, seed_value, civilians)
	var styles := _shuffled_styles(seed_value)
	for index in range(rivals.size()):
		var style := styles[index % styles.size()]
		var driver := AiDriver.new(seed_value * 31 + index, style)
		var car := VehicleController.new(rivals[index])
		entrants.append(RaceEntrant.new("Rival %d" % (index + 1), car, driver))
	player = RaceEntrant.new("You", VehicleController.new(own))
	entrants.append(player)
	rock_fall = RockFall.new(road, seed_value)
	place_on_grid()


## The seed decides which driving style each rival gets.
func _shuffled_styles(seed_value: int) -> Array[DriverStyle]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var styles := DriverStyle.styles()
	for index in range(styles.size() - 1, 0, -1):
		var other := rng.randi_range(0, index)
		var held := styles[index]
		styles[index] = styles[other]
		styles[other] = held
	return styles


## Rows are one car apart and alternate between the two inner lanes.
func place_on_grid() -> void:
	var inner := road.definition.lane_count / 2
	for slot in range(entrants.size()):
		var car := entrants[slot].vehicle
		car.distance_m = (entrants.size() - 1 - slot) * GRID_SPACING_M
		car.offset_m = road.lanes[inner - 1 + slot % 2]


func advance(dt: float, command: DrivingCommand) -> void:
	if phase == Phase.COUNTDOWN:
		countdown_s -= dt
		if countdown_s <= 0.000001:
			countdown_s = 0.0
			phase = Phase.RACING
		# The grid waits for GO. Traffic further up the road keeps rolling.
		var cars := _road_users()
		_move_traffic(dt, cars, _traffic_commands(cars))
		return
	if phase == Phase.FINISHED:
		return
	time_s += dt
	_drive(dt, command)
	_resolve_contacts()
	_record_finishes()


## Let the cars roll on behind the line for the picture. The result, the clock and the
## order stay as they were when the player finished.
func roll_out(dt: float) -> void:
	if phase != Phase.FINISHED:
		return
	var command := _pilot.drive(dt, player.vehicle, road, _road_users())
	command.throttle = 0.0
	command.brake = 0.3
	command.nitro = false
	_drive(dt, command)
	_resolve_contacts()


## Position in the race, one for the leader. Finishers rank by time, the rest by progress.
func rank(entrant: RaceEntrant) -> int:
	return standings().find(entrant) + 1


func standings() -> Array[RaceEntrant]:
	if not _result.is_empty():
		return _result.duplicate()
	var order := entrants.duplicate()
	order.sort_custom(_is_ahead)
	return order


func _is_ahead(first: RaceEntrant, second: RaceEntrant) -> bool:
	if first.finished() != second.finished():
		return first.finished()
	if first.finished() and first.finish_s != second.finish_s:
		return first.finish_s < second.finish_s
	if not first.finished() and first.vehicle.distance_m != second.vehicle.distance_m:
		return first.vehicle.distance_m > second.vehicle.distance_m
	# Equal progress keeps the grid order.
	return entrants.find(first) < entrants.find(second)


func _on_track(entrant: RaceEntrant) -> bool:
	return entrant.vehicle.distance_m < road.length_m + RUNOFF_M


func _drive(dt: float, command: DrivingCommand) -> void:
	var cars := _road_users()
	# Every driver decides on the same state before any car moves.
	var commands: Array[DrivingCommand] = []
	for entrant in entrants:
		commands.append(_command(dt, entrant, command, cars))
	var civil := _traffic_commands(cars)
	for index in range(entrants.size()):
		if _on_track(entrants[index]):
			entrants[index].vehicle.advance(dt, commands[index], road, cars)
	_move_traffic(dt, cars, civil)
	rock_fall.advance(dt, player.vehicle.distance_m, player.vehicle.speed_mps)


## How far the first racer is.
func _first_m() -> float:
	var first := 0.0
	for entrant in entrants:
		first = maxf(first, entrant.vehicle.distance_m)
	return first


## Every car a driver has to reckon with: the racers on the course and the traffic.
func _road_users() -> Array[VehicleController]:
	var cars: Array[VehicleController] = []
	for entrant in entrants:
		if _on_track(entrant):
			cars.append(entrant.vehicle)
	cars.append_array(traffic.cars)
	var last_m := INF
	for car in cars:
		last_m = minf(last_m, car.distance_m)
	cars.append_array(rock_fall.on_road(last_m))
	return cars


func _traffic_commands(cars: Array[VehicleController]) -> Array[DrivingCommand]:
	var commands: Array[DrivingCommand] = []
	for car in traffic.cars:
		commands.append(traffic.command(car, cars))
	return commands


func _move_traffic(
	dt: float, cars: Array[VehicleController], commands: Array[DrivingCommand]
) -> void:
	var last_m := INF
	var first_m := 0.0
	for entrant in entrants:
		last_m = minf(last_m, entrant.vehicle.distance_m)
		first_m = maxf(first_m, entrant.vehicle.distance_m)
	for index in range(commands.size()):
		traffic.cars[index].advance(dt, commands[index], road, cars)
	traffic.retire(road.length_m + RUNOFF_M, last_m)
	traffic.wake(first_m)


func _command(
	dt: float, entrant: RaceEntrant, own: DrivingCommand, cars: Array[VehicleController]
) -> DrivingCommand:
	if entrant == player:
		return own
	var racers: Array[VehicleController] = []
	for other in entrants:
		if other != entrant and _on_track(other) and not other.finished():
			racers.append(other.vehicle)
	entrant.driver.behind_m = _first_m() - entrant.vehicle.distance_m
	var drive := entrant.driver.drive(dt, entrant.vehicle, road, cars, racers)
	if entrant.finished():
		# Past the line a rival brakes to a stop, but keeps steering along the road.
		drive.throttle = 0.0
		drive.brake = 1.0
		drive.nitro = false
	return drive


func _resolve_contacts() -> void:
	for first in range(entrants.size()):
		for second in range(first + 1, entrants.size()):
			if _on_track(entrants[first]) and _on_track(entrants[second]):
				entrants[first].vehicle.contact(entrants[second].vehicle)
	for entrant in entrants:
		if _on_track(entrant):
			rock_fall.strike(entrant.vehicle)
	var civilians := traffic.cars
	for index in range(civilians.size()):
		for entrant in entrants:
			if _on_track(entrant):
				entrant.vehicle.contact(civilians[index])
		for other in range(index + 1, civilians.size()):
			civilians[index].contact(civilians[other])


func _record_finishes() -> void:
	for entrant in entrants:
		var car := entrant.vehicle
		if not entrant.finished() and car.distance_m >= road.length_m and car.reset_s == 0:
			entrant.finish_s = time_s
	if player.finished():
		# The result is final the moment the player crosses the line.
		_result = standings()
		result_rank = rank(player)
		phase = Phase.FINISHED
