extends SceneTree
## What the road itself does to a car: waves, ice, a hole to jump over, rocks, a changing
## number of lanes and a rest stop.

const DT := 1.0 / 60.0

var failed := false
var cars := VehicleCatalog.new().all()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func _run() -> void:
	_waves()
	_ice()
	_jump()
	_rocks()
	_lanes()
	_rest_stop()
	_drift()
	_storm()
	_past_rocks()
	_bad_surfaces()
	if not failed:
		print("EVENT SURFACE_OK")
	quit(1 if failed else 0)


func _road(changes: Array) -> TrackQuery:
	var track := TrackDefinition.new()
	track.id = &"surface"
	track.lane_count = 3
	for change: Dictionary in changes:
		var section := TrackSection.new()
		section.length_m = 400
		for key: String in change:
			section.set(key, change[key])
		track.sections.append(section)
		track.length_m = 0
	for section in track.sections:
		track.length_m += section.length_m
	_check(track.validation_error().is_empty(), track.validation_error())
	return TrackQuery.new(track)


func _car(at_m: float, speed_mps: float) -> VehicleController:
	var car := VehicleController.new(cars[0])
	car.distance_m = at_m
	car.speed_mps = speed_mps
	return car


func _waves() -> void:
	var road := _road([{"wave_m": 1.1, "wave_pitch_m": 80.0}, {}])
	road.build_frames()
	_check(absf(road.pose(400, 0).origin.y - road.pose(0, 0).origin.y) < 0.05, "Waves end level")
	var highest := {}
	for speed: float in [15.0, 65.0]:
		var car := _car(0.0, speed)
		var hop := 0.0
		var flown := 0.0
		while car.distance_m < 400.0 or car.lift_m > 0.0:
			car.advance(DT, DrivingCommand.new(), road)
			hop = maxf(hop, car.lift_m)
			flown += DT if car.air_s > VehicleController.FLIGHT_S else 0.0
		_check(car.crashes == 0 and car.lift_m == 0.0, "Back on the road at %.0f m/s" % speed)
		highest[speed] = hop
		print("WAVES %.0f m/s: %.2f m up, %.2f s in the air" % [speed, hop, flown])
	_check(highest[15.0] < 0.05 and highest[65.0] > 0.15, "Only a fast car takes off")


func _ice() -> void:
	var reach := {}
	for grip: float in [1.0, 0.55]:
		var road := _road([{"grip": grip}])
		var car := _car(20.0, 45.0)
		var command := DrivingCommand.new()
		command.brake = 1.0
		while car.speed_mps > 1.0:
			car.advance(DT, command, road)
		reach[grip] = car.distance_m
	_check(reach[0.55] > reach[1.0] * 1.5, "Braking takes longer on ice")


func _jump() -> void:
	var road := _road([{}, {"gap_m": 26}, {}])
	road.build_frames()
	var gap := road.gaps[0]
	_check(gap.y - gap.x == 26, "The hole is as long as planned")
	for index in range(cars.size()):
		var car := VehicleController.new(cars[index])
		car.distance_m = gap.x - 60.0
		car.speed_mps = 50.0
		var command := DrivingCommand.new()
		command.throttle = 1.0
		while car.distance_m < gap.y + 80.0:
			car.advance(DT, command, road)
		_check(car.crashes == 0, "%s clears the hole" % cars[index].id)
	# Too slow: it falls, waits its second and starts again behind the hole.
	var slow := _car(gap.x - 30.0, 19.0)
	var seconds := 0.0
	while slow.distance_m < gap.y and seconds < 10.0:
		slow.advance(DT, DrivingCommand.new(), road)
		seconds += DT
	_check(slow.crashes == 1 and slow.reset_s == 0.0, "A slow car falls once and is put back")
	_check(slow.distance_m >= gap.y and seconds < 5.0, "It goes on behind the hole")


