extends SceneTree

const DT := 1.0 / 60.0
const HUNDRED := 100.0 / 3.6

var profiles := VehicleCatalog.new().all()
var road := TestCourse.new()
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)


func _run() -> void:
	# Given a balanced baseline
	var balanced := _measure(profiles[0])
	# When measure power and handling
	var power := _measure(profiles[1])
	var handling := _measure(profiles[2])
	# Then preserve distinct performance profiles
	_check(power.x < balanced.x and balanced.x < handling.x, "Acceleration order")
	_check(power.y > balanced.y and balanced.y > handling.y, "Stopping distance order")
	_check(power.z > balanced.z and balanced.z > handling.z, "Top speed order")
	_check(balanced.z > 80.52 and power.z > 88.17 and handling.z > 74.67, "Higher arcade speeds")
	_check(power.w > balanced.w and balanced.w > handling.w, "Corner drift order")
	for profile in profiles:
		_controlled_run(profile)
		_countersteer(profile)
	_nitro()
	_exchange_momentum()
	_lean_on_the_rail()
	_grade_and_steer()
	await _keyboard_replay_and_boost()
	if not failed:
		print("EVENT HANDLING")
	await preload("res://tests/fixtures/quiet_exit.gd").settle(self)
	quit(1 if failed else 0)


func _measure(profile: VehicleDefinition) -> Vector4:
	# Given a stationary car
	var car := VehicleController.new(profile)
	var input := DrivingCommand.new()
	input.throttle = 1
	# When accelerate for ten seconds
	for tick in range(600):
		car.advance(DT, input, road)
		if car.speed_mps >= HUNDRED:
			break
	# Then reach the speed benchmark
	_check(car.speed_mps >= HUNDRED, "Reach 100 km/h")
	var seconds := car.time_s
	car.speed_mps = HUNDRED
	var start := car.distance_m
	input.throttle = 0
	input.brake = 1
	for tick in range(360):
		car.advance(DT, input, road)
		if car.speed_mps == 0:
			break
	_check(car.speed_mps == 0, "Stop at zero")
	var braking := car.distance_m - start
	input.brake = 0
	car.distance_m = 325
	car.speed_mps = 35.0
	for tick in range(60):
		car.advance(DT, input, road)
	var slip := absf(car.offset_m)
	_check(slip > 0 and car.crashes == 0, "Measurable corner drift")
	input.throttle = 1
	car = VehicleController.new(profile)
	for tick in range(5400):
		car.distance_m = 0
		car.advance(DT, input, road)
	_check(car.speed_mps > 60 and car.speed_mps < 100, "Drag limited speed")
	print(
		(
			"PROFILE %s 0-100 %.2f s 100-0 %.2f m top %.1f km/h drift %.2f m"
			% [profile.id, seconds, braking, car.speed_mps * 3.6, slip]
		)
	)
	return Vector4(seconds, braking, car.speed_mps, slip)


func _countersteer(profile: VehicleDefinition) -> void:
	# Given a slide in either bend
	for start in [190.0, 325.0]:
		for braking in [false, true]:
			var car := VehicleController.new(profile)
			car.distance_m = start
			car.speed_mps = 50
			var inside := signf(road.curvature(start))
			car.steer = -inside
			car.lateral_mps = -4 * inside
			var cmd := DrivingCommand.new()
			cmd.throttle = 0 if braking else 1
			cmd.brake = 1 if braking else 0
			cmd.steer = inside
			# When countersteer
			for tick in range(21):
				car.advance(DT, cmd, road)
			# Then recover lateral control
			_check(
				car.lateral_mps * inside > 0.5 and car.yaw * inside > 0,
				"Countersteer at 180 km/h: " + profile.id
			)
			cmd.steer = -inside
			for tick in range(21):
				car.advance(DT, cmd, road)
			_check(car.lateral_mps * inside < -0.5 and car.crashes == 0, "Steer back out")


func _controlled_run(profile: VehicleDefinition) -> void:
	# Given a fresh controller
	var car := VehicleController.new(profile)
	var cmd := DrivingCommand.new()
	var peak := 0.0
	# When drive the test course
	for tick in range(2400):
		var speed := car.speed_mps
		var angle := profile.steer_limit / (1.0 + speed * 0.009)
		var compensation := road.curvature(car.distance_m) * speed * profile.response_s
		cmd.steer = clampf(compensation / angle - car.offset_m * 0.14, -1, 1)
		cmd.throttle = clampf((26.0 - speed) * 0.35, 0, 1)
		car.advance(DT, cmd, road)
		peak = maxf(peak, absf(car.offset_m))
		if car.distance_m >= road.length_m:
			break
	# Then complete the route
	_check(car.distance_m >= road.length_m and peak < 2.5 and car.crashes == 0, "Controlled run")
	print("CONTROL %s %.2f s max offset %.2f m" % [profile.id, car.time_s, peak])


