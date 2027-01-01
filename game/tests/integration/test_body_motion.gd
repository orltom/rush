extends SceneTree
## Springs, nitro flames and the gauge. All of it is picture only: the car drives the same.

const DT := 1.0 / 60.0
const Preview := preload("res://vehicles/models/preview_car.gd")
const Impacts := preload("res://vehicles/effects/impact_sparks.gd")
const Flames := preload("res://vehicles/effects/nitro_trails.gd")

var failed := false
var road := TestCourse.new()
var cars := VehicleCatalog.new().all()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok and not failed:
		push_error(message)
		failed = true


func _run() -> void:
	_weight_moves()
	_nitro_squats_the_tail()
	_side_hit_lifts_one_axle_first()
	_wheels_stay_down()
	_closed_from_below()
	_redress()
	_side_wreck_tumbles_axle_by_axle()
	await _flames()
	_impacts()
	if not failed:
		print("EVENT BODY_OK")
	await preload("res://tests/fixtures/quiet_exit.gd").settle(self)
	quit(1 if failed else 0)


func _nose(spring: Suspension) -> float:
	return (spring.travel[0] + spring.travel[1]) * 0.5


func _tail(spring: Suspension) -> float:
	return (spring.travel[2] + spring.travel[3]) * 0.5


## Drive on the straight and return the average pose of the last half second.
func _settle(car: VehicleController, command: DrivingCommand, spring: Suspension) -> Vector2:
	var sum := Vector2.ZERO
	for tick in range(90):
		car.distance_m = 20.0
		car.offset_m = 0.0
		car.advance(DT, command, road)
		spring.advance(DT, car, 0.0)
		if tick >= 60:
			sum += Vector2(_nose(spring), _tail(spring)) / 30.0
	return sum


func _weight_moves() -> void:
	# Given a car at speed
	var car := VehicleController.new(cars[0])
	var spring := Suspension.new()
	var command := DrivingCommand.new()
	car.speed_mps = 12.0
	# When it accelerates, brakes and turns
	command.throttle = 1.0
	var gas := _settle(car, command, spring)
	command.throttle = 0.0
	command.brake = 1.0
	car.speed_mps = 60.0
	var brake := _settle(car, command, spring)
	# Then the tail sinks under power and the nose under the brakes
	_check(gas.x > 0.01 and gas.y < -0.01, "Power squats the tail")
	_check(brake.x < -0.01 and brake.y > 0.01, "Brakes dip the nose")
	# A car in a right-hand bend leans to the left.
	spring = Suspension.new()
	car = VehicleController.new(cars[0])
	car.speed_mps = 40.0
	for tick in range(120):
		spring.advance(DT, car, 0.008)
	_check(spring.body().basis.x.y > 0.01, "The body leans out of the bend")
	# Soft springs move further than firm ones.
	var angles := PackedFloat32Array()
	for profile in [cars[1], cars[2]]:
		spring = Suspension.new()
		car = VehicleController.new(profile)
		car.speed_mps = 40.0
		for tick in range(120):
			spring.advance(DT, car, 0.004)
		angles.append(spring.body().basis.x.y)
	_check(angles[0] > angles[1] * 1.2, "Power rides softer than Handling")
	car.reset_s = 0.5
	spring.advance(DT, car, 0.0)
	_check(spring.body() == Transform3D.IDENTITY, "A reset car starts level")


func _nitro_squats_the_tail() -> void:
	# Given two equal cars at the same pace
	var plain := Suspension.new()
	var boosted := Suspension.new()
	var car := VehicleController.new(cars[0])
	car.speed_mps = 50.0
	var pushed := VehicleController.new(cars[0])
	pushed.speed_mps = 50.0
	pushed.boost = true
	# When one of them uses nitro
	for tick in range(120):
		plain.advance(DT, car, 0.0)
		boosted.advance(DT, pushed, 0.0)
	# Then its rear axle is pressed down further, and the nose comes up a little
	_check(_tail(boosted) < _tail(plain) - 0.025, "Nitro presses the rear axle down")
	_check(_nose(boosted) > _nose(plain) + 0.008, "And lifts the nose slightly")