func _rocks() -> void:
	var road := _road([{}, {"rockfall": true}, {}])
	for seed_value in range(40):
		var fall := RockFall.new(road, seed_value)
		var blocked := {}
		for rock in fall.rocks:
			for lane in range(road.lanes.size()):
				if absf(rock.offset_m - road.lanes[lane]) < 1.0:
					blocked[lane] = true
		_check(blocked.size() < road.lanes.size(), "One lane stays free")
	# Given rocks in the wall, they wait for the player and come down just ahead
	var waiting := RockFall.new(road, 3)
	waiting.advance(DT, 100.0, 50.0)
	_check(waiting.on_road(0.0).is_empty(), "Nothing falls while the player is far away")
	var player_m := 200.0
	while player_m < waiting.rocks[0].distance_m - 30.0:
		player_m += 50.0 * DT
		waiting.advance(DT, player_m, 50.0)
	_check(waiting.on_road(0.0).size() == RockFall.PER_PLACE, "All of them are down in time")
	_check(waiting.rocks[0].fallen_s > FallingRock.SETTLE_S, "The first one lies still by then")
	# Given a race that gets there, every rival comes through
	var field: Array[VehicleDefinition] = [cars[0], cars[1], cars[2]]
	var race := RaceDirector.new(road, cars[0], field, 11, 0)
	var ticks := 0
	while race.entrants[0].vehicle.distance_m < 1000.0 and ticks < 60 * 90:
		race.advance(DT, DrivingCommand.new())
		ticks += 1
	_check(ticks < 60 * 90, "Rivals find the way around the rocks")
	# Given a car that drives straight into a rock
	var rock := FallingRock.new(cars[0], 600.0, 0.0, 1.0)
	_check(rock.progress() == 0.0, "A rock waits in the wall")
	rock.fallen_s = 5.0
	var car := _car(597.2, 50.0)
	rock.strike(car)
	_check(car.crashes == 1, "A rock wrecks a fast car")
	car = _car(597.0, 8.0)
	rock.strike(car)
	_check(car.crashes == 0 and car.speed_mps == 0.0, "And stops a slow one")


func _lanes() -> void:
	# Given a road that loses its right lane and later gains one
	var road := _road([{}, {"lanes": -1}, {}, {"lanes": 1}, {}])
	var normal := road.half_width_m
	var lane := road.definition.lane_width_m
	_check(road.lanes.size() == 4, "The extra lane is known")
	_check(is_equal_approx(road.edge_at(600, 1), normal - lane), "One lane less on the right")
	_check(is_equal_approx(road.edge_at(1400, 1), normal + lane), "One lane more on the right")
	for station in range(0, 2000, 4):
		_check(road.edge_at(station, -1) == normal, "The left edge stays")
		var step := absf(road.edge_at(station + 1, 1) - road.edge_at(station, 1))
		_check(step < 0.12, "The edge moves gently")
	_check(not road.lane_open(2, 600) and road.lane_open(2, 200), "The lane ends")
	_check(road.lane_left(2, 300, 250) < 200 and road.lane_left(1, 300, 250) == INF, "Seen ahead")
	_check(road.lane_open(3, 1400) and not road.lane_open(3, 1000), "The fourth lane")
	# When a car keeps to the lane that ends, the rail leads it over without a wreck
	var car := _car(380.0, 55.0)
	car.offset_m = road.lanes[2]
	while car.distance_m < 600.0:
		car.advance(DT, DrivingCommand.new(), road)
	_check(car.crashes == 0 and car.offset_m < normal - lane, "The rail guides the car")
	# When a full field with traffic drives through, nobody stays behind the rail or stops
	var race := RaceDirector.new(road, cars[0], [cars[0], cars[1], cars[2], cars[0], cars[1]], 5, 2)
	var pilot := AiDriver.new(9)
	var used := false
	var ticks := 0
	while race.phase != RaceDirector.Phase.FINISHED and ticks < 60 * 120:
		race.advance(DT, pilot.drive(DT, race.player.vehicle, road, race._road_users()))
		ticks += 1
		for user in race._road_users():
			var limit := road.rail_at(user.distance_m, user.offset_m) + 0.01
			_check(
				absf(user.offset_m) <= limit or user.reset_s > 0.0, "Everybody stays on the road"
			)
		for entrant in race.entrants:
			used = used or entrant.vehicle.offset_m > normal
	_check(ticks < 60 * 120, "The race gets through the narrow road")
	var wrecks := 0
	for entrant in race.entrants:
		wrecks += entrant.vehicle.crashes
	print("LANES %.0f s, %d wrecks, fourth lane used: %s" % [race.time_s, wrecks, used])
	_check(wrecks <= 3, "Merging is no pile-up")