func _nitro() -> void:
	# Given a full boost tank
	var car := VehicleController.new(profiles[0])
	var input := DrivingCommand.new()
	input.throttle = 1
	input.nitro = true
	# When hold nitro
	for tick in range(240):
		car.advance(DT, input, road)
		# Then consume the reserve
		_check(car.boost and car.nitro_s >= 0, "Full four seconds of boost")
	_check(car.nitro_s == 0 and car.speed_mps > 35, "Boost and depletion")
	car.advance(DT, input, road)
	_check(not car.boost and car.nitro_s == 0, "No boost on empty")
	input.nitro = false
	input.throttle = 0
	car.speed_mps = 0
	for tick in range(1200):
		car.advance(DT, input, road)
	_check(is_equal_approx(car.nitro_s, 4.0), "20 second refill")
	car.advance(DT, input, road)
	_check(car.nitro_s <= 4, "Capacity")


func _exchange_momentum() -> void:
	# Given adjacent vehicles
	var car := VehicleController.new(profiles[0])
	var other := VehicleController.new(profiles[1])
	var input := DrivingCommand.new()
	car.lateral_mps = 3
	other.offset_m = 2
	# When resolve contact
	car.contact(other)
	# Then exchange lateral momentum
	_check(other.lateral_mps > 0 and car.lateral_mps < 3 and car.crashes == 0, "Side impulse")
	car.offset_m = road.rail_limit_m
	car.speed_mps = 30
	car.lateral_mps = 2
	car.advance(DT, input, road)
	_check(car.crashes == 0 and car.lateral_mps < 0 and car.speed_mps < 29.9, "Rail deflection")
	_check(car.shunt < 0 and car.hit_mps > 0, "Rail turns the nose back to the road")
	car.lateral_mps = 10
	car.advance(DT, input, road)
	# A hard glance bounces the car off and costs speed. Only a harder hit wrecks it.
	_check(car.crashes == 0 and car.lateral_mps < -2 and car.speed_mps < 22, "Hard rail glance")
	car.offset_m = road.rail_limit_m
	car.speed_mps = 40
	car.lateral_mps = VehicleController.IMPACT_MPS + 3
	car.nitro_s = 1
	car.advance(DT, input, road)
	var start := car.distance_m
	var elapsed := car.time_s
	other.offset_m = 7.5
	other.distance_m = start
	for tick in range(59):
		car.advance(DT, input, road, [other])
	_check(car.reset_s > 0 and car.crashes == 1, "Single crash, still waiting")
	car.advance(DT, input, road, [other])
	_check(car.reset_s == 0 and car.speed_mps == 0 and car.distance_m == start, "Safe reset")
	_check(
		car.nitro_s == 1 and car.offset_m == 2.5 and is_equal_approx(car.time_s - elapsed, 1),
		"Occupied lane and frozen charge"
	)
	car.offset_m = 11
	car.advance(DT, input, road)
	_check(car.crashes == 2, "Off road")
	car = VehicleController.new(profiles[0])
	other.offset_m = 0
	other.distance_m = 4
	other.offset_m = 0.8
	car.speed_mps = 22
	car.contact(other)
	# A shunt below the wreck speed passes momentum on instead of stopping both cars.
	_check(car.crashes == 0 and other.crashes == 0, "Shunt is no wreck")
	_check(
		other.speed_mps > 10 and car.speed_mps < 12 and car.speed_mps > 0, "Shunt passes speed on"
	)
	var momentum := car.profile.mass_kg * car.speed_mps + other.profile.mass_kg * other.speed_mps
	_check(momentum <= car.profile.mass_kg * 22 * 1.001, "Shunt adds no momentum")
	_check(other.lateral_mps > 0 and car.lateral_mps < 0, "Off-centre shunt throws cars apart")
	_check(other.shunt < 0 and car.shunt < 0, "Shunt swings the tails out")
	car = VehicleController.new(profiles[0])
	other = VehicleController.new(profiles[1])
	other.distance_m = 4
	car.speed_mps = VehicleController.WRECK_MPS + 1
	car.contact(other)
	_check(car.crashes == 1 and other.crashes == 1, "Heavy vehicle impact")


