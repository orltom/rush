extends SceneTree
## 100 automated races across the long tracks, all cars and changing seeds. Every
## race has to end in the planned time with a coherent order and nobody left behind for good.
## It takes about 20 minutes, so `task check` does not run it.

const DT := 1.0 / 60.0
const TRACKS: Array[StringName] = [&"pacific_highway", &"alpine_pass", &"red_canyon"]
const SHORTEST_S := 300.0
const LONGEST_S := 480.0
# A car that has not moved this far in this time is stuck.
const STUCK_S := 20.0
const STUCK_M := 20.0

var failures := 0


func _initialize() -> void:
	var from := 0
	var count := 100
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--from="):
			from = argument.trim_prefix("--from=").to_int()
		if argument.begins_with("--count="):
			count = argument.trim_prefix("--count=").to_int()
	var cars := VehicleCatalog.new().all()
	var roads: Array[TrackQuery] = []
	for id in TRACKS:
		var road := TrackQuery.new(TrackCatalog.new().find(id))
		road.build_frames()
		roads.append(road)
	for index in range(from, from + count):
		_race(roads[index % 3], cars, (index / 3) % 3, 1000 + index)
	print("SOAK %d races, %d failures" % [count, failures])
	quit(1 if failures else 0)


func _fail(label: String, message: String) -> void:
	failures += 1
	push_error("%s: %s" % [label, message])


func _race(road: TrackQuery, cars: Array[VehicleDefinition], pick: int, seed_value: int) -> void:
	var label := "%s %s %d" % [road.definition.id, cars[pick].id, seed_value]
	var rivals: Array[VehicleDefinition] = []
	for index in range(5):
		rivals.append(cars[(pick + 1 + index) % cars.size()])
	var race := RaceDirector.new(road, cars[pick], rivals, seed_value, 3)
	var pilot := AiDriver.new(seed_value, DriverStyle.named("aggressive"))
	var before: Dictionary[RaceEntrant, float] = {}
	var ticks := 0
	while race.phase != RaceDirector.Phase.FINISHED and ticks < 60 * 600:
		race.advance(DT, pilot.drive(DT, race.player.vehicle, road, race._road_users()))
		ticks += 1
		if race.phase == RaceDirector.Phase.RACING and ticks % int(STUCK_S * 60.0) == 0:
			for entrant in race.entrants:
				var place := entrant.vehicle.distance_m
				var moved: float = place - before.get(entrant, -INF)
				if not entrant.finished() and moved < STUCK_M:
					_fail(label, "%s is stuck at %.0f m" % [entrant.label, place])
				before[entrant] = place
	var time := race.player.finish_s
	if race.phase != RaceDirector.Phase.FINISHED:
		_fail(label, "no finish")
	elif time < SHORTEST_S or time > LONGEST_S:
		_fail(label, "%.0f s is out of the plan" % time)
	var order := race.standings()
	if order[race.result_rank - 1] != race.player:
		_fail(label, "place and order differ")
	var crashes := 0
	var last := -INF
	for entrant in order:
		crashes += entrant.vehicle.crashes
		if entrant.finished():
			if entrant.finish_s < last or entrant.finish_s > time + 0.001:
				_fail(label, "finish times out of order")
			last = entrant.finish_s
	var gap: float = order[0].vehicle.distance_m - order[-1].vehicle.distance_m
	print(
		(
			"RACE %s: %.1f s, place %d, %d crashes, field %.0f m long"
			% [label, time, race.result_rank, crashes, gap]
		)
	)
