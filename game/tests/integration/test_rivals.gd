extends SceneTree
## Situations for the rival driver on a straight four-lane road, plus bends and recovery.
## Scripted cars stand in for traffic. They use the same vehicle model and commands.

const DT := 1.0 / 60.0
const Definition := preload("res://tracks/track_definition.gd")

var profiles := VehicleCatalog.new().all()
var straight: TrackQuery
var failed := false


## Holds a lane and a speed. A plan can change both at given times.
class Cruiser:
	extends AiDriver
	var speed := 25.0
	var offset := 0.0
	var plan: Array = []
	var clock := 0.0

	func drive(
		dt: float,
		car: VehicleController,
		_road: TrackQuery,
		_others: Array[VehicleController],
		_racers: Array[VehicleController] = []
	) -> DrivingCommand:
		clock += dt
		for step: Array in plan:
			if clock >= step[0]:
				speed = step[1]
				offset = step[2]
		var command := DrivingCommand.new()
		if car.speed_mps > speed + 0.5:
			command.brake = clampf((car.speed_mps - speed) / 4.0, 0.0, 1.0)
		else:
			command.throttle = clampf((speed - car.speed_mps) * 0.5, 0.0, 1.0)
		command.steer = clampf(0.3 * (offset - car.offset_m - car.lateral_mps * 0.25), -1.0, 1.0)
		return command


class TightCourse:
	extends TestCourse

	func curvature(distance_m: float) -> float:
		var tight := distance_m >= 320.0 and distance_m < 400.0
		return super(distance_m) * (2.0 if tight else 1.0)


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func _run() -> void:
	var track := TrackDefinition.new()
	track.id = &"straight"
	track.length_m = 4000
	_check(track.validation_error().is_empty(), "Straight fixture is a valid track")
	straight = TrackQuery.new(track)
	_pass_on_open_side(-1)
	_pass_on_open_side(1)
	_boxed_in()
	_abort()
	_fast_car_behind()
	_chase()
	_parked_car()
	_wait_for_gate()
	_stopped_close()
	_boxed_mid_change()
	_bends()
	_nitro()
	_recovery()
	_duels()
	_styles()
	if not failed:
		print("EVENT RIVALS_OK")
	quit(1 if failed else 0)


## A race on the straight with the rival under test in slot 0 and scripted cars around it.
## Each row places one car: distance, lane, speed. Row 0 is the rival.
func _scene(rows: Array, style := "balanced") -> RaceDirector:
	var field: Array[VehicleDefinition] = []
	for index in range(rows.size() - 1):
		field.append(profiles[0])
	var race := RaceDirector.new(straight, profiles[0], field, 5)
	while race.phase == RaceDirector.Phase.COUNTDOWN:
		race.advance(DT, DrivingCommand.new())
	for index in range(rows.size()):
		var entrant := race.entrants[index]
		var car := entrant.vehicle
		car.distance_m = rows[index][0]
		car.offset_m = straight.lanes[rows[index][1]]
		car.speed_mps = rows[index][2]
		if index == 0:
			entrant.driver = AiDriver.new(11, DriverStyle.named(style))
			entrant.driver.style.reaction_s = 0.0
			# Only the duels are about fighting back.
			entrant.driver.style.block = 0.0
			entrant.driver.style.brake_test = 0.0
			entrant.driver.style.squeeze = 0.0
		else:
			var cruiser := Cruiser.new(0)
			cruiser.speed = rows[index][2]
			cruiser.offset = car.offset_m
			entrant.driver = cruiser
	return race


## Step the race. The last entrant is the player's slot; its scripted driver is run here.
## Returns the number of ticks in which the rival under test touched another car.
func _step(race: RaceDirector, seconds: float, each := Callable()) -> int:
	var touches := 0
	var cars: Array[VehicleController] = []
	for entrant in race.entrants:
		cars.append(entrant.vehicle)
	var own := race.entrants[0].vehicle
	for tick in range(roundi(seconds / DT)):
		own.hit_mps = 0.0
		var driver := race.player.driver
		race.advance(DT, driver.drive(DT, race.player.vehicle, straight, cars))
		if own.hit_mps > 0.0:
			touches += 1
		if each.is_valid():
			each.call()
	return touches


