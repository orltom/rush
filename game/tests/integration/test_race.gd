extends SceneTree

const DT := 1.0 / 60.0
const SEED := 123
const Definition := preload("res://tracks/track_definition.gd")

var profiles := VehicleCatalog.new().all()
var coast: TrackQuery
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok and not failed:
		push_error(message)
		failed = true


func _run() -> void:
	coast = TrackQuery.new(TrackCatalog.new().find(&"pacific_coast"))
	_player_starts_last()
	_countdown()
	_rank_tracks_progress()
	_overtaking()
	_contact()
	_crash_and_reset()
	_finish()
	_rivals_ignore_player_throttle()
	_larger_field()
	await _full_grid_hud()
	if not failed:
		print("EVENT RACE_FINISH")
	await preload("res://tests/fixtures/quiet_exit.gd").settle(self)
	quit(1 if failed else 0)


func _race(pick := 0, rivals := 2, seed_value := SEED, road: TrackQuery = null) -> RaceDirector:
	var field: Array[VehicleDefinition] = []
	for index in range(rivals):
		field.append(profiles[(pick + 1 + index) % profiles.size()])
	return RaceDirector.new(road if road else coast, profiles[pick], field, seed_value)


func _start(race: RaceDirector) -> void:
	var idle := DrivingCommand.new()
	while race.phase == RaceDirector.Phase.COUNTDOWN:
		race.advance(DT, idle)


## Stands in for a capable player. It uses the same commands as the keyboard.
func _expert() -> AiDriver:
	var driver := AiDriver.new(1)
	driver.style.reaction_s = 0.0
	# As fast as a car holds its lane.
	driver.style.cornering = 1.6
	driver.style.braking = 0.9
	driver.style.nitro_reserve_s = 0.0
	driver.style.boost_bend = INF
	return driver


func _cars(race: RaceDirector) -> Array[VehicleController]:
	var cars: Array[VehicleController] = []
	for entrant in race.entrants:
		cars.append(entrant.vehicle)
	return cars


func _player_starts_last() -> void:
	# Given a standard grid
	var race := _race()
	# When inspect the starting order
	_check(
		race.entrants.size() == 3 and race.entrants[2] == race.player, "Player takes the last slot"
	)
	# Then only the player lacks an AI driver
	_check(race.player.driver == null and race.rank(race.player) == 3, "Player starts last")
	for index in range(2):
		var rival := race.entrants[index]
		_check(rival.driver != null, "Rivals carry a driver")
		_check(rival.vehicle.distance_m > race.player.vehicle.distance_m, "Rivals start ahead")
		_check(rival.vehicle.profile != race.player.vehicle.profile, "Distinct cars")
	_check(race.player.vehicle.distance_m == 0.0, "Player starts on the line")
	for first in range(3):
		var car := race.entrants[first].vehicle
		_check(
			absf(car.offset_m) < coast.rail_limit_m and coast.lanes.has(car.offset_m),
			"Grid on a lane"
		)
		_check(car.speed_mps == 0.0 and car.nitro_s == VehicleController.CAPACITY_S, "Equal start")
		for second in range(first + 1, 3):
			var other := race.entrants[second].vehicle
			var apart := absf(car.distance_m - other.distance_m) >= VehicleController.CAR_LENGTH
			apart = apart or absf(car.offset_m - other.offset_m) >= VehicleController.CAR_WIDTH
			_check(apart, "Grid slots do not overlap")


