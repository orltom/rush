extends SceneTree
## Balance and stability of the full field: five rivals, the player's slot and civilian
## traffic over fixed seeds and all three cars. The numbers are printed as measured.
## Required are only the stability criteria of gate G4: every race ends, every car
## that is watched finishes, nobody is stuck and the standings are coherent.

const DT := 1.0 / 60.0
const SEEDS := 10
const LIMIT_S := 60.0
const RIVALS := 5
const CIVILIANS := 3
const TrackData := preload("res://tracks/track_definition.gd")
const VehicleData := preload("res://vehicles/vehicle_definition.gd")

var vehicles: Array[VehicleDefinition]
var coast: TrackQuery
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok and not failed:
		push_error(message)
		failed = true


func _run() -> void:
	vehicles = VehicleCatalog.new().all()
	coast = TrackQuery.new(TrackCatalog.new().find(&"pacific_coast"))
	_rivals_only()
	_with_reference_player()
	_dense_start()
	if not failed:
		print("EVENT FIELD_OK")
	quit(1 if failed else 0)


## The field of the race scene: the cars on offer take turns after the player's.
func _race(pick: int, seed_value: int, civilians := CIVILIANS) -> RaceDirector:
	var field: Array[VehicleDefinition] = []
	for index in range(RIVALS):
		field.append(vehicles[(pick + 1 + index) % vehicles.size()])
	return RaceDirector.new(coast, vehicles[pick], field, seed_value, civilians)


func _tally() -> Dictionary:
	return {
		"races": 0,
		"starts": 0,
		"finishes": 0,
		"contact": 0,
		"civil": 0,
		"rail": 0,
		"runoff": 0,
		"resets": 0,
		"civil_resets": 0,
		"stuck": 0,
		"times": [],
		"by_style": {},
		"by_car": {},
		"by_slot": {},
	}


## Run one race to the end and add what happened to the tally.
func _drive(
	race: RaceDirector,
	pilot: AiDriver,
	watch: Array[RaceEntrant],
	tally: Dictionary,
	context: String
) -> void:
	var idle := DrivingCommand.new()
	var still := {}
	var touching := {}
	while race.time_s < LIMIT_S and race.phase != RaceDirector.Phase.FINISHED:
		var command := idle
		if pilot and race.phase == RaceDirector.Phase.RACING:
			var cars: Array[VehicleController] = []
			for entrant in race.entrants:
				cars.append(entrant.vehicle)
			cars.append_array(race.traffic.cars)
			command = pilot.drive(DT, race.player.vehicle, coast, cars)
		race.advance(DT, command)
		if (
			pilot
			and race.player.vehicle.distance_m >= coast.length_m
			and race.player.vehicle.reset_s == 0
		):
			_check(
				race.phase == RaceDirector.Phase.FINISHED, context + "Result on the crossing tick"
			)
		var civil_hit := false
		for car in race.traffic.fleet:
			civil_hit = civil_hit or car.hit_mps > 0.0
			car.hit_mps = 0.0
		var open := 0
		for entrant in watch:
			var car := entrant.vehicle
			open += int(not entrant.finished())
			# A hit counts once, however many ticks the cars stay in touch.
			var hit := car.hit_mps > 0.0
			if hit and not touching.get(entrant, false):
				var rail := (
					absf(car.offset_m) >= coast.rail_limit_m - VehicleController.NOSE_REACH_M
				)
				var kind := "rail" if rail else ("civil" if civil_hit else "contact")
				tally["runoff" if entrant.finished() else kind] += 1
			touching[entrant] = hit
			car.hit_mps = 0.0
			var slow := car.speed_mps < 1.0 and car.reset_s == 0.0 and not entrant.finished()
			still[entrant] = still.get(entrant, 0.0) + DT if slow and race.time_s > 2.0 else 0.0
			if still[entrant] >= 3.0:
				tally["stuck"] += 1
				still[entrant] = -INF
		if open == 0:
			break
	_check_standings(race, context)
	tally["races"] += 1
	for car in race.traffic.fleet:
		tally["civil_resets"] += car.crashes
	for entrant in watch:
		tally["starts"] += 1
		tally["resets"] += entrant.vehicle.crashes
		if entrant.finished():
			tally["finishes"] += 1
			tally["times"].append(entrant.finish_s)