func _lane_of(car: VehicleController) -> int:
	var best := 0
	for index in range(straight.lanes.size()):
		if absf(straight.lanes[index] - car.offset_m) < absf(straight.lanes[best] - car.offset_m):
			best = index
	return best


## A slow car ahead and one side closed: the rival passes on the open side.
func _pass_on_open_side(side: int) -> void:
	# Given a slower car ahead
	var lane := 1 if side < 0 else 2
	var race := _scene([[0.0, lane, 45.0], [70.0, lane, 25.0], [72.0, lane - side, 25.0]])
	var rival := race.entrants[0]
	var own := rival.vehicle
	# Lambdas copy plain values, so what they record lives in a dictionary.
	var seen := {"changes": 0, "last": lane, "edge": 0.0}
	var first_rank := race.rank(rival)
	var watch := func() -> void:
		if rival.driver.lane != seen.last:
			seen.changes += 1
			seen.last = rival.driver.lane
		seen.edge = maxf(seen.edge, side * (own.offset_m - straight.lanes[lane + side]))
	# When pass on the available side
	var touches := _step(race, 10.0, watch)
	var label := "left" if side < 0 else "right"
	# Then clear it without contact
	_check(own.distance_m > race.entrants[1].vehicle.distance_m + 10.0, "Pass on the %s" % label)
	_check(_lane_of(own) == lane + side and touches == 0, "Clean pass on the %s" % label)
	_check(seen.changes == 1, "One lane decision for the pass on the %s" % label)
	_check(seen.edge < 0.6, "No overshoot past the new lane on the %s" % label)
	_check(absf(own.lateral_mps) < 0.3 and own.crashes == 0, "Stable after the pass")
	_check(first_rank == 3 and race.rank(rival) == 1, "Rank follows the pass")
	print("PASS %s lane %d -> %d, %.1f m ahead" % [label, lane, _lane_of(own), own.distance_m])


## Slow cars ahead in the own lane and both neighbours: follow without contact, then
## use the gap as soon as one opens. Nobody is stuck for good.
func _boxed_in() -> void:
	# Given blocked lanes
	var rows := [[0.0, 1, 45.0], [60.0, 1, 25.0], [60.0, 0, 25.0], [60.0, 2, 25.0]]
	var race := _scene(rows)
	var own := race.entrants[0].vehicle
	var opener: Cruiser = race.entrants[2].driver
	opener.plan = [[9.0, 40.0, straight.lanes[0]]]
	var seen := {"closest": INF}
	var watch := func() -> void:
		seen.closest = minf(seen.closest, race.entrants[1].vehicle.distance_m - own.distance_m)
	# When wait for a gap
	var touches := _step(race, 8.0, watch)
	# Then pass safely
	_check(touches == 0 and _lane_of(own) == 1, "Boxed in: stays in lane without contact")
	_check(absf(own.speed_mps - 25.0) < 1.5, "Boxed in: matches the pace ahead")
	_check(seen.closest > VehicleController.CAR_LENGTH + 2.0, "Boxed in: keeps a gap")
	touches += _step(race, 12.0)
	_check(
		own.distance_m > race.entrants[1].vehicle.distance_m, "Boxed in: passes once a lane opens"
	)
	_check(touches == 0 and own.crashes == 0, "Boxed in: clean throughout")