func _countdown() -> void:
	# Given a fresh race
	var race := _race()
	var full := DrivingCommand.new()
	# When hold boost and throttle through countdown
	full.throttle = 1.0
	full.nitro = true
	# Then respect the start signal
	_check(
		race.phase == RaceDirector.Phase.COUNTDOWN and ceili(race.countdown_s) == 3, "Starts at 3"
	)
	var shown: Array[int] = []
	var ticks := 0
	while race.phase == RaceDirector.Phase.COUNTDOWN and ticks < 400:
		if shown.is_empty() or shown[-1] != ceili(race.countdown_s):
			shown.append(ceili(race.countdown_s))
		race.advance(DT, full)
		ticks += 1
		for entrant in race.entrants:
			var car := entrant.vehicle
			_check(
				car.speed_mps == 0.0 and car.nitro_s == VehicleController.CAPACITY_S,
				"Held until GO"
			)
	_check(shown == [3, 2, 1], "Countdown shows 3, 2, 1")
	_check(absi(ticks - 180) <= 1, "GO after three seconds")
	_check(race.time_s == 0.0 and race.player.vehicle.distance_m == 0.0, "Clock starts at GO")
	race.advance(DT, full)
	_check(
		is_equal_approx(race.time_s, DT) and race.player.vehicle.speed_mps > 0.0, "Racing after GO"
	)


func _rank_tracks_progress() -> void:
	# Given two opponents
	var race := _race()
	# When start and exchange positions
	_start(race)
	var first := race.entrants[0]
	var second := race.entrants[1]
	# Then rank by progress
	_check(race.rank(first) == 1 and race.rank(second) == 2, "Rank follows progress")
	race.player.vehicle.distance_m = 300.0
	_check(race.rank(race.player) == 1 and race.rank(first) == 2, "Leader by track progress")
	# Equal progress keeps the grid order, so a rank never flickers.
	first.vehicle.distance_m = 300.0
	_check(race.rank(first) == 1 and race.rank(race.player) == 2, "Tie keeps grid order")
	# A car that crossed the line stays ahead of every car still racing.
	second.finish_s = 9.0
	_check(race.rank(second) == 1, "Finishers rank first")
	first.finish_s = 8.5
	_check(race.rank(first) == 1 and race.rank(second) == 2, "Finishers rank by time")
	var order := race.standings()
	_check(order == [first, second, race.player], "Standings list every entrant once")


func _overtaking() -> void:
	# The player passes a slower rival on merit. The rank changes where the cars swap.
	# Given a single opponent
	var race := _race(1)
	var expert := _expert()
	var cars := _cars(race)
	var slow := DrivingCommand.new()
	# When chase with the expert driver
	_start(race)
	var passed := false
	for tick in range(1800):
		var before := race.rank(race.player)
		var leaders := _ahead(race)
		race.advance(DT, expert.drive(DT, race.player.vehicle, coast, cars))
		var after := race.rank(race.player)
		# Then positions reflect passes
		_check(after == _ahead(race) + 1, "Rank counts the cars ahead on the road")
		if after < before:
			passed = true
			_check(_ahead(race) < leaders, "Rank changes only at the pass")
		if race.phase == RaceDirector.Phase.FINISHED:
			break
	_check(passed and race.result_rank < 3, "Player can overtake from the back")
	_check(race.player.vehicle.crashes == 0, "Clean pass")
	# A rival closes on a slow car in its lane, moves over and passes without contact.
	race = _race()
	_start(race)
	var rival := race.entrants[0]
	race.player.vehicle.distance_m = rival.vehicle.distance_m + 60.0
	race.player.vehicle.offset_m = rival.vehicle.offset_m
	race.player.vehicle.speed_mps = 14.0
	slow.throttle = 0.12
	var lane: float = rival.vehicle.offset_m
	var moved := false
	for tick in range(600):
		race.advance(DT, slow)
		moved = moved or absf(rival.vehicle.offset_m - lane) > 2.5
		if rival.vehicle.distance_m > race.player.vehicle.distance_m + 10.0:
			break
	_check(rival.vehicle.distance_m > race.player.vehicle.distance_m, "Rival passes a slow car")
	_check(moved and rival.vehicle.crashes == 0, "Rival changes lane instead of ramming")
	_check(race.player.vehicle.crashes == 0, "Slow car is left alone")