func _check_standings(race: RaceDirector, context: String) -> void:
	var order := race.standings()
	_check(order.size() == RIVALS + 1, context + "Only competitors are ranked")
	var previous := 0.0
	var racing := false
	for index in range(order.size()):
		var entrant := order[index]
		_check(
			race.entrants.has(entrant) and race.rank(entrant) == index + 1, context + "Unique rank"
		)
		if entrant.finished():
			var time := entrant.finish_s
			_check(
				not racing and time > 0 and time >= previous and time <= race.time_s,
				context + "Valid finish order"
			)
			previous = time
		else:
			racing = true
	if race.phase == RaceDirector.Phase.FINISHED:
		_check(race.player.finish_s == race.time_s, context + "Clock stops at the player finish")
		var time := race.time_s
		var place := race.result_rank
		var times := order.map(func(car: RaceEntrant): return car.finish_s)
		race.advance(DT, DrivingCommand.new())
		_check(race.time_s == time and race.result_rank == place, context + "Result stays frozen")
		_check(race.standings() == order, context + "Standings stay frozen")
		for index in range(order.size()):
			_check(order[index].finish_s == times[index], context + "Finish times stay frozen")


## Note the rank of every rival among the rivals, by style, by car and by grid slot.
func _rank_rivals(race: RaceDirector, tally: Dictionary) -> void:
	var order: Array[RaceEntrant] = []
	for entrant in race.standings():
		if entrant.driver:
			order.append(entrant)
	for place in range(order.size()):
		var rival := order[place]
		var slot := race.entrants.find(rival) + 1
		_note(tally["by_style"], rival.driver.style.id, place, rival.finish_s)
		_note(tally["by_car"], rival.vehicle.profile.id, place, rival.finish_s)
		_note(tally["by_slot"], "slot %d" % slot, place, rival.finish_s)


func _note(table: Dictionary, key: String, place: int, time_s: float) -> void:
	if not table.has(key):
		table[key] = {"n": 0, "wins": 0, "rank": 0, "time": 0.0}
	table[key].n += 1
	table[key].wins += int(place == 0)
	table[key].rank += place + 1
	table[key].time += time_s


func _report(label: String, tally: Dictionary) -> void:
	var times: Array = tally["times"]
	times.sort()
	var middle: float = times[times.size() / 2] if times.size() > 0 else 0.0
	print(
		(
			"FIELD %s: races %d, finishes %d of %d, times %.2f / %.2f / %.2f s (min / median / max), "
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
			"contacts %d car %d civilian %d rail %d past the line, resets %d + %d civil, stuck %d"
			% [
				tally.contact,
				tally.civil,
				tally.rail,
				tally.runoff,
				tally.resets,
				tally.civil_resets,
				tally.stuck
			]
		)
	)
	for group: String in ["by_style", "by_car", "by_slot"]:
		if tally[group].is_empty():
			continue
		var parts := PackedStringArray()
		var keys: Array = tally[group].keys()
		keys.sort()
		for key: String in keys:
			var row: Dictionary = tally[group][key]
			parts.append(
				(
					"%s wins %d of %d, mean rank %.2f, mean time %.2f s"
					% [key, row.wins, row.n, float(row.rank) / row.n, row.time / row.n]
				)
			)
		print("FIELD %s %s: %s" % [label, group.replace("_", " "), "; ".join(parts)])


