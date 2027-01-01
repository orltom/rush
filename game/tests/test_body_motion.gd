extends SceneTree

const DT := 1.0 / 60.0
const TRACK := preload("res://tracks/short_coast.tres")

var _failed := false


func _initialize() -> void:
	_weight_moves()
	_drift_refills_nitro()
	_camera_recovers()
	if not _failed:
		print("Handling and camera scenarios passed")
	quit(1 if _failed else 0)


func _weight_moves() -> void:
	# Given a car at speed with four independent springs.
	var car := _new_car()
	var spring := Suspension.new()
	var command := DrivingCommand.new()
	car.speed_mps = 12.0

	# When it accelerates, brakes and takes a bend.
	command.throttle = 1.0
	var gas := _settle(car, command, spring)
	command.throttle = 0.0
	command.brake = 1.0
	car.speed_mps = 60.0
	var brake := _settle(car, command, spring)
	car.speed_mps = 40.0
	for tick in range(120):
		spring.advance(DT, car, 0.008)

	# Then power squats the tail, braking dips the nose and the body leans out.
	_expect(gas.x > 0.01 and gas.y < -0.01, "Power squats the tail")
	_expect(brake.x < -0.01 and brake.y > 0.01, "Brakes dip the nose")
	_expect(spring.body().basis.x.y > 0.01, "The body leans out of the bend")
	car.reset_s = 0.5
	spring.advance(DT, car, 0.0)
	_expect(spring.body() == Transform3D.IDENTITY, "A recovering car sits level")


func _settle(car: VehicleController, command: DrivingCommand, spring: Suspension) -> Vector2:
	var sum := Vector2.ZERO
	for tick in range(90):
		car.distance_m = 0.0
		car.offset_m = 0.0
		car.step(command, DT)
		spring.advance(DT, car, 0.0)
		if tick >= 60:
			var nose := (spring.travel[0] + spring.travel[1]) * 0.5
			var tail := (spring.travel[2] + spring.travel[3]) * 0.5
			sum += Vector2(nose, tail) / 30.0
	return sum


func _drift_refills_nitro() -> void:
	# Given a moving car entering the bend with an empty tank.
	var car := _new_car()
	car.distance_m = 0.0
	car.offset_m = 0.0
	car.speed_mps = 32.0
	car.nitro_s = 0.0
	var command := DrivingCommand.new()
	command.steer = -1.0
	command.handbrake = true
	command.nitro = true

	# When it uses the handbrake and steers into the bend.
	for tick in range(24):
		car.step(command, DT)

	# Then the tail slides and the drift adds nitro even while the boost key is held.
	_expect(car.drift_amount > VehicleController.DRIFT_FROM, "The car starts a drift")
	_expect(car.nitro_s > 0.0 and not car.boost, "Drifting refills the tank")


func _camera_recovers() -> void:
	# Given a car moving sideways under nitro.
	var car := _new_car()
	var chase := ChaseMotion.new()
	car.lateral_mps = 6.0
	car.boost = true

	# When the camera follows the car and it then crashes.
	for tick in range(12):
		chase.advance(DT, car, false)
	_expect(
		chase.camera_sway.x > 0.1 and chase.camera_sway.y > 0.1, "Camera tracks drift and nitro"
	)
	car.reset_s = 1.0
	for tick in range(90):
		chase.advance(DT, car, false)

	# Then sway and the wider field of view settle back to neutral.
	_expect(chase.camera_sway.length() < 0.01, "Camera returns to neutral during recovery")


func _new_car() -> VehicleController:
	return VehicleController.new(VehicleDefinition.new(), TrackQuery.new(TRACK))


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)