## Another car swerves into the gap while the rival is moving over: the rival goes back.
func _abort() -> void:
	# Given a planned pass
	var rows := [[0.0, 2, 40.0], [75.0, 2, 25.0], [75.0, 3, 25.0], [3.0, 0, 40.0]]
	var race := _scene(rows)
	var rival := race.entrants[0]
	var own := rival.vehicle
	var intruder: Cruiser = race.player.driver
	var seen := {"started": false, "aborted": false, "deepest": INF}
	var watch := func() -> void:
		if rival.driver.lane == 1 and not seen.started:
			seen.started = true
			# The car two lanes over heads for the same gap at this moment.
			intruder.plan = [[intruder.clock, 40.0, straight.lanes[1]]]
		if seen.started and rival.driver.lane == 2:
			seen.aborted = true
		seen.deepest = minf(seen.deepest, own.offset_m)
	# When another car enters the gap
	var touches := _step(race, 5.0, watch)
	# Then abort safely
	_check(seen.started and seen.aborted, "Unsafe pass is abandoned")
	_check(touches == 0 and own.crashes == 0, "Abandoned pass ends without contact")
	_check(seen.deepest > straight.lanes[1] + 0.5, "Rival never reaches the contested lane")
	_check(own.distance_m < race.entrants[1].vehicle.distance_m, "Rival waits behind the slow car")


## A much faster car comes up in the only free lane: the rival lets it by first.
func _fast_car_behind() -> void:
	# Given fast traffic behind
	var rows := [[0.0, 1, 30.0], [45.0, 1, 24.0], [45.0, 2, 24.0], [-45.0, 0, 62.0]]
	var race := _scene(rows)
	var rival := race.entrants[0]
	var own := rival.vehicle
	var fast := race.player.vehicle
	var seen := {"early": false}
	var watch := func() -> void:
		if rival.driver.lane != 1 and fast.distance_m < own.distance_m:
			seen.early = true
	# When evaluate a lane change
	var touches := _step(race, 12.0, watch)
	# Then avoid cutting in
	_check(not seen.early, "Rival does not pull out in front of a fast car")
	_check(touches == 0 and fast.crashes == 0, "Fast car passes untouched")
	_check(own.distance_m > race.entrants[1].vehicle.distance_m, "Rival passes afterwards")


## A stopped car in the lane is avoided in time, also by two rivals side by side.
func _parked_car() -> void:
	# Given a stationary obstacle
	var race := _scene([[0.0, 1, 50.0], [160.0, 1, 0.0], [400.0, 3, 30.0]])
	var own := race.entrants[0].vehicle
	# When approach at speed
	var touches := _step(race, 8.0)
	# Then avoid contact
	_check(touches == 0 and own.distance_m > 200.0, "Stopped car is passed without contact")
	race = _scene([[0.0, 1, 50.0], [0.0, 2, 50.0], [170.0, 1, 0.0], [170.0, 2, 0.0]])
	var second := AiDriver.new(12, DriverStyle.named("aggressive"))
	second.style.reaction_s = 0.0
	race.entrants[1].driver = second
	touches = _step(race, 9.0)
	var mate := race.entrants[1].vehicle
	_check(touches == 0 and mate.crashes == 0, "Two rivals avoid two stopped cars")
	_check(own.distance_m > 220.0 and mate.distance_m > 220.0, "Neither rival is stuck")


## Every lane within reach is closed by stopped cars: the rival stops short and drives
## on when the road opens again.
func _wait_for_gate() -> void:
	# Given a wall of cars
	var rows := [[0.0, 1, 50.0], [200.0, 0, 0.0], [200.0, 1, 0.0], [200.0, 2, 0.0]]
	var race := _scene(rows)
	var own := race.entrants[0].vehicle
	var gate: Cruiser = race.entrants[2].driver
	gate.plan = [[12.0, 30.0, straight.lanes[1]]]
	# When wait for the gate
	var touches := _step(race, 11.0)
	# Then resume progress
	_check(touches == 0 and own.crashes == 0, "Rival stops short of a closed road")
	_check(own.speed_mps < 1.0 and own.distance_m < 200.0 - VehicleController.CAR_LENGTH, "Waits")
	touches += _step(race, 14.0)
	_check(touches == 0 and own.distance_m > 260.0, "Drives on when the road opens")