## Rivals whose progress along the track exceeds the player's.
func _ahead(race: RaceDirector) -> int:
	var count := 0
	for entrant in race.entrants:
		if entrant.vehicle.distance_m > race.player.vehicle.distance_m:
			count += 1
	return count


func _contact() -> void:
	# Crash fixture: two cars are placed side by side to check the shared contact model.
	# Given close competitors
	var race := _race()
	_start(race)
	var own := race.player.vehicle
	var other := race.entrants[0].vehicle
	race.entrants[1].vehicle.distance_m = 400.0
	for car: VehicleController in [own, other]:
		car.distance_m = 100.0
		car.speed_mps = 30.0
	own.offset_m = -2.5
	other.offset_m = -0.6
	own.lateral_mps = 3.0
	var idle := DrivingCommand.new()
	# When advance through contact
	race.advance(DT, idle)
	# Then resolve the impact
	_check(
		absf(other.offset_m - own.offset_m) >= VehicleController.CAR_WIDTH - 0.01, "Cars separate"
	)
	_check(other.lateral_mps > 0.0 and own.lateral_mps < 3.0, "Cars push each other")
	_check(own.reset_s == 0.0 and other.reset_s == 0.0, "A light touch is no crash")
	# The heavier car moves less.
	var heavy := race.entrants[0].vehicle.profile.mass_kg > own.profile.mass_kg
	_check(heavy, "Fixture uses the heavier rival")
	# Crash fixture: the player runs into the back of a slower rival, half a car to the side.
	race = _race()
	_start(race)
	own = race.player.vehicle
	other = race.entrants[0].vehicle
	race.entrants[1].vehicle.distance_m = 400.0
	own.distance_m = 100.0
	own.speed_mps = 38.0
	other.distance_m = 100.0 + VehicleController.CAR_LENGTH + 0.3
	# The rival sits in the middle of its lane, so it has no reason to steer towards the player.
	other.offset_m = coast.lanes[2]
	own.offset_m = other.offset_m - 1.0
	other.speed_mps = 24.0
	for tick in range(6):
		race.advance(DT, idle)
		if own.hit_mps > 0.0:
			break
	_check(own.hit_mps > 10.0 and other.hit_mps > 10.0, "Both cars report the hit")
	_check(own.hit_at.y > 0.0 and other.hit_at.y < 0.0, "Hit on the nose and on the tail")
	_check(own.reset_s == 0.0 and other.reset_s == 0.0, "A shunt stops nobody")
	_check(
		other.speed_mps > 30.0 and own.speed_mps < 32.0 and own.speed_mps > 20.0, "Shunt forward"
	)
	_check(other.lateral_mps > 1.0 and own.lateral_mps < -1.0, "Cars are thrown apart")
	_check(other.shunt != 0.0 and own.shunt != 0.0, "Both cars are knocked off line")
	var gap := other.offset_m - own.offset_m
	var widest := gap
	for tick in range(150):
		race.advance(DT, idle)
		widest = maxf(widest, other.offset_m - own.offset_m)
	# The rival steers back to its lane afterwards, so the widest gap counts.
	_check(widest > gap + 0.5, "Cars drift apart after the hit")
	_check(absf(own.shunt) < 0.01 and absf(other.shunt) < 0.01, "Cars settle again")
	_check(own.crashes == 0 and other.crashes == 0, "Both recover without a reset")