func _rest_stop() -> void:
	# Given a rest stop beside the road
	var road := _road([{}, {"rest_stop": true, "length_m": 600}, {}])
	var stop := road.rest_stops[0]
	var island := road.island_at(stop.x + 40)
	var way := (island.y + road.edge_at(700, 1)) * 0.5
	_check(road.edge_at(700, 1) - island.y > 4.5, "Room for a car beside the pumps")
	# When a car with an empty tank drives through at speed
	var guest := _car(stop.x - 4.0, 40.0)
	guest.offset_m = way
	guest.nitro_s = 0.0
	while guest.distance_m < stop.y:
		guest.advance(DT, DrivingCommand.new(), road)
	# Then it leaves with a full one and without a scratch
	_check(
		guest.crashes == 0 and guest.nitro_s == VehicleController.CAPACITY_S, "Pumps fill the tank"
	)
	var passer := _car(stop.x - 4.0, 40.0)
	passer.offset_m = road.lanes[2]
	passer.nitro_s = 0.0
	while passer.distance_m < stop.y:
		passer.advance(DT, DrivingCommand.new(), road)
	_check(passer.nitro_s < VehicleController.CAPACITY_S * 0.8, "The main road gives nothing")
	# When a car hits the end of the island head on, it is wrecked and goes on beside it
	var blind := _car(stop.x - 30.0, 40.0)
	blind.offset_m = (island.x + island.y) * 0.5
	while blind.crashes == 0 and blind.distance_m < stop.x + 40.0:
		blind.advance(DT, DrivingCommand.new(), road)
	_check(blind.crashes == 1, "The island stops a car")
	while blind.reset_s > 0.0:
		blind.advance(DT, DrivingCommand.new(), road)
	_check(road.lanes.has(blind.offset_m), "It goes on in a lane")
	# When a car leans on the island from either side, it slides along
	for side: float in [-1.0, 1.0]:
		var slider := _car(stop.x + 40.0, 30.0)
		slider.offset_m = (
			island.x - 1.2 if side < 0.0 else island.y + VehicleController.CAR_WIDTH * 0.5 + 0.2
		)
		var command := DrivingCommand.new()
		command.steer = -side * 0.25
		for tick in range(120):
			slider.advance(DT, command, road)
			if slider.crashes > 0:
				break
			var flank := absf(slider.offset_m - (island.x + island.y) * 0.5)
			_check(flank > (island.y - island.x) * 0.5 + 0.4, "Nobody drives onto the island")
	# And rivals stay on the road
	var race := RaceDirector.new(road, cars[0], [cars[0], cars[1], cars[2]], 3, 1)
	while race.entrants[0].vehicle.distance_m < 1100.0 and race.time_s < 90.0:
		race.advance(DT, DrivingCommand.new())
	_check(race.time_s < 90.0, "Rivals pass the rest stop")


func _drift() -> void:
	# Given a wide bend to the right and a car that brings its tail out with the handbrake
	var road := _road([{}, {"turn_deg": 110.0, "lanes": 1, "length_m": 360}, {}])
	for index in range(cars.size()):
		var car := VehicleController.new(cars[index])
		car.distance_m = 470.0
		car.speed_mps = 42.0
		car.nitro_s = 0.0
		var command := DrivingCommand.new()
		var longest := 0.0
		while car.distance_m < 780.0 and car.speed_mps > 5.0:
			command.handbrake = car.distance_m < 490.0
			command.throttle = 0.0 if command.handbrake else 1.0
			# Steer into the bend, a little less where the car gets close to its inside.
			var room := road.rail_at(car.distance_m, 1.0) - car.offset_m
			command.steer = clampf(0.25 + room * 0.12, 0.0, 1.0)
			car.advance(DT, command, road)
			longest = maxf(longest, car.drift_m)
		print(
			(
				"DRIFT %s %.0f m, %.0f km/h at the end, nitro %.1f s, %d crashes"
				% [cars[index].id, longest, car.speed_mps * 3.6, car.nitro_s, car.crashes]
			)
		)
		# Then the drift goes on without the handbrake and pays with nitro
		_check(car.crashes == 0 and longest > 90.0, "A long drift is possible")
		_check(car.speed_mps > 27.0, "It keeps most of the speed")
		var usual := car.time_s * VehicleController.CAPACITY_S / VehicleController.REFILL_S
		_check(car.nitro_s > usual + 1.5, "A drift fills the tank much faster than driving")
	# When the same car steers through without a drift, nothing is counted
	var plain := _car(470.0, 42.0)
	var grip := DrivingCommand.new()
	grip.throttle = 0.5
	while plain.distance_m < 780.0:
		grip.steer = clampf((road.lanes[1] - plain.offset_m) * 0.3 + 0.3, -1.0, 1.0)
		plain.advance(DT, grip, road)
		_check(plain.drift_m == 0.0, "Only a drift counts")
	# And the handbrake on the straight earns nothing
	var parked := _car(20.0, 45.0)
	grip.handbrake = true
	for tick in range(90):
		parked.advance(DT, grip, road)
	_check(parked.drift_m == 0.0, "No drift on the straight")