## At rest close behind a standing car, with a free lane beside it. The rival has no
## reverse gear, so it pulls out at walking pace and may brush the car, but never rams it.
func _stopped_close() -> void:
	# Given a nearby obstruction
	for side: int in [-1, 1]:
		# The far side is closed, so the rival has to take the lane on `side`.
		var rows := [[100.0, 1, 0.0], [110.0, 1 - side, 0.0], [110.0, 1, 0.0]]
		var race := _scene(rows)
		var rival := race.entrants[0]
		var own := rival.vehicle
		var parked := race.player.vehicle
		var seen := {"hardest": 0.0}
		var watch := func() -> void: seen.hardest = maxf(seen.hardest, own.hit_mps)
		# When attempt escape
		_step(race, 12.0, watch)
		# Then avoid getting stuck
		_check(own.distance_m > parked.distance_m + 20.0, "Rival at rest gets past a standing car")
		_check(_lane_of(own) == 1 + side and rival.driver.lane == 1 + side, "Takes the free lane")
		_check(own.crashes == 0 and parked.crashes == 0, "Pulling out resets nobody")
		_check(seen.hardest < 3.0, "Pulling out is no ramming")
		_check(parked.distance_m < 113.0, "The standing car is hardly moved")
		print(
			(
				"STOPPED side %d: hardest touch %.2f m/s, standing car moved %.2f m, rival at %.1f m"
				% [side, seen.hardest, parked.distance_m - 110.0, own.distance_m]
			)
		)


## Half way through a lane change both lanes are suddenly taken. The rival must not
## swap targets back and forth: it holds its line, drops back and then settles.
func _boxed_mid_change() -> void:
	# Given a lane change in progress
	var rows := [[200.0, 1, 30.0], [200.0, 1, 30.0], [200.0, 2, 30.0]]
	var race := _scene(rows)
	var rival := race.entrants[0]
	var own := rival.vehicle
	var driver: AiDriver = rival.driver
	# Put the rival between lanes 1 and 2, on its way to lane 2.
	own.offset_m = lerpf(straight.lanes[1], straight.lanes[2], 0.45)
	driver.lane = 2
	driver._from = 1
	driver._aim_m = own.offset_m
	driver._hold_s = 0.0
	var seen := {"lane": 2, "changes": 0, "hardest": 0.0}
	var watch := func() -> void:
		if driver.lane != seen.lane:
			seen.changes += 1
			seen.lane = driver.lane
		seen.hardest = maxf(seen.hardest, own.hit_mps)
	# When close the gap
	_step(race, 1.0, watch)
	# Then avoid a collision
	_check(seen.changes <= 1, "No swapping of target lanes while both are taken")
	_step(race, 9.0, watch)
	_check(seen.changes <= 2, "The decision stays stable until a lane is free")
	_check(own.crashes == 0 and seen.hardest < 3.0, "Boxed in without a crash")
	_check(absf(own.offset_m - straight.lanes[driver.lane]) < 0.6, "Rival settles in a lane")
	_check(own.speed_mps > 15.0, "Rival keeps driving")
	print(
		(
			"BOXED lane changes %d, hardest touch %.2f m/s, lane %d, speed %.1f m/s"
			% [seen.changes, seen.hardest, driver.lane, own.speed_mps]
		)
	)