func _crash_and_reset() -> void:
	# Crash fixture: a fast car is placed behind a slow one.
	# Given a collision course
	var race := _race()
	_start(race)
	var own := race.player.vehicle
	var other := race.entrants[0].vehicle
	var third := race.entrants[1].vehicle
	own.distance_m = 200.0
	own.offset_m = other.offset_m
	own.speed_mps = 52.0
	other.distance_m = 204.0
	other.speed_mps = 20.0
	third.distance_m = 260.0
	var idle := DrivingCommand.new()
	# When advance into a crash
	race.advance(DT, idle)
	# Then reset on the shared timer
	_check(own.reset_s > 0.0 and other.reset_s > 0.0, "Heavy impact resets both cars")
	_check(own.crashes == 1 and other.crashes == 1, "One crash each")
	_check(
		other.distance_m - own.distance_m >= VehicleController.CAR_LENGTH - 0.001,
		"Wrecked cars do not overlap"
	)
	var clock := race.time_s
	var at := own.distance_m
	var ticks := 0
	while own.reset_s > 0.0 and ticks < 200:
		race.advance(DT, idle)
		ticks += 1
	_check(absi(ticks - 60) <= 1, "Reset lasts one second")
	_check(is_equal_approx(race.time_s, clock + ticks * DT), "Clock runs during the reset")
	_check(third.distance_m > 262.0, "Other cars keep racing")
	_check(own.distance_m <= at and own.speed_mps == 0.0, "No progress gained by the reset")
	_check(own.crashes == 1 and coast.lanes.has(own.offset_m), "Back on a lane, counted once")
	var clear := absf(own.offset_m - other.offset_m) >= VehicleController.CAR_WIDTH
	clear = clear or absf(own.distance_m - other.distance_m) >= VehicleController.CAR_LENGTH
	_check(clear, "Respawn in free space")
	# Leaving the road resets a rival exactly like the player.
	race = _race()
	_start(race)
	other = race.entrants[0].vehicle
	other.offset_m = coast.half_width_m + 0.5
	race.advance(DT, idle)
	_check(other.reset_s > 0.0, "Rival resets off the road")
	for tick in range(62):
		race.advance(DT, idle)
	_check(other.reset_s == 0.0 and absf(other.offset_m) < coast.rail_limit_m, "Rival returns")


func _finish() -> void:
	# Given an expert player
	var race := _race(1)
	var expert := _expert()
	var cars := _cars(race)
	# When drive to the line
	_start(race)
	var previous := 0.0
	for tick in range(1800):
		previous = race.player.vehicle.distance_m
		race.advance(DT, expert.drive(DT, race.player.vehicle, coast, cars))
		if race.phase == RaceDirector.Phase.FINISHED:
			break
		# Then publish the result immediately
		_check(race.result_rank == 0 and not race.player.finished(), "No result before the line")
	_check(race.phase == RaceDirector.Phase.FINISHED, "Race ends")
	_check(
		previous < coast.length_m and race.player.vehicle.distance_m >= coast.length_m,
		"At the line"
	)
	_check(race.player.finish_s == race.time_s, "Result in the tick of the crossing")
	_check(race.result_rank == race.rank(race.player) and race.result_rank >= 1, "Rank is final")
	var waiting := 0
	for entrant in race.entrants:
		if not entrant.finished():
			waiting += 1
			_check(race.rank(entrant) > race.result_rank, "Unfinished rivals rank behind")
	_check(waiting > 0, "Result does not wait for rivals")
	var clock := race.time_s
	var place := race.entrants[0].vehicle.distance_m
	race.advance(DT, DrivingCommand.new())
	_check(
		race.time_s == clock and race.entrants[0].vehicle.distance_m == place, "Result is frozen"
	)
	print("RACE power seed %d rank %d %.4f s" % [SEED, race.result_rank, race.time_s])


## Finish times of both rivals for a given way of driving the player's car.
func _rival_times(seed_value: int, throttle: float) -> Array[float]:
	var race := _race(0, 2, seed_value)
	_start(race)
	var command := DrivingCommand.new()
	command.throttle = throttle
	for tick in range(3600):
		var car := race.player.vehicle
		command.steer = clampf((coast.lanes[0] - car.offset_m) * 0.2, -1.0, 1.0)
		race.advance(DT, command)
		for entrant in race.entrants:
			var rival := entrant.vehicle
			_check(
				rival.speed_mps <= 100.0 and rival.nitro_s <= VehicleController.CAPACITY_S, "Limits"
			)
		if race.entrants[0].finished() and race.entrants[1].finished():
			break
	_check(race.entrants[0].finished() and race.entrants[1].finished(), "Rivals finish the race")
	_check(
		race.entrants[0].vehicle.crashes + race.entrants[1].vehicle.crashes == 0,
		"Rivals stay on road"
	)
	return [race.entrants[0].finish_s, race.entrants[1].finish_s]


