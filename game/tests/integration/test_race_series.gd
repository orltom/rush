extends SceneTree
## Runs many seeded races without rendering and reports what happened in them.
## The numbers are printed as measured. Only finishing and not getting stuck are required.

const DT := 1.0 / 60.0
const SEEDS := 10
const LIMIT_S := 60.0
const Definition := preload("res://tracks/track_definition.gd")

var profiles := VehicleCatalog.new().all()
var coast: TrackQuery
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func _run() -> void:
	coast = TrackQuery.new(TrackCatalog.new().find(&"pacific_coast"))
	_rivals_only()
	_with_reference_player()
	if not failed:
		print("EVENT SERIES_OK")
	quit(1 if failed else 0)


func _field(first: int, count: int) -> Array[VehicleDefinition]:
	var field: Array[VehicleDefinition] = []
	for index in range(count):
		field.append(profiles[(first + index) % profiles.size()])
	return field


## Run one race and add what happened to the tally. Cars listed in watch are observed.
func _race(
	race: RaceDirector, pilot: AiDriver, watch: Array[RaceEntrant], tally: Dictionary
) -> void:
	var cars: Array[VehicleController] = []
	for entrant in race.entrants:
		cars.append(entrant.vehicle)
	var still := {}
	var touching := {}
	var order := {}
	var lanes := {}
	var idle := DrivingCommand.new()
	while race.time_s < LIMIT_S and race.phase != RaceDirector.Phase.FINISHED:
		var command := idle
		if pilot and race.phase == RaceDirector.Phase.RACING:
			command = pilot.drive(DT, race.player.vehicle, coast, cars)
		race.advance(DT, command)
		var open := 0
		for entrant in watch:
			var car := entrant.vehicle
			if not entrant.finished():
				open += 1
			if entrant.driver and entrant.driver.lane >= 0 and car.reset_s == 0.0:
				if lanes.has(entrant) and lanes[entrant] != entrant.driver.lane:
					tally["lane_changes"] += 1
				lanes[entrant] = entrant.driver.lane
			# A hit counts once, however many ticks the cars stay in touch.
			var hit := car.hit_mps > 0.0
			if hit and not touching.get(entrant, false):
				var rail := (
					absf(car.offset_m) >= coast.rail_limit_m - VehicleController.NOSE_REACH_M
				)
				tally["rail" if rail else "contact"] += 1
			touching[entrant] = hit
			car.hit_mps = 0.0
			var slow := car.speed_mps < 1.0 and car.reset_s == 0.0 and not entrant.finished()
			still[entrant] = still.get(entrant, 0.0) + DT if slow and race.time_s > 2.0 else 0.0
			if still[entrant] >= 3.0:
				tally["stuck"] += 1
				still[entrant] = -INF
		for first in range(watch.size()):
			for second in range(first + 1, watch.size()):
				var a := watch[first]
				var b := watch[second]
				if a.finished() or b.finished() or a.vehicle.reset_s > 0 or b.vehicle.reset_s > 0:
					continue
				var lead := a.vehicle.distance_m > b.vehicle.distance_m
				var key := first * 10 + second
				if order.has(key) and order[key] != lead:
					tally["passes"] += 1
				order[key] = lead
		if open == 0:
			break
	tally["races"] += 1
	for entrant in watch:
		tally["starts"] += 1
		tally["resets"] += entrant.vehicle.crashes
		if entrant.finished():
			tally["finishes"] += 1
			tally["times"].append(entrant.finish_s)


func _tally() -> Dictionary:
	return {
		"races": 0,
		"starts": 0,
		"finishes": 0,
		"passes": 0,
		"lane_changes": 0,
		"contact": 0,
		"rail": 0,
		"resets": 0,
		"stuck": 0,
		"times": [],
	}


func _report(label: String, tally: Dictionary) -> void:
	var times: Array = tally["times"]
	times.sort()
	var middle: float = times[times.size() / 2] if times.size() > 0 else 0.0
	print(
		(
			"SERIES %s: races %d, finishes %d of %d, times %.2f / %.2f / %.2f s (min / median / max), "
			% [
				label,
				tally.races,
				tally.finishes,
				tally.starts,
				times.front(),
				middle,
				times.back()
			]
		),
		(
			"passes %d, rival lane changes %d, car contacts %d, rail contacts %d, resets %d, stuck %d"
			% [
				tally.passes,
				tally.lane_changes,
				tally.contact,
				tally.rail,
				tally.resets,
				tally.stuck
			]
		)
	)


## Three rivals race each other. The player's car stays parked on the grid.
func _rivals_only() -> void:
	# Given all grid rotations
	var tally := _tally()
	var wins := {}
	# When simulate seeded rival races
	for rotation in range(profiles.size()):
		for seed_value in range(1, SEEDS + 1):
			var race := RaceDirector.new(coast, profiles[rotation], _field(rotation, 3), seed_value)
			var watch: Array[RaceEntrant] = []
			for index in range(3):
				watch.append(race.entrants[index])
			_race(race, null, watch, tally)
			var winner := race.standings()[0]
			var key: String = winner.driver.style.id + " " + winner.vehicle.profile.id
			wins[key] = wins.get(key, 0) + 1
	# Then report times and verify completion
	_report("rivals only", tally)
	print("SERIES rivals only, wins by style and car: ", wins)
	_check(tally.finishes == tally.starts, "Every rival finishes every race")
	_check(tally.stuck == 0, "No rival gets stuck")


## Two rivals and a strong scripted driver in the player's seat, starting last.
func _with_reference_player() -> void:
	# Given every player profile
	var tally := _tally()
	var ranks := {}
	var player_times := {}
	# When run the reference driver across seeds
	for pick in range(profiles.size()):
		for seed_value in range(1, SEEDS + 1):
			var race := RaceDirector.new(coast, profiles[pick], _field(pick + 1, 2), seed_value)
			var pilot := AiDriver.new(900 + seed_value, DriverStyle.named("aggressive"))
			var before: int = tally.finishes
			_race(race, pilot, race.entrants, tally)
			_check(race.phase == RaceDirector.Phase.FINISHED, "Reference player finishes")
			var id := profiles[pick].id
			ranks[id] = ranks.get(id, [0, 0, 0])
			ranks[id][race.result_rank - 1] += 1
			player_times[id] = player_times.get(id, []) + [race.time_s]
			_check(tally.finishes > before, "Race has a finisher")
	# Then report places and verify finishes
	_report("with reference player", tally)
	for id: String in ranks:
		var times: Array = player_times[id]
		times.sort()
		print(
			(
				"SERIES player in %s: 1st %d, 2nd %d, 3rd %d, time %.2f to %.2f s"
				% [id, ranks[id][0], ranks[id][1], ranks[id][2], times.front(), times.back()]
			)
		)
	_check(tally.stuck == 0, "Nobody gets stuck with a player in the race")