## The driver can hold the car against the rail. It touches the metal that is seen, stays
## there and is not steered away.
func _lean_on_the_rail() -> void:
	for side: float in [-1.0, 1.0]:
		# Given a car in the outer lane
		var car := VehicleController.new(profiles[0])
		var input := DrivingCommand.new()
		input.steer = side
		input.throttle = 1.0
		car.offset_m = road.lanes[3] * side
		car.speed_mps = 25.0
		var turned_away := 0.0
		# When the driver keeps steering into the rail
		for tick in range(120):
			car.distance_m = 20.0
			car.hit_mps = 0.0
			car.advance(DT, input, road)
			turned_away = maxf(turned_away, -car.yaw * side)
		# Then flank and rail stay together, sparks included
		var flank := absf(car.offset_m) + VehicleController.CAR_WIDTH * 0.5
		_check(car.crashes == 0 and car.hit_mps > 0.0, "Scraping along the rail")
		_check(absf(flank - road.half_width_m * 0.985) < 0.1, "Touches the rail that is seen")
		_check(turned_away < deg_to_rad(12.0), "The rail does not steer the car away")
		# A free car gets faster in the same time than one that scrapes.
		var free := VehicleController.new(profiles[0])
		free.speed_mps = 25.0
		input.steer = 0.0
		for tick in range(120):
			free.distance_m = 20.0
			free.advance(DT, input, road)
		_check(car.speed_mps < free.speed_mps - 5.0, "Scraping costs speed")
		# And steering away frees the car.
		input.steer = -side
		for tick in range(45):
			car.distance_m = 20.0
			car.advance(DT, input, road)
		_check(absf(car.offset_m) < road.rail_limit_m - 1.0, "Steering away frees the car")


func _grade_and_steer() -> void:
	# Given opposing slopes
	var uphill := VehicleController.new(profiles[0])
	var downhill := VehicleController.new(profiles[0])
	var input := DrivingCommand.new()
	uphill.distance_m = 460
	downhill.distance_m = 560
	uphill.speed_mps = 20
	downhill.speed_mps = 20
	input.steer = 0.4
	for tick in range(30):
		# When advance both cars
		uphill.advance(DT, input, road)
		downhill.advance(DT, input, road)
	# Then grade affects acceleration
	_check(uphill.speed_mps < downhill.speed_mps and uphill.yaw > 0, "Grade and analog steering")
	input.handbrake = true
	var speed := uphill.speed_mps
	for tick in range(20):
		uphill.advance(DT, input, road)
	_check(uphill.speed_mps < speed - 1 and uphill.yaw > 0.08, "Handbrake")