func _rivals_ignore_player_throttle() -> void:
	# Given a stationary player baseline
	var parked := _rival_times(SEED, 0.0)
	# When repeat and vary seed or throttle
	var again := _rival_times(SEED, 0.0)
	var trailing := _rival_times(SEED, 0.25)
	var other_seed := _rival_times(7, 0.0)
	# Then only the seed affects rivals
	_check(parked == again, "Same seed, same race")
	# A rival never reads the player's position, so a slow player changes nothing.
	_check(parked == trailing, "No rubber banding")
	_check(parked != other_seed, "Seeds vary the drivers")
	# A lone car of the same type with the same nitro is the physical bound.
	for index in range(2):
		var race := _race(index + 1, 0)
		var expert := _expert()
		_start(race)
		for tick in range(1800):
			race.advance(DT, expert.drive(DT, race.player.vehicle, coast, _cars(race)))
			if race.phase == RaceDirector.Phase.FINISHED:
				break
		_check(race.phase == RaceDirector.Phase.FINISHED, "Reference run finishes")
		_check(parked[index] >= race.time_s, "Rival is no faster than its car allows")
	print("RIVALS seed %d %.4f %.4f s" % [SEED, parked[0], parked[1]])
	print("RIVALS seed 7 %.4f %.4f s" % [other_seed[0], other_seed[1]])


## Five rivals and a second track must work without changes to the race code.
func _larger_field() -> void:
	# Given two courses
	var hills := TrackQuery.new(load("res://tests/fixtures/hills.tres"))
	# When build larger fields
	for road: TrackQuery in [coast, hills]:
		var race := _race(0, 5, SEED, road)
		# Then support each grid
		_check(race.entrants.size() == 6 and race.rank(race.player) == 6, "Six cars, player last")
		_start(race)
		var idle := DrivingCommand.new()
		var done := 0
		for tick in range(3600):
			race.advance(DT, idle)
			done = 0
			for entrant in race.entrants:
				done += int(entrant.finished())
			if done == 5:
				break
		_check(done == 5, "Five rivals finish on %s" % road.definition.id)