## Bends: every style and every car stays on the road, slows for a tight bend and
## accelerates out of it. The cars take the 95 m bend of TestCourse without lifting, so here it
## is 48 m tight, from 320 m to 400 m.
func _bends() -> void:
	# Given the curved course
	var course := TightCourse.new()
	# When drive each style
	for style in DriverStyle.styles():
		for profile in profiles:
			var car := VehicleController.new(profile)
			var driver := AiDriver.new(3, style)
			var cars: Array[VehicleController] = [car]
			var entry := 0.0
			var slowest := INF
			var after := 0.0
			var rail := false
			for tick in range(3600):
				car.hit_mps = 0.0
				car.advance(DT, driver.drive(DT, car, course, cars), course, cars)
				rail = rail or car.hit_mps > 0.0
				if car.distance_m < 250.0:
					entry = maxf(entry, car.speed_mps)
				elif car.distance_m >= 320.0 and car.distance_m < 400.0:
					slowest = minf(slowest, car.speed_mps)
				elif car.distance_m >= 400.0:
					after = maxf(after, car.speed_mps)
				if car.distance_m >= course.length_m:
					break
			var who := "%s %s" % [style.id, profile.id]
			# Then negotiate bends safely
			_check(
				car.distance_m >= course.length_m and car.crashes == 0, "Bends: %s finishes" % who
			)
			_check(not rail, "Bends: %s keeps off the rails" % who)
			_check(slowest < entry - 3.0, "Bends: %s slows for the tight bend" % who)
			_check(after > slowest + 5.0, "Bends: %s accelerates out" % who)
			print(
				(
					"BENDS %s entry %.1f min %.1f exit %.1f m/s %.2f s"
					% [who, entry, slowest, after, car.time_s]
				)
			)


## Nitro: the same tank as the player's. It drains while boosting, refills otherwise,
## and is kept in reserve on gentle road.
func _nitro() -> void:
	# Given each driving style
	for style in DriverStyle.styles():
		var car := VehicleController.new(profiles[0])
		var driver := AiDriver.new(4, style)
		var cars: Array[VehicleController] = [car]
		var lowest := VehicleController.CAPACITY_S
		var refilled := false
		var boosted := 0.0
		for tick in range(2400):
			var before := car.nitro_s
			# When request a boost decision
			var command := driver.drive(DT, car, straight, cars)
			# Then respect nitro constraints
			car.advance(DT, command, straight, cars)
			_check(
				car.nitro_s >= 0.0 and car.nitro_s <= VehicleController.CAPACITY_S, "Tank limits"
			)
			_check(not car.boost or command.nitro, "Boost only on command")
			if car.boost:
				boosted += DT
				_check(car.nitro_s < before, "Boost drains the tank")
			elif not command.nitro and before < VehicleController.CAPACITY_S:
				_check(car.nitro_s > before, "Tank refills at rest")
				refilled = true
			lowest = minf(lowest, car.nitro_s)
		_check(boosted > 1.0 and refilled, "Nitro: %s uses and refills the tank" % style.id)
		_check(
			lowest >= driver.style.nitro_reserve_s - 0.05, "Nitro: %s keeps its reserve" % style.id
		)
		print("NITRO %s boosted %.2f s, lowest %.2f s" % [style.id, boosted, lowest])
	# On the run to the line the reserve is spent.
	var sprint := VehicleController.new(profiles[0])
	var finisher := AiDriver.new(4, DriverStyle.named("defensive"))
	var field: Array[VehicleController] = [sprint]
	sprint.distance_m = straight.length_m - 400.0
	sprint.speed_mps = 60.0
	sprint.nitro_s = 2.0
	while sprint.distance_m < straight.length_m and sprint.time_s < 20.0:
		sprint.advance(DT, finisher.drive(DT, sprint, straight, field), straight, field)
	_check(sprint.nitro_s < 0.5, "Nitro: reserve is spent before the finish")


