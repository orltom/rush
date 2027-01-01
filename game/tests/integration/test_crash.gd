extends SceneTree
## Crash dynamics: a wreck slides on and tumbles, the hardest hits on the open side go
## over the edge, light contact stays driveable, and every wreck resets exactly once.

const TrackData := preload("res://tracks/track_definition.gd")
const VehicleData := preload("res://vehicles/vehicle_definition.gd")
const DT := 1.0 / 60.0

var failed := false
var coast: TrackQuery
var cars: Array[VehicleDefinition]


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok and not failed:
		push_error(message)
		failed = true


func _run() -> void:
	coast = TrackQuery.new(TrackCatalog.new().find(&"pacific_coast"))
	cars = VehicleCatalog.new().all()
	_light_contact()
	_heavy_impact()
	_rail_wreck()
	_passing_a_wreck()
	_crash_before_the_line()
	_over_the_edge()
	await _wreck_visuals_and_camera()
	if not failed:
		print("EVENT CRASH_OK")
	await preload("res://tests/fixtures/quiet_exit.gd").settle(self)
	quit(1 if failed else 0)


func _car(distance_m: float, offset_m: float, speed_mps: float) -> VehicleController:
	var car := VehicleController.new(cars[0])
	car.distance_m = distance_m
	car.offset_m = offset_m
	car.speed_mps = speed_mps
	return car


## Run a wreck to the end of its reset and return how many ticks that took.
func _sit_out(car: VehicleController, road: TrackQuery, others: Array[VehicleController]) -> int:
	var idle := DrivingCommand.new()
	var ticks := 0
	while car.reset_s > 0.0 and ticks < 200:
		car.advance(DT, idle, road, others)
		ticks += 1
	return ticks


func _light_contact() -> void:
	# Given adjacent cars
	var own := _car(100.0, -2.5, 30.0)
	var other := _car(100.0, -0.6, 30.0)
	own.lateral_mps = 3.0
	# When brush sides
	own.contact(other)
	# Then keep racing
	_check(own.reset_s == 0.0 and other.reset_s == 0.0, "A light touch wrecks nobody")
	_check(own.crashes == 0 and other.crashes == 0, "A light touch counts no crash")
	_check(own.speed_mps > 29.0 and other.speed_mps > 29.0, "Both stay driveable")
	var idle := DrivingCommand.new()
	idle.throttle = 1.0
	for tick in range(30):
		own.advance(DT, idle, coast)
	_check(own.distance_m > 110.0, "The car drives on after a light touch")


func _heavy_impact() -> void:
	# Given a large speed difference
	var own := _car(200.0, 2.5, 52.0)
	var other := _car(203.0, 2.5, 20.0)
	# When hit the slower car
	own.contact(other)
	# Then both wreck and recover
	_check(own.reset_s == 1.0 and other.reset_s == 1.0, "A heavy impact wrecks both")
	_check(own.speed_mps == 0.0 and own.lateral_mps == 0.0, "For the race the car stands still")
	_check(own.wreck_mps > 15.0 and own.wreck_mps < 52.0, "The wreck keeps part of its speed")
	_check(is_equal_approx(own.wreck_mps, other.wreck_mps), "Both leave with their common motion")
	_check(not own.wreck_over, "A wreck on the road stays on the road")
	var idle := DrivingCommand.new()
	var at := own.distance_m
	var lane := own.offset_m
	var last := 0.0
	var pace := INF
	var ticks := 0
	while own.reset_s > 0.0 and ticks < 300:
		own.advance(DT, idle, coast, [other])
		other.advance(DT, idle, coast, [own])
		ticks += 1
		if own.reset_s > 0.0:
			var step := own.wreck_ahead_m - last
			_check(step > 0.0 and step < pace, "The wreck slides on and slows down")
			pace = step
			last = own.wreck_ahead_m
			_check(own.distance_m == at and own.offset_m == lane, "Its race position does not move")
			var gap := other.distance_m + other.wreck_ahead_m - own.distance_m - own.wreck_ahead_m
			_check(gap >= VehicleController.CAR_LENGTH - 0.001, "Sliding wrecks never overlap")
	_check(absi(ticks - 60) <= 1, "The reset lasts one second")
	_check(own.crashes == 1 and other.crashes == 1, "One crash each")
	_check(own.speed_mps == 0.0 and coast.lanes.has(own.offset_m), "Back on a lane at rest")
	_check(own.distance_m <= at, "No progress gained by the wreck")
	_check(own.wreck_ahead_m == 0.0 and own.wreck_aside_m == 0.0, "The slide ends with the reset")
	_check(last > 5.0 and last < 26.0, "The slide is far shorter than a free second")
	print("CRASH heavy impact: both wrecks slide %.1f m, race position unchanged" % last)