func _side_hit_lifts_one_axle_first() -> void:
	# Given a rail hit on the right with the nose pointing at the rail, and with the tail
	for yaw: float in [0.2, -0.2]:
		var spring := Suspension.new()
		var car := VehicleController.new(cars[0])
		car.speed_mps = 35.0
		for tick in range(180):
			spring.advance(DT, car, 0.0)
		spring.hit(12.0, Vector2(VehicleController.CAR_WIDTH * 0.5, 0.0), yaw)
		var nose := 0.0
		var tail := 0.0
		# When the springs take the hit
		for tick in range(60):
			spring.advance(DT, car, 0.0)
			nose = maxf(nose, spring.travel[1])
			tail = maxf(tail, spring.travel[3])
		# Then the axle that touched jumps clearly higher than the other one
		var near := nose if yaw > 0.0 else tail
		var far := tail if yaw > 0.0 else nose
		_check(near > far * 1.6, "The struck axle jumps higher")
		_check(near > Suspension.DROOP_M and near < 0.45, "The jump stays believable")
		for tick in range(240):
			spring.advance(DT, car, 0.0)
		_check(absf(_nose(spring)) < 0.02 and absf(_tail(spring)) < 0.02, "The springs settle")


func _wheels_stay_down() -> void:
	# Given a car whose body leans and dives
	var car := Node3D.new()
	root.add_child(car)
	Preview.build(car, Color.RED, true)
	var spring := Suspension.new()
	spring.travel = PackedFloat32Array([-0.06, -0.02, 0.05, 0.03])
	# When the wheels are set
	spring.set_wheels(car, 0.3)
	# Then they stand on the road although the body moved
	for wheel_name in Suspension.NAMES:
		var place := spring.body() * (car.get_node(wheel_name) as Node3D).transform
		_check(absf(place.origin.y - Suspension.Wheel.RADIUS) < 0.001, "Wheel on the road")
	# A corner thrown up beyond its reach takes its wheel along.
	spring.travel = PackedFloat32Array([0.0, 0.4, 0.0, 0.0])
	spring.set_wheels(car, 0.0)
	var lifted := spring.body() * (car.get_node("FrontRight") as Node3D).transform
	var opposite := spring.body() * (car.get_node("RearLeft") as Node3D).transform
	_check(lifted.origin.y > Suspension.Wheel.RADIUS + 0.05, "A thrown corner lifts its wheel")
	_check(absf(opposite.origin.y - Suspension.Wheel.RADIUS) < 0.001, "The far wheel stays down")
	car.free()


## A car without headlights can change its body again and again. Its parts belong to Preview.
func _redress() -> void:
	# Given a traffic car
	var car := Node3D.new()
	root.add_child(car)
	var own := Node3D.new()
	car.add_child(own)
	# When it takes other bodies in turn
	for body: StringName in [&"wagon", &"sedan", &"wagon"]:
		Preview.dress(car, body, Color.GRAY, {}, false)
		# Then it carries one body, no beam, and keeps what the caller added
		_check(car.get_meta("body") == body, "The new body is on")
		_check(car.find_children("Body*", "MeshInstance3D", true, false).size() == 1, "One body")
		_check(car.get_node_or_null("Headlights") == null, "Traffic carries no beam")
		_check(is_instance_valid(own) and own.get_parent() == car, "Other children stay")
	Preview.dress(car, &"wagon", Color.GRAY)
	_check(car.get_node_or_null("Headlights") != null, "Headlights on request")
	car.free()


## A tumbling car shows its belly. Every body has to be closed there and keep clear of the
## road, and no wheel may stand out of the flank.
func _closed_from_below() -> void:
	for body: StringName in CarBodies.SHAPES:
		# Given one of the bodies
		var car := Node3D.new()
		root.add_child(car)
		Preview.dress(car, body, Color.RED)
		# When looking at it from below
		var tray := car.get_node_or_null("Underbody") as MeshInstance3D
		_check(tray != null, "%s has a floor" % body)
		var reach := tray.mesh.get_aabb()
		_check(reach.size.x > 1.6 and reach.size.z > 3.6, "The floor closes the body")
		# Then nothing hangs lower than the springs allow
		var lowest := INF
		var flank := 0.0
		for part: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
			var box := part.transform * part.mesh.get_aabb()
			if part.name == "Body":
				flank = box.end.x
			if not Suspension.NAMES.has(String(part.name)) and part.name != "Contact":
				lowest = minf(lowest, box.position.y)
		_check(lowest > 0.09, "Parts under the car clear the road")
		var wheel := car.get_node("RearRight") as MeshInstance3D
		var out := (wheel.transform * wheel.mesh.get_aabb()).end.x
		_check(out <= flank + 0.02, "Wheels sit within the flank")
		car.free()


