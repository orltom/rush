class_name TrafficFlow
extends RefCounted
## Civilian cars share the driving model and stay out of the race standings.

const FIRST_M := 150.0
const PITCH_M := 70.0
const SCATTER_M := 24.0
const FINISH_MARGIN_M := 60.0
const CRUISE_MPS := Vector2(21.0, 27.0)
const CAR_LENGTH_M := 4.4

var cars: Array[VehicleController] = []

var _lane: Dictionary[VehicleController, float] = {}
var _cruise: Dictionary[VehicleController, float] = {}


func _init(road: TrackQuery, seed_value: int) -> void:
	# Everyday cars differ in the picture only. They all drive alike.
	var profile := VehicleDefinition.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 17
	var free_lane := rng.randi_range(0, road.lanes.size() - 1)
	for index in range(2):
		var distance := FIRST_M + index * PITCH_M + rng.randf_range(0.0, SCATTER_M)
		if distance > road.length_m - FINISH_MARGIN_M:
			break
		var lane := rng.randi_range(0, road.lanes.size() - 2)
		lane += int(lane >= free_lane)
		var pace := rng.randf_range(CRUISE_MPS.x, CRUISE_MPS.y)
		var car := VehicleController.new(profile, road)
		car.distance_m = distance
		car.offset_m = road.lanes[lane]
		car.speed_mps = pace
		_lane[car] = car.offset_m
		_cruise[car] = pace
		cars.append(car)


func command(car: VehicleController, others: Array[VehicleController]) -> DrivingCommand:
	var pace := _cruise[car]
	for other in others:
		var gap := other.distance_m - car.distance_m - CAR_LENGTH_M
		var beside := (
			absf(other.offset_m - car.offset_m) >= VehicleController.HALF_WIDTH_M * 2.0 + 0.4
		)
		if other == car or beside or gap < -CAR_LENGTH_M:
			continue
		if gap < 8.0 + car.speed_mps * 1.2:
			pace = minf(pace, other.speed_mps if gap > 8.0 else 0.0)
	var drive := DrivingCommand.new()
	drive.throttle = clampf((pace - car.speed_mps) * 0.3, 0.0, 1.0)
	drive.brake = clampf((car.speed_mps - pace - 1.0) * 0.3, 0.0, 1.0)
	drive.steer = clampf((_lane[car] - car.offset_m) * 0.22, -1.0, 1.0)
	return drive