func _rail_wreck() -> void:
	# The wall side of the coast: the rail throws the wreck back.
	# Given a car sliding towards the rail
	var own := _car(150.0, coast.rail_limit_m - 0.05, 40.0)
	own.lateral_mps = VehicleController.OVER_MPS + 4.0
	# When cross the limit
	own.advance(DT, DrivingCommand.new(), coast)
	# Then start the wreck timer
	_check(own.reset_s > 0.0 and own.crashes == 1, "A hard rail hit wrecks the car")
	_check(
		not own.wreck_over and own.wreck_lateral_mps < 0.0, "The wall side throws the wreck back"
	)
	var idle := DrivingCommand.new()
	var widest := 0.0
	while own.reset_s > 0.0:
		own.advance(DT, idle, coast)
		if own.reset_s > 0.0:
			widest = maxf(widest, absf(own.offset_m + own.wreck_aside_m))
	_check(widest <= coast.rail_limit_m + 0.001, "The wreck stays between the rails")
	_check(own.crashes == 1 and coast.lanes.has(own.offset_m), "One reset, back on a lane")


## An active car meets a wreck that still slides: the wreck is solid where it is seen, the
## car is held back or pushed aside, and nobody else is wrecked by it.
func _passing_a_wreck() -> void:
	# Given two cars blocking the road
	var first := _car(200.0, 2.5, 52.0)
	var second := _car(203.0, 2.5, 20.0)
	first.contact(second)
	var idle := DrivingCommand.new()
	for tick in range(12):
		first.advance(DT, idle, coast, [second])
		second.advance(DT, idle, coast, [first])
	var seen := first.distance_m + first.wreck_ahead_m
	_check(first.wreck_ahead_m > 2.0 and first.reset_s > 0.5, "The first wreck is still sliding")
	# When a third car arrives in the same lane at full pace.
	var third := _car(seen - VehicleController.CAR_LENGTH + 0.6, 2.5, 60.0)
	third.contact(first)
	# Then the wreck holds it back without another crash
	_check(third.reset_s == 0.0 and third.crashes == 0, "Hitting a wreck wrecks nobody")
	_check(first.crashes == 1 and first.reset_s > 0.5, "The wreck is not wrecked again")
	_check(
		seen - third.distance_m >= VehicleController.CAR_LENGTH - 0.001,
		"The car does not overlap the wreck it sees"
	)
	_check(is_equal_approx(third.speed_mps, first.wreck_mps), "It is held back to the wreck's pace")
	var held := third.speed_mps
	_check(third.hit_mps > 0.0, "The hit is felt and shown")
	# It stays driveable and never passes through while the wreck slides.
	var gas := DrivingCommand.new()
	gas.throttle = 1.0
	while first.reset_s > 0.0:
		third.advance(DT, gas, coast, [first, second])
		first.advance(DT, idle, coast, [second, third])
		second.advance(DT, idle, coast, [first, third])
		third.contact(first)
		third.contact(second)
		if first.reset_s > 0.0:
			var x := absf(first.offset_m + first.wreck_aside_m - third.offset_m)
			var z := absf(first.distance_m + first.wreck_ahead_m - third.distance_m)
			_check(
				(
					x >= VehicleController.CAR_WIDTH - 0.001
					or z >= VehicleController.CAR_LENGTH - 0.001
				),
				"No overlap with the sliding wreck"
			)
	_check(third.crashes == 0 and third.reset_s == 0.0, "The third car was never wrecked")
	# Once the wrecks are reset it accelerates away again.
	for tick in range(90):
		third.advance(DT, gas, coast, [first, second])
		first.advance(DT, idle, coast, [second, third])
		second.advance(DT, idle, coast, [first, third])
		third.contact(first)
		third.contact(second)
	_check(third.crashes == 0 and third.speed_mps > 12.0, "The third car drives on")
	# A car in another lane passes the wreck untouched.
	var wreck := _car(200.0, 2.5, 0.0)
	var partner := _car(203.0, 2.5, 0.0)
	wreck.speed_mps = 52.0
	wreck.contact(partner)
	var passer := _car(wreck.distance_m - 1.0, -2.5, 60.0)
	passer.contact(wreck)
	_check(passer.hit_mps == 0.0 and passer.speed_mps == 60.0, "The next lane is clear")
	# Alongside and too close, the car is pushed clear instead.
	var close := _car(wreck.distance_m, 2.5 - 1.6, 50.0)
	close.contact(wreck)
	_check(close.crashes == 0 and close.reset_s == 0.0, "A brush with a wreck is no crash")
	_check(
		absf(wreck.offset_m - close.offset_m) >= VehicleController.CAR_WIDTH - 0.001,
		"The car is pushed clear of the wreck"
	)
	_check(close.speed_mps > 45.0, "And keeps its speed")
	# A wreck that went over the edge is out of reach.
	var gone := _car(150.0, -coast.rail_limit_m + 0.05, 45.0)
	gone.lateral_mps = -(VehicleController.OVER_MPS + 4.0)
	gone.advance(DT, idle, coast)
	var by := _car(gone.distance_m, gone.offset_m + 1.0, 50.0)
	by.contact(gone)
	_check(gone.wreck_over and by.hit_mps == 0.0, "A fallen wreck touches nobody")
	print("CRASH passing a wreck: third car held to %.1f m/s, no wreck, no overlap" % held)


