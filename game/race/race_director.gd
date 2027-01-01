class_name RaceDirector
extends RefCounted
## Owns the grid, countdown, race clock and result. Cars share the same driving model.

enum Phase { COUNTDOWN, RACING, FINISHED }

const COUNTDOWN_S := 3.0
const FRONT_GRID_M := 10.0
const REAR_GRID_M := 4.0

var road: TrackQuery
var phase := Phase.COUNTDOWN
var countdown_s := COUNTDOWN_S
var time_s := 0.0
var result_rank := 0
var player: RaceEntrant
var rival: RaceEntrant
var entrants: Array[RaceEntrant] = []

var _rival_command := DrivingCommand.new()


func _init(course: TrackQuery, profile: VehicleDefinition) -> void:
	road = course
	rival = RaceEntrant.new(VehicleController.new(profile, road))
	player = RaceEntrant.new(VehicleController.new(profile, road))
	entrants = [rival, player]
	var inner := road.lanes.size() >> 1
	rival.vehicle.distance_m = FRONT_GRID_M
	rival.vehicle.offset_m = road.lanes[inner - 1]
	player.vehicle.distance_m = REAR_GRID_M
	player.vehicle.offset_m = road.lanes[inner]
	_rival_command.throttle = 0.72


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
	player.vehicle.step(command, delta)
	_drive_rival(delta)
	_record_finishes()


func rank(entrant: RaceEntrant) -> int:
	var order := entrants.duplicate()
	order.sort_custom(_is_ahead)
	return order.find(entrant) + 1


func _drive_rival(delta: float) -> void:
	var car := rival.vehicle
	var lane := road.lanes[(road.lanes.size() >> 1) - 1]
	_rival_command.steer = clampf((lane - car.offset_m) * 0.22, -1.0, 1.0)
	car.step(_rival_command, delta)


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