func _keyboard_replay_and_boost() -> void:
	# Given a fresh handling scene
	var scene := preload("res://tests/fixtures/handling.tscn").instantiate()
	root.add_child(scene)
	_wheel_geometry(scene)
	_skids(scene)
	await _stationary_view(scene)
	_progressive_steering(scene)
	# When steer under throttle
	Input.action_press("throttle")
	Input.action_press("right")
	for tick in range(60):
		await physics_frame
	Input.action_release("right")
	# Then check motion and emit the replay sample
	_check(scene.driver.offset_m > -2.5 and scene.driver.yaw > 0, "Keyboard motion")
	for tick in range(240):
		await physics_frame
	print(
		(
			"REPLAY %.6f %.6f %.6f"
			% [scene.driver.distance_m, scene.driver.offset_m, scene.driver.speed_mps]
		)
	)
	scene._restart()
	Input.action_press("right")
	Input.action_press("nitro")
	var camera: Camera3D = scene.get_node("Car/Camera")
	var mount := camera.transform
	var shell: Node3D = scene.get_node("Car/Shell")
	for tick in range(60):
		await physics_frame
	Input.action_release("right")
	Input.action_release("nitro")
	_check(shell.rotation.y < -0.12 and camera.transform == mount, "Side view during boost")
	var focus: float = scene.boost_focus
	_check(focus > 0 and camera.fov == 62, "Nitro focus without camera zoom")
	_check(
		scene.trails.visible and scene.marks.visible and scene.driver.speed_mps > 13,
		"Boost at launch"
	)
	_check(scene.driver.offset_m > -2.5 and scene.driver.yaw > 0, "Keyboard motion")
	Input.action_press("left")
	for tick in range(35):
		await physics_frame
		if tick == 0:
			_check(scene.boost_focus > 0 and scene.boost_focus < focus, "Smooth focus release")
	_check(scene.boost_focus == 0 and camera.fov == 62, "Clear nitro focus")
	_check(
		shell.rotation.y > 0.10 and not scene.trails.visible and not scene.marks.visible,
		"Reverse steering and release boost"
	)
	Input.action_release("left")
	for tick in range(205):
		await physics_frame
	_check(absf(shell.rotation.y) < 0.001 and camera.transform == mount, "Return to centre")
	print(
		(
			"BOOST %.6f %.6f %.6f"
			% [scene.driver.distance_m, scene.driver.offset_m, scene.driver.speed_mps]
		)
	)
	Input.action_release("throttle")
	var key := InputEventKey.new()
	key.keycode = KEY_C
	key.pressed = true
	scene._unhandled_key_input(key)
	await physics_frame
	await physics_frame
	_check(scene.partner.speed_mps > 0, "Contact partner runs")
	key.keycode = KEY_ESCAPE
	scene._unhandled_key_input(key)
	var elapsed: float = scene.driver.time_s
	await physics_frame
	await physics_frame
	_check(scene.driver.time_s == elapsed, "Pause")
	key.keycode = KEY_C
	scene._unhandled_key_input(key)
	for index in range(profiles.size()):
		key.keycode = KEY_1 + index
		scene._unhandled_key_input(key)
		_check(
			scene.driver.profile.id == profiles[index].id and scene.driver.distance_m == 0,
			"Select profile"
		)
		Input.action_press("throttle")
		for tick in range(3000):
			await physics_frame
			if scene.finished:
				break
		Input.action_release("throttle")
		_check(scene.finished and scene.driver.distance_m >= road.length_m, "Reach finish")
		print(
			(
				"RUN %s %.3f s %d resets"
				% [scene.driver.profile.id, scene.driver.time_s, scene.driver.crashes]
			)
		)
		key.keycode = KEY_ENTER
		scene._unhandled_key_input(key)
		_check(
			not scene.finished and scene.driver.time_s == 0 and scene.driver.nitro_s == 4, "Restart"
		)


func _wheel_geometry(scene: Node3D) -> void:
	for owner in ["Car/Shell", "Partner"]:
		for name in ["FrontLeft", "FrontRight", "RearLeft", "RearRight"]:
			var wheel: MeshInstance3D = scene.get_node(owner + "/" + name)
			var bounds := wheel.mesh.get_aabb()
			_check(is_zero_approx(wheel.position.y + bounds.position.y), "Tyre touches road")
			_check(is_equal_approx(bounds.size.y, bounds.size.z), "Round rolling surface")
			if name.begins_with("Rear"):
				_check(
					is_equal_approx(absf(wheel.position.x), scene.skids.HALF_TRACK), "Track width"
				)
				_check(is_equal_approx(wheel.position.z, scene.skids.REAR_AXLE), "Mark origin")


func _stationary_view(scene: Node3D) -> void:
	# Given a parked car
	var shell: Node3D = scene.get_node("Car/Shell")
	var camera: Camera3D = scene.get_node("Car/Camera")
	var start: Vector3 = scene.get_node("Car").position
	var mount := camera.transform
	# When steer
	Input.action_press("left")
	for tick in range(40):
		await physics_frame
	var left: Node3D = shell.get_node("FrontLeft")
	var right: Node3D = shell.get_node("FrontRight")
	# Then keep the camera stable
	_check(
		scene.skids.rows.is_empty() and not scene.get_node("HUD/Edges").visible,
		"Clean when stopped"
	)
	_check(shell.rotation.is_zero_approx(), "Body remains straight at rest")
	_check(left.rotation.y > 0.4 and right.rotation.y > 0.4, "Front wheels steer left")
	Input.action_release("left")
	Input.action_press("right")
	for tick in range(40):
		await physics_frame
	_check(shell.rotation.is_zero_approx(), "No rotation at rest")
	_check(left.rotation.y < -0.4 and right.rotation.y < -0.4, "Front wheels steer right")
	_check(scene.get_node("Car").position == start and scene.driver.speed_mps == 0, "No sliding")
	_check(scene.driver.steering_hold == 0, "No preloaded steering")
	_check(camera.transform == mount and camera.fov == 62.0, "Fixed camera")
	Input.action_release("right")
	scene.driver.speed_mps = 0
	for tick in range(45):
		await physics_frame
	_check(
		(
			absf(shell.rotation.y) < 0.001
			and absf(left.rotation.y) < 0.001
			and absf(right.rotation.y) < 0.001
		),
		"Stationary return to centre"
	)
	scene._restart()


