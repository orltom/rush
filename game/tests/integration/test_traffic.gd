extends SceneTree
## The full grid of six, and civilian traffic that shares the road without
## taking part in the race.

const DT := 1.0 / 60.0
const SEED := 123
const LIMIT_S := 60.0
const RIVALS := 5
const CIVILIANS := 3
# As far ahead as a rival looks for a slower car.
const SIGHT_M := AiDriver.HORIZON_M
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
	_full_grid()
	_seeded_civilian_fleet()
	_retiring()
	_apart_from_the_race()
	_rivals_meet_traffic()
	_player_result()
	if not failed:
		print("EVENT TRAFFIC_OK")
	quit(1 if failed else 0)


## The field the race scene builds: the cars on offer take turns after the player's.
func _race(civilians: int, seed_value := SEED) -> RaceDirector:
	var field: Array[VehicleDefinition] = []
	for index in range(RIVALS):
		field.append(vehicles[(1 + index) % vehicles.size()])
	return RaceDirector.new(coast, vehicles[0], field, seed_value, civilians)


func _road_users(race: RaceDirector) -> Array[VehicleController]:
	var cars: Array[VehicleController] = []
	for entrant in race.entrants:
		cars.append(entrant.vehicle)
	cars.append_array(race.traffic.cars)
	return cars


## Six entrants, the player sixth, nobody drives before GO and the clock starts at GO.
func _full_grid() -> void:
	# Given a full field
	var race := _race(CIVILIANS)
	# When count competitors
	_check(race.entrants.size() == 6, "Exactly six race entrants")
	# Then start the player last
	_check(race.entrants[5] == race.player and race.rank(race.player) == 6, "Player starts sixth")
	_check(race.player.vehicle.distance_m == 0.0, "Player on the last grid slot")
	for index in range(RIVALS):
		var rival := race.entrants[index]
		_check(rival.driver != null and race.rank(rival) == index + 1, "Rivals fill slots 1 to 5")
		_check(rival.vehicle.distance_m > race.player.vehicle.distance_m, "Rivals start ahead")
	for first in range(6):
		for second in range(first + 1, 6):
			var a := race.entrants[first].vehicle
			var b := race.entrants[second].vehicle
			var apart := absf(a.distance_m - b.distance_m) >= VehicleController.CAR_LENGTH
			apart = apart or absf(a.offset_m - b.offset_m) >= VehicleController.CAR_WIDTH
			_check(apart, "Grid slots do not overlap")
	var full := DrivingCommand.new()
	full.throttle = 1.0
	full.nitro = true
	var ticks := 0
	while race.phase == RaceDirector.Phase.COUNTDOWN:
		race.advance(DT, full)
		ticks += 1
		if race.phase == RaceDirector.Phase.COUNTDOWN:
			for slot in range(6):
				var car := race.entrants[slot].vehicle
				var held := car.speed_mps == 0.0 and car.distance_m == (5 - slot) * 8.0
				_check(held, "Countdown blocks driving until GO")
	_check(ticks == 180 and race.time_s == 0.0, "Three seconds of countdown, clock at zero")
	for tick in range(120):
		race.advance(DT, full)
	_check(is_equal_approx(race.time_s, 2.0), "Race clock runs from GO")
	_check(race.player.vehicle.distance_m > 5.0, "Player drives after GO")
	for index in range(RIVALS):
		_check(race.entrants[index].vehicle.distance_m > (5 - index) * 8.0, "Rivals drive after GO")