## Five rivals race each other through the traffic. The player's car stays parked.
func _rivals_only() -> void:
	# Given all vehicle rotations
	var tally := _tally()
	# When run seeded rivals in traffic
	for pick in range(vehicles.size()):
		for seed_value in range(1, SEEDS + 1):
			var race := _race(pick, seed_value)
			var watch: Array[RaceEntrant] = []
			for index in range(RIVALS):
				watch.append(race.entrants[index])
			_drive(
				race, null, watch, tally, "rivals %s seed %d: " % [vehicles[pick].id, seed_value]
			)
			_rank_rivals(race, tally)
			_check(race.standings().size() == RIVALS + 1, "Six in the standings")
			var order := race.standings()
			for place in range(1, RIVALS):
				_check(order[place - 1].finish_s <= order[place].finish_s, "Ranks follow the times")
	# Then report finishes and detect stalls
	_report("rivals", tally)
	_check(tally.finishes == tally.starts, "Every rival finishes every race")
	_check(tally.runoff == 0, "Finished rivals stay clear of the rail in the run-off")
	_check(tally.stuck == 0, "No rival gets stuck")


## Two scripted drivers take the player's seat in turn, starting sixth in each car:
## one that drives like an aggressive rival, and one at the limit of the car.
func _with_reference_player() -> void:
	_player_series("rival-like", false)
	_player_series("expert", true)


## Stands in for a player who has mastered the car. It uses the same commands as the
## keyboard and the same car limits as everyone.
func _pilot(seed_value: int, expert: bool) -> AiDriver:
	var pilot := AiDriver.new(900 + seed_value, DriverStyle.named("aggressive"))
	if expert:
		pilot.style.reaction_s = 0.0
		pilot.style.cornering = 1.6
		pilot.style.nitro_reserve_s = 0.0
		pilot.style.boost_bend = INF
	return pilot


func _player_series(label: String, expert: bool) -> void:
	# Given a reference pilot in last place
	var tally := _tally()
	# When race each vehicle across seeds
	for pick in range(vehicles.size()):
		var ranks := [0, 0, 0, 0, 0, 0]
		var times: Array[float] = []
		for seed_value in range(1, SEEDS + 1):
			var race := _race(pick, seed_value)
			var pilot := _pilot(seed_value, expert)
			_drive(
				race,
				pilot,
				race.entrants,
				tally,
				"%s %s seed %d: " % [label, vehicles[pick].id, seed_value]
			)
			_check(race.phase == RaceDirector.Phase.FINISHED, "Reference player finishes")
			_check(race.result_rank == race.rank(race.player), "Result matches the standings")
			ranks[race.result_rank - 1] += 1
			times.append(race.time_s)
		times.sort()
		print(
			(
				"FIELD %s player in %s: places 1 to 6: %s, time %.2f to %.2f s"
				% [label, vehicles[pick].id, ranks, times.front(), times.back()]
			)
		)
	# Then report results and detect deadlocks
	_report("with %s player" % label, tally)
	_check(tally.stuck == 0, "Nobody gets stuck with a player in the race")


## Six cars leave the grid together. Each of them has to make steady progress.
func _dense_start() -> void:
	# Given a dense grid
	var slowest := INF
	var hits := 0
	# When sample the first five seconds for every seed
	for seed_value in range(1, SEEDS + 1):
		var race := _race(seed_value % vehicles.size(), seed_value)
		var pilot := AiDriver.new(900 + seed_value, DriverStyle.named("balanced"))
		var idle := DrivingCommand.new()
		while race.phase == RaceDirector.Phase.COUNTDOWN:
			race.advance(DT, idle)
		var before: Array[float] = []
		for entrant in race.entrants:
			before.append(entrant.vehicle.distance_m)
		for second in range(5):
			for tick in range(60):
				var cars: Array[VehicleController] = []
				for entrant in race.entrants:
					cars.append(entrant.vehicle)
				cars.append_array(race.traffic.cars)
				race.advance(DT, pilot.drive(DT, race.player.vehicle, coast, cars))
				for entrant in race.entrants:
					hits += int(entrant.vehicle.hit_mps >= VehicleController.WRECK_MPS)
					entrant.vehicle.hit_mps = 0.0
			for index in range(race.entrants.size()):
				var car := race.entrants[index].vehicle
				if second > 0:
					var gained := car.distance_m - before[index]
					slowest = minf(slowest, gained)
					# Then verify forward progress
					_check(
						gained > 5.0 or car.reset_s > 0.0, "Every car makes progress each second"
					)
				before[index] = car.distance_m
	print("FIELD dense start: slowest second %.1f m, wreck ticks %d" % [slowest, hits])