func _full_grid_hud() -> void:
	# Given a race scene
	var scene: Node = preload("res://race/coastal_race.tscn").instantiate()
	# When mount the full field
	root.add_child(scene)
	var banner: Label = scene.get_node("HUD/Banner")
	var count: Label = scene.get_node("HUD/Count")
	var rank: Label = scene.get_node("HUD/Place/Rank")
	var field: Label = scene.get_node("HUD/Place/Field")
	var speed: Label = scene.get_node("HUD/Gauge/Pace/Speed")
	var gauge: ProgressBar = scene.get_node("HUD/Gauge/Boost/Nitro")
	var time: Label = scene.get_node("HUD/Clock")
	# Then display rivals and traffic
	_check(scene.get_child_count() > 0 and scene.rival_views.size() == 5, "Five rival cars shown")
	var on_road: Array = scene.traffic_cars.filter(func(car: Node3D) -> bool: return car.visible)
	_check(on_road.size() == 3, "Three civilian cars shown")
	_check(scene.traffic_cars.size() == scene.TRAFFIC_READY, "The others stand ready")
	var beams: int = scene.find_children("Headlights", "SpotLight3D", true, false).size()
	_check(beams <= 8, "Headlight beams stay within the renderer's limit: %d" % beams)
	_check(scene.traffic_cars[0].get_node_or_null("Headlights") == null, "Civilians carry no beam")
	for civilian in scene.traffic_cars:
		for detail in ["Body", "Trim", "FrontLeft", "RearRight", "Contact"]:
			_check(civilian.has_node(detail), "Traffic includes " + detail)
		_check(not civilian.has_node("Headlights"), "No traffic light cone")
	_check(scene.race.entrants.size() == 6, "Six entrants in the default race")
	Input.action_press("throttle")
	Input.action_press("nitro")
	await physics_frame
	_check(count.text == "3" and banner.text == "", "Countdown on screen")
	_check(rank.text == "6" and field.text == "/ 6", "Position on screen")
	_check(scene.get_node("HUD/Place/Suffix").text == "TH", "Ordinal on screen")
	_check(speed.text == "0" and time.text == "0:00.00", "Speed and time before GO")
	var help: Label = scene.get_node("HUD/Help")
	var wave: ColorRect = scene.get_node("HUD/Wave")
	_check(help.visible and not wave.visible, "Keys are listed while the field waits")
	_check(count.get_theme_font_size("font_size") >= 400, "Large count")
	_check(gauge.value == VehicleController.CAPACITY_S, "Full nitro gauge")
	_check(not scene.get_node("HUD/Panel").visible, "Development panel hidden by default")
	_check(scene.driver == scene.race.player.vehicle, "Camera follows the player")
	while scene.race.phase == RaceDirector.Phase.COUNTDOWN:
		await physics_frame
	await physics_frame
	_check(count.text == "GO", "GO on screen")
	_check(scene.get_node("HUD/Go").visible, "GO stands as a sign")
	_check(wave.visible and not help.visible, "GO sends a wave through a clear picture")
	for tick in range(60):
		await physics_frame
	_check(speed.text == str(roundi(scene.driver.speed_mps * 3.6)), "Speed on screen")
	_check(not wave.visible, "The wave is over within a second")
	_check(speed.text.to_int() > 20 and gauge.value < VehicleController.CAPACITY_S, "Gauges move")
	_check(is_equal_approx(gauge.value, snappedf(scene.driver.nitro_s, 0.01)), "Nitro on screen")
	# The scripted player holds full throttle and runs into the rival ahead.
	# The fixed camera is checked first. The dynamic one follows at the end.
	_check(scene.dynamic_camera, "The race starts with the dynamic camera")
	scene.dynamic_camera = false
	scene._refresh()
	var camera: Camera3D = scene.get_node("Car/Camera")
	var mount := camera.transform
	_check(mount.origin == Vector3(0, 1.95, 5.45) and camera.fov == 62.0, "Fixed camera mount")
	var flash: ColorRect = scene.get_node("HUD/Flash")
	var jolt := 0.0
	var glare := 0.0
	var rocked := 0.0
	# Nobody waits to be hit any more, so put a slower rival right ahead.
	var ahead: VehicleController = scene.race.entrants[4].vehicle
	ahead.distance_m = scene.driver.distance_m + 7.0
	ahead.offset_m = scene.driver.offset_m
	ahead.lateral_mps = 0.0
	ahead.speed_mps = scene.driver.speed_mps - 7.0
	for tick in range(60):
		await physics_frame
		jolt = maxf(jolt, scene.jolt)
		glare = maxf(glare, flash.color.a)
		rocked = maxf(rocked, absf(scene.get_node("Car/Shell").rotation.x))
		_check(camera.transform == mount, "Camera mount stays fixed in a hit")
	_check(jolt > 0.2 and glare > 0.0 and rocked > 0.0, "A hit shakes, flashes and rocks the car")
	_check(
		scene.driver.reset_s == 0.0 and scene.driver.speed_mps > 5.0, "The shunt keeps both moving"
	)
	_check(count.text == "" and time.text.begins_with("0:02."), "Race time on screen")
	_check(
		scene.rival_views[0].car.position != scene.rival_views[1].car.position,
		"Rivals placed on the road"
	)
	# Pause stops the simulation and the clock.
	scene._pause()
	var clock: float = scene.race.time_s
	for tick in range(30):
		await physics_frame
	_check(scene.paused and scene.race.time_s == clock, "Pause stops the clock")
	_check(help.visible, "Keys are listed in the pause")
	_check(banner.text.begins_with("PAUSED"), "Pause on screen")
	scene.paused = false
	Input.action_press("throttle")
	Input.action_press("nitro")
	var ticks := 0
	while not scene.finished and ticks < 2400:
		# Hold the lane with the keyboard actions a player would use.
		var car: VehicleController = scene.driver
		var need: float = (
			0.3 * (coast.lanes[0] - car.offset_m - car.lateral_mps * 0.25)
			+ (
				0.6
				* coast.curvature(car.distance_m)
				* car.speed_mps
				* car.profile.response_s
				/ car.profile.steer_limit
			)
		)
		for action: String in ["left", "right"]:
			Input.action_release(action)
		if absf(need) > 0.25:
			Input.action_press("right" if need > 0 else "left")
		await physics_frame
		ticks += 1
	for action: String in ["throttle", "nitro", "left", "right"]:
		Input.action_release(action)
	_check(scene.finished and scene.get_node("HUD/Result").visible, "Result on screen at the line")
	_check(scene.jolt == 0.0 and flash.color.a == 0.0, "Hit effects fade")
	_check(camera.h_offset == 0.0 and camera.v_offset == 0.0, "Picture is steady again")
	_check(
		scene.get_node("HUD/Result/Time").text == RaceTime.text(scene.race.time_s),
		"The result shows the own time"
	)
	_check(scene.get_node("HUD/Result/Keys").text.contains("RETRY"), "And the way on")
	await _slow_motion_finish(scene)
	print("RACE scene rank %d %.4f s" % [scene.race.result_rank, scene.race.time_s])
	scene._restart()
	_check(not scene.finished and scene.race.time_s == 0.0, "Restart clears the race")
	_check(
		scene.race.rank(scene.race.player) == 6 and count.text == "3", "Restart returns to the grid"
	)
	_check(rank.text == "6" and time.text == "0:00.00", "Restart clears the display")
	_check(not scene.get_node("HUD/Result").visible, "Restart clears the result")
	_check(not scene.get_node("HUD/Dim").visible, "Restart brightens the picture")
	_check(scene.rolled_s == 0.0 and scene.get_node("HUD/Gauge").visible, "Gauges are back")
	_check(scene.traffic_cars.size() == scene.TRAFFIC_READY, "Restart reuses the civilian cars")
	var place: Control = scene.get_node("HUD/Place")
	_check(scene.place_kick == 0.0 and place.scale == Vector2.ONE, "Place rests at the start")
	# The player stands sixth: seventh before is a place gained, fifth a place lost.
	scene.shown_place = 7
	scene._refresh()
	_check(scene.place_kick > 0.9 and place.scale.x > 1.2, "A place gained punches the number up")
	scene.shown_place = 5
	scene._refresh()
	_check(scene.place_kick < -0.9, "A place lost flashes the other way")
	for tick in range(40):
		scene._refresh()
	_check(scene.place_kick == 0.0 and place.scale == Vector2.ONE, "The place effect fades")
	# The dynamic camera hangs back in a lane change, leans and opens up under nitro.
	scene.dynamic_camera = true
	scene.driver.lateral_mps = 20.0
	scene.boost_focus = 1.0
	for tick in range(120):
		scene._refresh()
	_check(camera.position.x < -0.8 and camera.position.x >= -scene.CAMERA_SHIFT_M, "Camera lags")
	_check(camera.rotation.z < 0.0 and camera.rotation.z >= -scene.CAMERA_ROLL, "Camera leans")
	_check(camera.fov > 66.0 and camera.fov <= 62.0 + scene.CAMERA_FOV_GAIN, "View opens up")
	var sunk := mount.origin.y - camera.position.y
	_check(sunk > 0.08 and sunk <= scene.CAMERA_DIP_M, "Camera sinks a little into the bend")
	_check(camera.position.z <= mount.origin.z + scene.CAMERA_PULL_M, "Camera stays close")
	scene.driver.lateral_mps = 0.0
	scene.boost_focus = 0.0
	for tick in range(240):
		scene._refresh()
	_check(absf(camera.position.x) < 0.01 and absf(camera.fov - 62.0) < 0.1, "Camera settles")
	# A restart in the middle of a boost and a hit leaves nothing behind in the picture.
	var edges: ShaderMaterial = scene.get_node("HUD/Edges").material
	scene.driver.lateral_mps = 20.0
	scene.boost_focus = 1.0
	scene.jolt = 1.0
	scene.driver.speed_mps = 80.0
	for tick in range(60):
		scene._refresh()
	_check(camera.position.x < -0.5 and camera.fov > 64.0, "Camera is swayed before the restart")
	_check(camera.v_offset != 0.0 and flash.color.a > 0.0, "Picture shakes before the restart")
	scene._restart()
	_check(scene.camera_sway == Vector2.ZERO, "Restart clears the camera sway")
	_check(camera.position.is_equal_approx(mount.origin), "Restart centres the camera")
	_check(is_zero_approx(camera.rotation.y) and is_zero_approx(camera.rotation.z), "No lean left")
	_check(camera.fov == 62.0, "Restart closes the view")
	_check(camera.h_offset == 0.0 and camera.v_offset == 0.0, "Restart clears the shake")
	_check(scene.boost_focus == 0.0 and scene.jolt == 0.0, "Restart clears boost and jolt")
	_check(edges.get_shader_parameter("boost_focus") == 0.0, "Restart clears the boost blur")
	_check(flash.color.a == 0.0, "Restart clears the flash")
	scene.dynamic_camera = false
	scene._refresh()
	_check(camera.transform == mount and camera.fov == 62.0, "Switching off restores the mount")
	scene.free()