## A light knock is caught and the lane regained. A reset is followed by a clean restart.
func _recovery() -> void:
	# Given a moving rival
	var race := _scene([[0.0, 1, 45.0], [600.0, 3, 45.0], [-200.0, 3, 20.0]])
	var rival := race.entrants[0]
	var own := rival.vehicle
	# When disturb its trajectory
	_step(race, 1.0)
	# Crash fixture: the state a sideswipe leaves behind.
	own.lateral_mps = 6.5
	own.shunt = 0.4
	var seen := {"swings": 0, "side": 1.0}
	var watch := func() -> void:
		var error := own.offset_m - straight.lanes[1]
		if absf(error) > 0.4 and signf(error) != seen.side:
			seen.side = signf(error)
			seen.swings += 1
	_step(race, 4.0, watch)
	# Then recover control
	_check(own.crashes == 0 and absf(own.offset_m - straight.lanes[1]) < 0.4, "Knock: back in lane")
	_check(seen.swings <= 1 and absf(own.lateral_mps) < 0.3, "Knock: settles without weaving")
	# Crash fixture: the car is placed off the road.
	own.offset_m = straight.half_width_m + 0.5
	_step(race, DT)
	_check(own.reset_s > 0.0, "Off the road: reset")
	_step(race, 1.1)
	var lane: float = straight.lanes[_lane_of(own)]
	_check(own.reset_s == 0.0 and absf(own.offset_m - lane) < 0.2, "Reset: back on a lane")
	var from := own.distance_m
	var touches := _step(race, 5.0)
	_check(touches == 0 and own.crashes == 1, "Reset: clean restart")
	_check(own.distance_m > from + 80.0 and own.speed_mps > 30.0, "Reset: racing again")
	_check(rival.driver.lane == _lane_of(own), "Reset: driver knows its lane")


## Styles differ where they should and share the same car limits.
## A driver that always answers an attack, right away.
func _fighter(race: RaceDirector, block: float, brake_test: float, squeeze: float) -> AiDriver:
	var driver := race.entrants[0].driver
	driver.style.block = block
	driver.style.brake_test = brake_test
	driver.style.squeeze = squeeze
	driver.duel._rest_s = 0.0
	return driver


func _duels() -> void:
	# Given a faster racer that comes up in the next lane
	var race := _scene([[200.0, 1, 40.0], [180.0, 2, 46.0], [20.0, 0, 20.0]])
	_fighter(race, 1.0, 0.0, 0.0)
	_step(race, 0.8)
	# Then the driver covers that lane
	_check(race.entrants[0].driver.lane == 2, "The driver covers the attacked lane")
	# But not without the will to do so
	race = _scene([[200.0, 1, 40.0], [180.0, 2, 46.0], [20.0, 0, 20.0]])
	_fighter(race, 0.0, 0.0, 0.0)
	_step(race, 0.8)
	_check(race.entrants[0].driver.lane == 1, "A peaceful driver stays in its lane")

	# Given a racer on the bumper
	race = _scene([[200.0, 1, 45.0], [189.0, 1, 45.0], [20.0, 0, 20.0]])
	_fighter(race, 0.0, 1.0, 0.0)
	_step(race, 0.3)
	var car := race.entrants[0].vehicle
	# Then the driver lifts for a moment and drives on
	_check(car.speed_mps < 44.0, "The driver brakes in front of the racer")
	_step(race, 3.0)
	_check(car.speed_mps > 44.0, "And picks up speed again")

	# Given a racer side by side in the outer lane
	var outer := straight.lanes.size() - 1
	race = _scene([[200.0, outer - 1, 40.0], [200.0, outer, 40.0], [20.0, 0, 20.0]])
	_fighter(race, 0.0, 0.0, 1.0)
	var victim := race.entrants[1].vehicle
	var reach := [victim.offset_m]
	var touches := _step(race, 2.4, func() -> void: reach[0] = maxf(reach[0], victim.offset_m))
	# Then it gets pushed towards the rail
	_check(touches > 0 and reach[0] > straight.lanes[outer] + 0.2, "The driver leans on the racer")

	# Given a bend that needs all attention, nobody plays games
	var calm := Duel.new(1)
	calm._rest_s = 0.0
	car.speed_mps = 20.0
	var close: Array[VehicleController] = [victim]
	victim.distance_m = car.distance_m - 10.0
	victim.offset_m = car.offset_m
	victim.speed_mps = 30.0
	calm.think(DT, car, straight, close, race.entrants[0].driver.style)
	_check(calm.move == Duel.Move.NONE, "No games at low speed")