## A wreck never carries a car over the finish line. The car finishes by driving across.
func _crash_before_the_line() -> void:
	# Given a field near the line
	var field: Array[VehicleDefinition] = [cars[1], cars[2]]
	var race := RaceDirector.new(coast, cars[0], field, 123)
	var idle := DrivingCommand.new()
	while race.phase == RaceDirector.Phase.COUNTDOWN:
		race.advance(DT, idle)
	for entrant in race.entrants:
		if entrant != race.player:
			entrant.vehicle.distance_m = 300.0
	var own := race.player.vehicle
	var line := float(coast.length_m)
	# Over the edge at full pace, two metres before the line.
	own.distance_m = line - 2.0
	own.offset_m = -coast.rail_limit_m + 0.05
	own.speed_mps = 60.0
	own.lateral_mps = -(VehicleController.OVER_MPS + 4.0)
	# When crash before finishing
	race.advance(DT, idle)
	# Then a wreck cannot claim the finish
	_check(own.reset_s > 0.0 and own.wreck_over, "Wrecked just before the line")
	var ticks := 0
	var reached := 0.0
	while own.reset_s > 0.0 and ticks < 200:
		race.advance(DT, idle)
		ticks += 1
		reached = maxf(reached, own.distance_m + own.wreck_ahead_m)
		_check(not race.player.finished(), "No finish during the fall")
		_check(own.distance_m < line, "The car's race position stays before the line")
	_check(reached > line, "The wreck itself slid past the line")
	_check(
		not race.player.finished() and race.phase == RaceDirector.Phase.RACING,
		"No finish on recovery"
	)
	_check(own.crashes == 1 and absi(ticks - 59) <= 1, "One reset after one second")
	_check(
		own.distance_m < line and coast.lanes.has(own.offset_m), "Back on a lane before the line"
	)
	var gas := DrivingCommand.new()
	gas.throttle = 1.0
	ticks = 0
	while not race.player.finished() and ticks < 600:
		race.advance(DT, gas)
		ticks += 1
	_check(race.player.finished() and own.distance_m >= line, "A valid finish after driving across")
	_check(own.crashes == 1 and race.result_rank >= 1, "Counted once, with a result")
	print("CRASH before the line: wreck reached %.1f m, finish only after driving across" % reached)