## The car rolls on behind the line, ever slower, while the result stays as it was.
func _slow_motion_finish(scene: Node) -> void:
	# Given a race that was just decided
	var race: RaceDirector = scene.race
	var car: VehicleController = scene.driver
	var time := race.time_s
	var order := race.standings()
	var place := race.result_rank
	var start := car.distance_m
	var pace := car.speed_mps
	_check(not scene.get_node("HUD/Gauge").visible, "Gauges make room for the result")
	_check(not scene.get_node("HUD/Clock").visible, "The time is shown once")
	var ahead := race.player.finish_s - order[0].finish_s
	var gap: String = scene.get_node("HUD/Result/Gap").text
	_check(gap == "" if place == 1 else gap.begins_with("+%.2f s" % ahead), "Gap to the winner")
	_check(scene.get_node("HUD/Dim").color.a < 0.1, "The picture is still bright at the line")
	# When the picture runs on for five seconds
	for tick in range(30):
		await physics_frame
	var early := car.distance_m - start
	for tick in range(240):
		await physics_frame
	var late := car.distance_m
	for tick in range(30):
		await physics_frame
	# Then the car moved in slow motion and is almost still by now
	_check(early > 0.0 and early < pace * 0.5 * 0.3, "Slow motion from the line on")
	_check(late - start > early * 2.0, "The car keeps rolling")
	_check(car.distance_m - late < early * 0.25, "And slows down to a glide")
	_check(car.distance_m < race.road.length_m + RaceDirector.RUNOFF_M, "It stays on the road")
	_check(scene.get_node("HUD/Dim").color.a > 0.5, "The picture goes dark behind the result")
	# And nothing about the race changed
	_check(race.time_s == time and race.result_rank == place, "Result and clock are final")
	_check(race.standings() == order, "The order on screen does not change")
	# A pause holds the slow motion too.
	scene.paused = true
	var held := car.distance_m
	for tick in range(5):
		await physics_frame
	_check(car.distance_m == held, "Pause holds the slow motion")
	scene.paused = false