## The same seed gives the same traffic. It starts well ahead of the grid, leaves one
## lane free and rolls in the race direction.
func _seeded_civilian_fleet() -> void:
	# Given a seeded traffic flow
	var first := TrafficFlow.new(coast, SEED, CIVILIANS)
	# When repeat and change the seed
	var again := TrafficFlow.new(coast, SEED, CIVILIANS)
	var other := TrafficFlow.new(coast, SEED + 1, CIVILIANS)
	# Then reproduce the original fleet
	_check(first.fleet.size() == CIVILIANS and first.cars.size() == CIVILIANS, "Three civilians")
	var differs := false
	var lanes := {}
	var pole_m := RIVALS * RaceDirector.GRID_SPACING_M
	var report := PackedStringArray()
	for index in range(CIVILIANS):
		var car := first.fleet[index]
		var twin := again.fleet[index]
		var same := car.distance_m == twin.distance_m and car.offset_m == twin.offset_m
		_check(same and car.speed_mps == twin.speed_mps, "Same seed, same traffic")
		differs = differs or car.distance_m != other.fleet[index].distance_m
		_check(car.distance_m >= pole_m + 100.0, "Traffic starts well ahead of the grid")
		_check(car.distance_m <= coast.length_m - 60.0, "Traffic starts clear of the finish")
		_check(coast.lanes.has(car.offset_m), "Traffic starts in a lane")
		_check(car.speed_mps >= 21.0 and car.speed_mps <= 27.0, "Traffic rolls at road pace")
		_check(car.profile.id == &"civilian", "Traffic drives the civilian car")
		lanes[car.offset_m] = true
		report.append(
			(
				"%.1f m lane %d %.1f m/s"
				% [car.distance_m, coast.lanes.find(car.offset_m), car.speed_mps]
			)
		)
		if index > 0:
			_check(
				car.distance_m - first.fleet[index - 1].distance_m >= 40.0, "Traffic is spread out"
			)
	_check(differs, "Another seed gives other traffic")
	_check(lanes.size() < coast.lanes.size(), "One lane stays free of traffic")
	_check(VehicleCatalog.new().find(&"civilian") == null, "The civilian car is not on offer")
	_check(TrafficFlow.new(coast, SEED, 0).fleet.is_empty(), "No traffic when none is asked for")
	_check(TrafficFlow.new(coast, SEED, 9).fleet.size() < coast.lanes.size(), "Never a full row")
	print("TRAFFIC seed %d: %s" % [SEED, ", ".join(report)])


## Cars leave the road past the run-off or far behind the last racer, never near one.
func _retiring() -> void:
	# Given a civilian near retirement
	var flow := TrafficFlow.new(coast, SEED, CIVILIANS)
	var first := flow.fleet[0]
	# When move the cutoff
	flow.retire(710.0, first.distance_m - 100.0)
	# Then retire only eligible cars
	_check(flow.cars.size() == CIVILIANS, "Traffic within reach of the race stays")
	flow.retire(710.0, first.distance_m + TrafficFlow.BEHIND_M + 1.0)
	_check(not flow.cars.has(first), "Traffic far behind the last racer leaves")
	_check(flow.fleet.size() == CIVILIANS, "The fixture keeps its order")
	var last := flow.fleet[CIVILIANS - 1]
	last.distance_m = 710.0
	flow.retire(710.0, 0.0)
	_check(not flow.cars.has(last), "Traffic past the run-off leaves")


## Civilians hold no grid slot, no rank and no finish time. A race made without a
## traffic count has none.
func _apart_from_the_race() -> void:
	# Given mixed road users
	var race := _race(CIVILIANS)
	var seen := {}
	# When inspect the field
	for entrant in race.entrants:
		seen[entrant.vehicle] = true
	for car in race.traffic.fleet:
		_check(not seen.has(car), "Civilians are no entrants")
	# Then exclude civilians from rankings
	_check(race.standings().size() == 6, "Standings hold the six entrants only")
	var legacy := RaceDirector.new(coast, vehicles[0], _legacy_field(), SEED)
	_check(legacy.traffic.fleet.is_empty(), "A race has no traffic unless asked for")
	var idle := DrivingCommand.new()
	for tick in range(1500):
		legacy.advance(DT, idle)
	var times := PackedStringArray()
	for index in range(RIVALS):
		times.append("%.4f" % legacy.entrants[index].finish_s)
	print("TRAFFIC none, seed %d, rival times: %s" % [SEED, ", ".join(times)])


func _legacy_field() -> Array[VehicleDefinition]:
	var field: Array[VehicleDefinition] = []
	for index in range(RIVALS):
		field.append(vehicles[(1 + index) % vehicles.size()])
	return field


