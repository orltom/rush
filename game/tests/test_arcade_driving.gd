extends SceneTree

const TRACK := preload("res://tracks/short_coast.tres")
const TICK_S := 1.0 / 60.0

var _failed := false


func _initialize() -> void:
	_drive_and_brake()
	_use_and_refill_nitro()
	_recover_from_a_crash()
	_drive_to_finish()
	if not _failed:
		print("Arcade driving scenarios passed")
	quit(1 if _failed else 0)


func _drive_and_brake() -> void:
	# Given a car at rest on the grid.
	var car := _new_car()
	var command := DrivingCommand.new()
	var start := car.distance_m
	var lane := car.offset_m

	# When the player accelerates, steers and brakes.
	command.throttle = 1.0
	_advance(car, command, 85)
	command.steer = 1.0
	_advance(car, command, 22)
	var moving_speed := car.speed_mps
	command.steer = 0.0
	command.throttle = 0.0
	command.brake = 1.0
	_advance(car, command, 90)

	# Then it moves forward, changes lateral position and comes to a stop.
	_expect(car.distance_m > start + 5, "Acceleration moves the car forward")
	_expect(car.offset_m > lane, "Right steering moves the car to the right")
	_expect(moving_speed > 5.0 and is_zero_approx(car.speed_mps), "Braking stops the car")


func _use_and_refill_nitro() -> void:
	# Given two identical cars with full nitro tanks.
	var boosted := _new_car()
	var normal := _new_car()
	var command := DrivingCommand.new()
	command.throttle = 1.0

	# When one car uses nitro and then releases it.
	_advance(normal, command, 60)
	command.nitro = true
	_advance(boosted, command, 60)
	var boosted_speed := boosted.speed_mps
	var remaining := boosted.nitro_s
	command.nitro = false
	_advance(boosted, command, 60)

	# Then it went faster, used its supply and started to refill.
	_expect(boosted_speed > normal.speed_mps, "Nitro increases speed")
	_expect(remaining < VehicleController.CAPACITY_S, "Nitro consumes the supply")
	_expect(boosted.nitro_s > remaining, "The supply refills after release")


func _recover_from_a_crash() -> void:
	# Given a fast moving car near the outside edge.
	var car := _new_car()
	car.speed_mps = 38.0
	car.lateral_mps = 13.0
	car.offset_m = car.track.half_width_m - VehicleController.HALF_WIDTH_M - 0.05
	var command := DrivingCommand.new()
	command.steer = 1.0
	command.throttle = 1.0

	# When the car hits the edge hard.
	car.step(command, TICK_S)

	# Then it stops at the impact station and ignores input during recovery.
	_expect(car.reset_s > 0.0, "A hard impact starts recovery")
	var impact := car.distance_m
	_advance(car, command, 59)
	_expect(car.reset_s > 0.0 and car.distance_m == impact, "Recovery takes one second")
	command.steer = 0.0
	_advance(car, command, 1)
	_expect(car.reset_s == 0.0 and car.offset_m in car.track.lanes, "The car resets in a lane")
	_advance(car, command, 15)
	_expect(car.distance_m > impact and car.speed_mps > 0.0, "The car drives again after recovery")


func _drive_to_finish() -> void:
	# Given the short route and a car in a middle lane.
	var car := _new_car()
	car.offset_m = car.track.lanes[2]
	var command := DrivingCommand.new()
	command.throttle = 1.0

	# When a test driver steers to stay in its lane.
	for tick in range(3600):
		command.steer = clampf((car.track.lanes[2] - car.offset_m) * 0.2, -1.0, 1.0)
		car.step(command, TICK_S)
		if car.distance_m >= car.track.length_m:
			break

	# Then the car reaches the finish and stops at the end of the road.
	_expect(car.distance_m == car.track.length_m, "The car can drive the whole short route")
	_expect(car.speed_mps == 0.0, "The car stops at the finish")


func _new_car() -> VehicleController:
	return VehicleController.new(VehicleDefinition.new(), TrackQuery.new(TRACK))


func _advance(car: VehicleController, command: DrivingCommand, ticks: int) -> void:
	for tick in range(ticks):
		car.step(command, TICK_S)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)