func _over_the_edge() -> void:
	# Given an exposed edge
	var open := -coast.rail_limit_m + 0.05
	# The sea side, outside the tunnel: the hardest hit carries the wreck over.
	var own := _car(150.0, open, 45.0)
	own.lateral_mps = -(VehicleController.OVER_MPS + 4.0)
	# When slide off the road
	own.advance(DT, DrivingCommand.new(), coast)
	# Then fall before resetting
	_check(own.reset_s > 0.0 and own.wreck_over, "The hardest hit goes over the open edge")
	var idle := DrivingCommand.new()
	var widest := 0.0
	var ticks := 0
	while own.reset_s > 0.0 and ticks < 200:
		own.advance(DT, idle, coast)
		ticks += 1
		if own.reset_s > 0.0:
			widest = maxf(widest, -own.offset_m - own.wreck_aside_m)
	_check(widest > coast.half_width_m + 2.0, "The wreck leaves the road")
	_check(absi(ticks - 59) <= 1 and own.crashes == 1, "Exactly one reset after one second")
	_check(coast.lanes.has(own.offset_m) and own.speed_mps == 0.0, "It restarts on the road")
	_check(not own.wreck_over, "The fall ends with the reset")
	print(
		(
			"CRASH over the edge: %.1f m from the centre line, restart on lane %.1f"
			% [widest, own.offset_m]
		)
	)
	# At speed, an angled hit is enough to break through.
	var angled := _car(150.0, open, VehicleController.OVER_SPEED_MPS + 4.0)
	angled.lateral_mps = -(VehicleController.OVER_ANGLE_MPS + 1.0)
	angled.advance(DT, DrivingCommand.new(), coast)
	_check(angled.reset_s > 0.0 and angled.wreck_over, "Fast and at an angle: over the edge")
	widest = 0.0
	while angled.reset_s > 0.0:
		angled.advance(DT, idle, coast)
		if angled.reset_s > 0.0:
			widest = maxf(widest, -angled.offset_m - angled.wreck_aside_m)
	_check(widest > coast.half_width_m + 1.0, "The angled wreck clears the road too")
	_check(coast.lanes.has(angled.offset_m) and angled.crashes == 1, "And restarts on the road")
	# The same angle at lower speed only glances off the rail.
	var slower := _car(150.0, open, VehicleController.OVER_SPEED_MPS - 8.0)
	slower.lateral_mps = -(VehicleController.OVER_ANGLE_MPS + 1.0)
	slower.advance(DT, DrivingCommand.new(), coast)
	_check(slower.reset_s == 0.0 and slower.crashes == 0, "Slower at the same angle: a glance")
	_check(slower.lateral_mps > 0.0 and slower.speed_mps > 15.0, "The glance stays driveable")
	# A shallow touch at speed is no wreck either.
	var shallow := _car(150.0, open, VehicleController.OVER_SPEED_MPS + 10.0)
	shallow.lateral_mps = -(VehicleController.OVER_ANGLE_MPS - 3.0)
	shallow.advance(DT, DrivingCommand.new(), coast)
	_check(shallow.reset_s == 0.0 and shallow.crashes == 0, "A shallow touch at speed: a glance")
	# A hard hit at low speed wrecks the car but leaves it on the road.
	var softer := _car(150.0, open, VehicleController.OVER_SPEED_MPS - 4.0)
	softer.lateral_mps = -(VehicleController.IMPACT_MPS + 2.0)
	softer.advance(DT, DrivingCommand.new(), coast)
	_check(softer.reset_s > 0.0 and not softer.wreck_over, "A lesser wreck stays on the road")
	# The tunnel has walls on both sides.
	var inside := _car(340.0, open, 45.0)
	inside.lateral_mps = -(VehicleController.OVER_MPS + 4.0)
	inside.advance(DT, DrivingCommand.new(), coast)
	_check(inside.reset_s > 0.0 and not inside.wreck_over, "Nobody leaves the road in the tunnel")
	# A track without an open side keeps every wreck.
	var hills := TrackQuery.new(load("res://tests/fixtures/hills.tres"))
	var walled := _car(60.0, -hills.rail_limit_m + 0.05, 45.0)
	walled.lateral_mps = -(VehicleController.OVER_MPS + 4.0)
	walled.advance(DT, DrivingCommand.new(), hills)
	_check(walled.reset_s > 0.0 and not walled.wreck_over, "No open side, no fall")