## With the player parked, five rivals race through the traffic. Traffic only ever
## rolls forwards, rivals get past it, and every rival finishes.
func _rivals_meet_traffic() -> void:
	# Given comparable races with and without traffic
	var calm := _race(0)
	var race := _race(CIVILIANS)
	var idle := DrivingCommand.new()
	var last := {}
	var behind := {}
	var touched := {}
	var passed := {}
	var hits := 0
	var still := {}
	var stuck := 0
	var finished := 0
	# When advance together
	while race.time_s < LIMIT_S and finished < RIVALS:
		race.advance(DT, idle)
		calm.advance(DT, idle)
		for car in race.traffic.cars:
			# Then traffic follows the road and rivals finish
			_check(car.distance_m >= last.get(car, 0.0), "Traffic travels in the race direction")
			_check(absf(car.offset_m) <= coast.rail_limit_m, "Traffic stays on the road")
			last[car] = car.distance_m
		finished = 0
		for index in range(RIVALS):
			var rival := race.entrants[index]
			var own := rival.vehicle
			finished += int(rival.finished())
			var slow := own.speed_mps < 1.0 and own.reset_s == 0.0 and not rival.finished()
			still[rival] = still.get(rival, 0.0) + DT if slow and race.time_s > 2.0 else 0.0
			if still[rival] >= 3.0:
				stuck += 1
				still[rival] = -INF
			for car in race.traffic.fleet:
				var key := [index, car]
				var gap := car.distance_m - own.distance_m
				var lined_up := (
					absf(car.offset_m - own.offset_m) < VehicleController.CAR_WIDTH + 0.4
				)
				if gap > 0.0 and gap < SIGHT_M and lined_up and race.traffic.cars.has(car):
					behind[key] = true
				if car.hit_mps > 0.0 and own.hit_mps > 0.0 and absf(gap) < 6.0:
					touched[key] = true
				if behind.has(key) and gap < -VehicleController.CAR_LENGTH:
					passed[key] = true
		for car in race.traffic.fleet:
			hits += int(car.hit_mps > 0.0)
			car.hit_mps = 0.0
		for entrant in race.entrants:
			entrant.vehicle.hit_mps = 0.0
	var clean := 0
	for key: Array in passed:
		clean += int(not touched.has(key))
	var changed := 0
	var crashes := 0
	var times := PackedStringArray()
	for index in range(RIVALS):
		var rival := race.entrants[index]
		changed += int(rival.finish_s != calm.entrants[index].finish_s)
		crashes += rival.vehicle.crashes
		times.append("%.4f" % rival.finish_s)
	var civil_crashes := 0
	for car in race.traffic.fleet:
		civil_crashes += car.crashes
	print(
		(
			"TRAFFIC seed %d rivals: caught up %d, passed %d (clean %d), slower or faster %d of 5, "
			% [SEED, behind.size(), passed.size(), clean, changed]
		),
		(
			"civilian hit ticks %d, resets %d rivals %d civilians, stuck %d, times %s"
			% [hits, crashes, civil_crashes, stuck, ", ".join(times)]
		)
	)
	_check(behind.size() > 0, "Rivals come up behind traffic")
	_check(clean > 0, "A rival gets past traffic without touching it")
	_check(changed > 0, "Traffic changes how a rival drives")
	_check(finished == RIVALS, "Every rival finishes through the traffic")
	_check(stuck == 0 and civil_crashes == 0, "No permanent blockage")
	_check(race.rank(race.player) == 6 and race.standings().size() == 6, "Standings stay at six")
	# The same seed replays the same race.
	var replay := _race(CIVILIANS)
	for tick in range(roundi((race.time_s + RaceDirector.COUNTDOWN_S) / DT)):
		replay.advance(DT, idle)
	for index in range(RIVALS):
		_check(
			replay.entrants[index].finish_s == race.entrants[index].finish_s, "Same seed, same race"
		)
	for index in range(CIVILIANS):
		var same := replay.traffic.fleet[index].distance_m == race.traffic.fleet[index].distance_m
		_check(same, "Same seed, same traffic at the end")


## A scripted driver in the player's seat: the result is there the moment the player
## crosses the line, among six, however far the traffic and the rivals have come.
func _player_result() -> void:
	# Given a reference player in traffic
	var race := _race(CIVILIANS)
	var pilot := AiDriver.new(900 + SEED, DriverStyle.named("aggressive"))
	var idle := DrivingCommand.new()
	# When drive to the finish
	while race.time_s < LIMIT_S and race.phase != RaceDirector.Phase.FINISHED:
		var command := idle
		if race.phase == RaceDirector.Phase.RACING:
			command = pilot.drive(DT, race.player.vehicle, coast, _road_users(race))
		var crossed := race.player.vehicle.distance_m >= coast.length_m
		race.advance(DT, command)
		# Then rank only competitors
		_check(not crossed, "No tick passes between the finish line and the result")
	_check(race.phase == RaceDirector.Phase.FINISHED, "Player finishes through the traffic")
	_check(race.player.finish_s == race.time_s, "Result at the moment of the finish")
	_check(race.result_rank >= 1 and race.result_rank <= 6, "Result ranks among six")
	_check(race.result_rank == race.rank(race.player), "Result matches the standings")
	var clock := race.time_s
	race.advance(DT, idle)
	_check(race.time_s == clock, "The clock stops with the result")
	print(
		(
			"TRAFFIC seed %d player: rank %d of %d in %.4f s, resets %d"
			% [
				SEED,
				race.result_rank,
				race.entrants.size(),
				race.time_s,
				race.player.vehicle.crashes
			]
		)
	)