func _side_wreck_tumbles_axle_by_axle() -> void:
	# Given a wreck that was hit on the side with its nose
	var scene: Node = preload("res://race/coastal_drive.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	var car: VehicleController = scene.driver
	car.wreck_force = 0.8
	car.crashes = 2
	scene._spring(car).hit(20.0, Vector2(VehicleController.CAR_WIDTH * 0.5, 0.0), 0.3)
	# When it has just left the road
	car.reset_s = VehicleController.RESET_S * 0.94
	var pose: Transform3D = scene._tumble(car)
	var middle: float = scene.TUMBLE_PIVOT_M
	var front := (pose * Vector3(0, middle, -1.33)).y - middle
	var rear := (pose * Vector3(0, middle, 1.33)).y - middle
	# Then the front axle is up while the rear one is still close to the road
	_check(front > rear + 0.4, "The struck axle leaves the road first")
	_check(rear > -0.35 and rear < 0.35, "The other axle is still down")
	scene.free()


func _flames() -> void:
	# Given a car without nitro
	var flames := Flames.new()
	root.add_child(flames)
	await process_frame
	flames.update_effect(false, 1.0, 40.0)
	_check(not flames.visible and flames.power == 0.0, "No flame without nitro")
	# When it ignites
	flames.update_effect(true, 1.0 + DT, 40.0)
	_check(flames.visible and flames.flare > 0.9, "Ignition flares up")
	var seconds := 1.0 + DT
	for tick in range(30):
		seconds += DT
		flames.update_effect(true, seconds, 40.0)
	_check(flames.power == 1.0 and flames.flare == 0.0, "The flame burns steadily")
	# Then a paused clock holds it and the release lets it die down
	var held := flames.glow(seconds)
	flames.update_effect(true, seconds, 40.0)
	_check(flames.glow(seconds) == held, "A pause freezes the flame")
	flames.update_effect(false, seconds + DT, 40.0)
	_check(flames.visible and flames.power < 1.0, "The flame dies down")
	for tick in range(15):
		seconds += DT
		flames.update_effect(false, seconds, 40.0)
	_check(not flames.visible, "And is gone soon after")
	flames.free()
	# The gauge shows the reserve and burns only while nitro is used.
	var scene: Node = preload("res://race/coastal_race.tscn").instantiate()
	root.add_child(scene)
	var gauge: ShaderMaterial = scene.get_node("HUD/Gauge/Boost/Nitro/Flame").material
	scene.driver.nitro_s = 1.0
	scene._refresh()
	_check(is_equal_approx(gauge.get_shader_parameter("level"), 0.25), "Gauge shows the reserve")
	_check(gauge.get_shader_parameter("burning") == 0.0, "No flame on a resting gauge")
	scene.driver.boost = true
	scene.driver.time_s += 0.1
	scene._refresh()
	_check(gauge.get_shader_parameter("burning") > 0.0, "The gauge burns with the nitro")
	scene.free()


func _impacts() -> void:
	# Given the crash effects
	var effects := Impacts.new()
	root.add_child(effects)
	var car := VehicleController.new(cars[0])
	car.speed_mps = 30.0
	car.hit_at = Vector2(VehicleController.CAR_WIDTH * 0.5, 0.0)
	# When the car only scrapes
	car.hit_mps = 0.8
	effects.show_hit(car, Transform3D.IDENTITY, false)
	effects.show_hit(car, Transform3D.IDENTITY, false)
	_check(effects.active_count() == 1, "Scraping throws sparks, but not every tick")
	_check(effects.is_showing(Impacts.Effect.SPARKS), "Sparks along the rail")
	_check(not effects.is_showing(Impacts.Effect.DEBRIS), "A scrape breaks nothing off")
	_check(not effects.is_showing(Impacts.Effect.FIRE), "A scrape does not burn")
	# Then a wreck burns and throws debris, and all of it ends by itself
	car.hit_mps = VehicleController.WRECK_MPS
	effects.show_hit(car, Transform3D.IDENTITY, true)
	_check(effects.is_showing(Impacts.Effect.FIRE), "A wreck burns")
	_check(effects.is_showing(Impacts.Effect.DEBRIS), "And breaks")
	for tick in range(300):
		effects.advance(0.0)
	_check(effects.active_count() == 2, "A pause freezes the crash")
	for tick in range(130):
		effects.advance(DT)
	_check(effects.active_count() == 0, "Nothing is left behind")
	effects.free()