## In the race scene the wreck tumbles and is thrown up, the camera stays upright, the
## picture darkens and clears, and the body is back on its wheels after the reset.
func _wreck_visuals_and_camera() -> void:
	# Given cars alongside
	var scene: Node = preload("res://race/coastal_race.tscn").instantiate()
	scene.traffic_count = 0
	root.add_child(scene)
	while scene.race.phase == RaceDirector.Phase.COUNTDOWN:
		await physics_frame
	var own: VehicleController = scene.driver
	var shell: Node3D = scene.get_node("Car/Shell")
	var camera: Camera3D = scene.get_node("Car/Camera")
	# Body turns give way to a car that is close beside.
	var beside: VehicleController = scene.race.entrants[0].vehicle
	own.distance_m = 150.0
	own.offset_m = 2.5
	beside.distance_m = 150.0
	# When vary their clearance
	beside.offset_m = 2.5 + VehicleController.CAR_WIDTH
	# Then limit visual rotation
	_check(scene._clear_turn(own, 0.5) == 0.0, "No visible turn into a car alongside")
	beside.offset_m = 2.5 + VehicleController.CAR_WIDTH + 0.5
	var some: float = scene._clear_turn(own, 0.5)
	_check(some > 0.1 and some < 0.5, "The turn opens up as the cars part")
	beside.distance_m = 400.0
	_check(scene._clear_turn(own, 0.5) == 0.5, "A car on its own turns freely")
	# A glance off the wall-side rail marks the right flank. The marks are only paint.
	var body := shell.get_node("Body") as MeshInstance3D
	var paint := body.material_override as ShaderMaterial
	_check(not scene.scuffs.has(own), "A fresh car carries no marks")
	own.offset_m = scene.road.rail_limit_m - 0.02
	own.speed_mps = 30.0
	own.lateral_mps = 9.0
	await physics_frame
	await physics_frame
	var marks: Vector4 = scene.scuffs.get(own, Vector4.ZERO)
	_check(own.crashes == 0 and own.reset_s == 0.0, "The glance is no wreck")
	_check(
		marks.y > 0.1 and marks.x == 0.0 and marks.z == 0.0, "Only the side that was hit is marked"
	)
	_check(marks.y <= 1.0, "Marks stay light")
	_check(paint.get_shader_parameter("scuffs") == marks, "The paint shows the marks")
	var twin := VehicleController.new(own.profile)
	for field: String in ["distance_m", "offset_m", "speed_mps", "lateral_mps", "steer", "yaw"]:
		twin.set(field, own.get(field))
	twin.shunt = own.shunt
	twin.steering_hold = own.steering_hold
	twin.drift_amount = own.drift_amount
	twin.nitro_s = own.nitro_s
	var gas := DrivingCommand.new()
	gas.throttle = 1.0
	var marked_car := VehicleController.new(own.profile)
	for field: String in ["distance_m", "offset_m", "speed_mps", "lateral_mps", "steer", "yaw"]:
		marked_car.set(field, own.get(field))
	marked_car.shunt = own.shunt
	marked_car.steering_hold = own.steering_hold
	marked_car.drift_amount = own.drift_amount
	marked_car.nitro_s = own.nitro_s
	scene.scuffs[marked_car] = Vector4.ONE
	for tick in range(60):
		twin.advance(DT, gas, scene.road)
		marked_car.advance(DT, gas, scene.road)
	_check(
		twin.distance_m == marked_car.distance_m and twin.speed_mps == marked_car.speed_mps,
		"A marked car drives exactly like a clean one"
	)
	scene.scuffs.erase(marked_car)
	own.lateral_mps = 0.0
	# The player goes over the edge on the sea side.
	own.distance_m = 150.0
	own.offset_m = -scene.road.rail_limit_m + 0.05
	own.speed_mps = 45.0
	own.lateral_mps = -(VehicleController.OVER_MPS + 4.0)
	var crashes := own.crashes
	var tipped := false
	var thrown := 0.0
	var fallen := 0.0
	var dark := 0.0
	var ticks := 0
	var slowest := 1.0
	var early := 0.0
	await physics_frame
	var clock: float = scene.race.time_s
	_check(own.reset_s > 0.0 and own.wreck_over, "The player's wreck goes over the edge")
	while own.reset_s > 0.0 and ticks < 200:
		tipped = tipped or shell.transform.basis.y.y < 0.0
		thrown = maxf(thrown, shell.position.y)
		fallen = minf(fallen, shell.position.y)
		dark = maxf(dark, scene.blackout)
		slowest = minf(slowest, scene.crash_pace)
		_check(own.reset_s <= 0.0 or not shell.get_node("Contact").visible, "No shadow in the air")
		if own.reset_s > 0.45 and own.reset_s < 0.85:
			early = maxf(early, scene.blackout)
		# The mount looks 10 degrees down. Upright means it never tips further.
		_check(
			camera.global_basis.y.dot(scene.get_node("Car").global_basis.y) > 0.97, "Upright camera"
		)
		await physics_frame
		ticks += 1
	_check(tipped, "The body turns upside down")
	_check(thrown > 1.5, "The body is thrown up")
	_check(fallen < -8.0, "Over the edge the body falls below the road")
	_check(dark > 0.8, "The picture darkens for the fall")
	_check(own.crashes == crashes + 1, "Exactly one reset")
	_check(absf(scene.race.time_s - clock - 1.0) < 0.05, "After one second of race time")
	_check(slowest < 0.35 and ticks > 150 and ticks < 220, "The whole wreck is slow motion")
	_check(early > 0.35 and early < 0.5, "Dark from the hit on, and the car still visible")
	_check(shell.visible and shell.position.is_zero_approx(), "The body is back on the road")
	_check(shell.transform.basis.y.y > 0.99, "The body is back on its wheels")
	_check(shell.get_node("Contact").visible, "The shadow is back on the road")
	_check(scene.road.lanes.has(own.offset_m), "On a lane")
	var breaks: PackedVector3Array = scene.course.rail_breaks
	_check(absf(breaks[0].x - 150.0) < 3.0 and breaks[0].y == -1.0, "The rail is marked at the hit")
	_check(breaks[0].z == 1.0 and breaks[1] == Vector3.ZERO, "Torn open, once")
	var shown: PackedVector3Array = scene.route.paving.get_shader_parameter("rail_breaks")
	_check(shown == breaks, "The road surface shows the damage")
	scene._restart()
	_check(scene.course.rail_breaks[0] == Vector3.ZERO, "A new race mends the rail")
	_check(scene.scuffs.is_empty(), "A new race starts with clean cars")
	while scene.race.phase == RaceDirector.Phase.COUNTDOWN:
		await physics_frame
	for tick in range(40):
		await physics_frame
	_check(scene.blackout == 0.0, "The picture clears after the reset")
	print("CRASH scene: thrown %.1f m up, fallen %.1f m, darkest %.2f" % [thrown, fallen, dark])
	root.remove_child(scene)
	scene.free()
	await process_frame