## A driver far behind takes more risks, with the same car. One in front does not wait.
func _chase() -> void:
	var road := TrackQuery.new(TrackCatalog.new().find(&"pacific_highway"))
	var reach := {}
	for behind: float in [0.0, 400.0]:
		var car := VehicleController.new(profiles[0])
		car.speed_mps = 30.0
		car.distance_m = 5000.0
		car.offset_m = road.lanes[1]
		var driver := AiDriver.new(4)
		driver.behind_m = behind
		for tick in range(60 * 40):
			var command := driver.drive(DT, car, road, [])
			car.advance(DT, command, road)
		_check(car.crashes == 0, "Hurry is no crash")
		reach[behind] = car.distance_m
	print("CHASE %.0f m in front, %.0f m behind the field" % [reach[0.0], reach[400.0]])
	_check(reach[400.0] > reach[0.0] + 15.0, "Whoever is behind drives harder")
	# Given two equal cars, the one in the slipstream gets closer without more power
	var lead := VehicleController.new(profiles[0])
	var tail := VehicleController.new(profiles[0])
	lead.distance_m = 25.0
	for car: VehicleController in [lead, tail]:
		car.speed_mps = 45.0
		car.offset_m = straight.lanes[1]
	var gas := DrivingCommand.new()
	gas.throttle = 1.0
	for tick in range(120):
		lead.advance(DT, gas, straight, [tail])
		tail.advance(DT, gas, straight, [lead])
	_check(tail.draft > 0.3 and lead.draft == 0.0, "The car behind feels the slipstream")
	_check(lead.distance_m - tail.distance_m < 23.0, "It comes closer")


func _styles() -> void:
	# Given an aggressive driver
	var bold := DriverStyle.named("aggressive")
	# When compare defensive tactics
	var calm := DriverStyle.named("defensive")
	# Then preserve distinct styles
	_check(DriverStyle.styles().size() == 3, "Three styles")
	_check(bold.braking > calm.braking and bold.headway_s < calm.headway_s, "Risk order")
	_check(bold.pass_gain_mps < calm.pass_gain_mps and bold.hold_s < calm.hold_s, "Pass order")
	var first := AiDriver.new(21, bold).style
	var again := AiDriver.new(21, bold).style
	var other := AiDriver.new(22, bold).style
	_check(first.cornering == again.cornering and first.cornering != other.cornering, "Seeded")
	_check(absf(first.cornering / bold.cornering - 1.0) <= 0.05, "Small personal differences")
	# A bolder driver closes up more before passing and starts the pass later.
	var gaps := {}
	for key: String in ["aggressive", "defensive"]:
		# Nobody is far ahead in the race, so nobody hurries. The slow car is traffic.
		var race := _scene([[100.0, 1, 45.0], [0.0, 3, 45.0]], key)
		var rival := race.entrants[0]
		var slow := VehicleController.new(load(TrafficFlow.CAR_PATH))
		slow.distance_m = 220.0
		slow.offset_m = straight.lanes[1]
		slow.speed_mps = 25.0
		race.traffic._cruise[slow] = 25.0
		race.traffic._lanes[slow] = slow.offset_m
		race.traffic.cars.append(slow)
		var gap := 0.0
		for tick in range(600):
			_step(race, DT)
			if rival.driver.lane != 1:
				gap = slow.distance_m - rival.vehicle.distance_m
				break
		gaps[key] = gap
		print("STYLE %s starts the pass %.1f m behind" % [key, gap])
	_check(
		gaps["aggressive"] > 0.0 and gaps["defensive"] > gaps["aggressive"],
		"Styles pass differently"
	)