func _skids(scene: Node3D) -> void:
	# Given a moving car
	var car := VehicleController.new(profiles[0])
	var marks = scene.skids
	car.speed_mps = 30
	# When vary the steering input
	car.steer = 0.2
	# Then show marks only during slides
	_check(marks.amount(car, false) == 0 and marks.amount(car, true) > 0.8, "Handbrake threshold")
	car.steer = 0.65
	var light: float = marks.amount(car, false)
	car.steer = 1.0
	_check(light > 0 and marks.amount(car, false) > light, "Progressive rubber")
	var brief: float = marks.amount(car, false)
	car.steering_hold = 1.0
	_check(marks.amount(car, false) > brief, "Held turns leave darker marks")
	car.speed_mps = 0
	marks.record(scene.route.pose, car, 0, true)
	_check(marks.smoke.clouds.is_empty() and marks.rows.is_empty(), "No stationary tyre effects")
	car.speed_mps = 30
	car.steer = 0.2
	marks.record(scene.route.pose, car, 0, false)
	_check(marks.smoke.clouds.is_empty(), "No smoke on small corrections")
	car.steer = -1.0
	marks.record(scene.route.pose, car, 0, false)
	_check(marks.smoke.clouds.size() == 2, "Smoke at both rear tyres")
	car.time_s += 0.5
	car.steer = 0
	marks.record(scene.route.pose, car, 0, false)
	_check(marks.smoke.clouds.is_empty(), "Smoke dissipates")
	car.steer = 1
	for i in range(160):
		car.time_s += DT
		car.distance_m += 0.6
		marks.record(scene.route.pose, car, 0.0, false)
	_check(marks.rows.size() == marks.MAX_ROWS, "Bounded tyre history")
	car.reset_s = 1
	marks.record(scene.route.pose, car, 0.0, false)
	car.reset_s = 0
	car.distance_m += 1
	marks.record(scene.route.pose, car, 0.0, false)
	_check(marks.rows[-2].is_empty(), "Break stroke across reset")
	scene._restart()
	_check(marks.rows.is_empty(), "Clear tyre history on retry")
	_check(marks.smoke.clouds.is_empty(), "Clear smoke on retry")


func _progressive_steering(scene: Node3D) -> void:
	# Given a steering command
	var shell: Node3D = scene.get_node("Car/Shell")
	var cmd := DrivingCommand.new()
	cmd.steer = 1
	var angles: Array[float] = []
	# When sample different speeds
	for speed in [15, 50]:
		scene._restart()
		scene.driver.speed_mps = speed
		for tick in range(1, 61):
			scene.driver.advance(DT, cmd, road)
			if tick in [6, 18, 36, 60]:
				scene._refresh()
				angles.append(-shell.rotation_degrees.y)
	print("TURN ", angles)
	# Then limit wheel angles
	_check(angles[7] > angles[3], "More flank at speed")
	_check(angles[4] >= 3 and angles[4] <= 5, "Short tap")
	_check(angles[5] >= 8 and angles[5] <= 12, "Brief turn")
	_check(angles[6] >= 15 and angles[6] <= 20, "Sustained turn")
	_check(angles[7] >= 20 and angles[7] <= 28, "Full turn")
	scene._restart()
	scene.driver.speed_mps = 50
	cmd.handbrake = true
	for tick in range(60):
		scene.driver.advance(DT, cmd, road)
	scene._refresh()
	print("DRIFT ", -shell.rotation_degrees.y)
	_check(-shell.rotation_degrees.y > 34 and -shell.rotation_degrees.y <= 40.01, "Handbrake drift")
	cmd.handbrake = false
	cmd.steer = 0
	for tick in range(60):
		scene.driver.advance(DT, cmd, road)
	scene._refresh()
	_check(
		absf(shell.rotation_degrees.y) < 1 and scene.driver.drift_amount == 0, "Recover from drift"
	)
	scene._restart()