func _past_rocks() -> void:
	# Given a car at rest with its nose at a big rock, in every lane
	var road := _road([{}, {}])
	var data := load(RockFall.MASS) as VehicleDefinition
	for lane_m in road.lanes:
		for driven: bool in [true, false]:
			var rock := FallingRock.new(data, 300.0, lane_m, 1.0)
			rock.radius_m = 2.9
			rock.fallen_s = 5.0
			var others: Array[VehicleController] = [rock]
			var car := _car(295.0, 0.0)
			car.offset_m = lane_m
			var pilot := AiDriver.new(7, DriverStyle.named("balanced"))
			var gas := DrivingCommand.new()
			gas.throttle = 1.0
			# When a rival or a player who only accelerates wants to go on
			for tick in range(60 * 8):
				car.advance(DT, pilot.drive(DT, car, road, others) if driven else gas, road)
				rock.strike(car)
			# Then the car gets around it
			_check(car.distance_m > 310.0, "Stuck at the rock in lane %.0f" % lane_m)


func _storm() -> void:
	# Given a storm in the middle of a road, with a tunnel in it
	var road := _road([{}, {"storm": 1.0}, {"storm": 1.0, "tunnel": true}, {"storm": 1.0}, {}])
	var weather := road.weather
	_check(weather.storm(50.0) == 0.0, "Fair weather at the start")
	_check(weather.storm(600.0) > 0.9, "It blows in the middle")
	var strongest := 0.0
	for tick in range(600):
		strongest = maxf(strongest, absf(weather.wind(600.0, tick * 0.1)))
		_check(weather.wind(50.0, tick * 0.1) == 0.0, "No wind in fair weather")
		_check(weather.wind(1000.0, tick * 0.1) == 0.0, "No wind in the tunnel")
	_check(strongest > 1.0 and strongest <= TrackWeather.WIND_MPS2, "Gusts push, but not hard")
	# When two cars drive through at the same time, they feel the same wind
	var paths: Array[float] = []
	for index in range(2):
		var car := _car(450.0, 50.0)
		for tick in range(200):
			car.advance(DT, DrivingCommand.new(), road)
		paths.append(car.offset_m)
		_check(car.crashes == 0, "Wind alone wrecks nobody")
	_check(paths[0] == paths[1] and paths[0] != 0.0, "The same wind for every car")


func _bad_surfaces() -> void:
	for change: Array in [["wave_m", 9.0], ["grip", 0.1], ["gap_m", 7], ["gap_m", 60]]:
		var section := TrackSection.new()
		section.length_m = 400
		section.set(change[0], change[1])
		_check(not section.validation_error().is_empty(), "Refuse %s %s" % change)
	for change: Dictionary in [
		{"lanes": 2},
		{"lanes": 1, "tunnel": true},
		{"lanes": -1, "place": "village"},
		{"rest_stop": true, "length_m": 200},
		{"rest_stop": true, "turn_deg": 60.0},
	]:
		var section := TrackSection.new()
		section.length_m = 500
		for key: String in change:
			section.set(key, change[key])
		_check(not section.validation_error().is_empty(), "Refuse %s" % change)
