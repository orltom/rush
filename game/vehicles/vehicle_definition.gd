class_name VehicleDefinition
extends Resource
## One car as data: a stable id, a name, its paint and the values the shared vehicle
## model drives with. An optional authored shell shares the procedural running gear.

@export var id: StringName
@export var display_name := ""
@export var paint := Color.WHITE
## Shape of the development car, one of CarBodies.SHAPES. It has no effect on driving.
@export var body := CarBodies.DEFAULT
@export var model: PackedScene
@export var preview: Texture2D
@export var mass_kg := 0.0
@export var power_w := 0.0
@export var launch_n := 0.0
@export var brake_n := 0.0
@export var grip := 0.0
@export var response_s := 0.0
@export var steer_limit := 0.0
## How far the tail steps out under the handbrake. 1 is neutral.
@export var tail_slide := 1.0
## Firmness of the springs. It shows in the body motion only. 1 is neutral.
@export var ride_stiffness := 1.0
## How the car sounds. A car without a voice of its own borrows one, see CarSounds.
@export var sound: VehicleSound


func validation_error() -> String:
	if id.is_empty() or not String(id).is_valid_identifier():
		return "Invalid vehicle id"
	if display_name.strip_edges().is_empty():
		return "Missing vehicle name"
	if not is_equal_approx(paint.a, 1.0):
		return "Paint must be opaque"
	if not CarBodies.SHAPES.has(body):
		return "Unknown body"
	if sound != null and not sound.validation_error().is_empty():
		return sound.validation_error()
	return _driving_error()


func _driving_error() -> String:
	if not _within(mass_kg, 600.0, 3000.0):
		return "Mass out of range"
	if not _within(power_w, 50000.0, 1500000.0):
		return "Power out of range"
	if not _within(launch_n, 2000.0, 40000.0) or not _within(brake_n, 4000.0, 40000.0):
		return "Drive or brake force out of range"
	if not _within(grip, 0.6, 2.5):
		return "Grip out of range"
	if not _within(response_s, 0.05, 0.6) or not _within(steer_limit, 0.05, 0.5):
		return "Steering out of range"
	var balanced := _within(tail_slide, 0.6, 1.5) and _within(ride_stiffness, 0.5, 2.0)
	return "" if balanced else "Balance out of range"


func _within(value: float, low: float, high: float) -> bool:
	return is_finite(value) and value >= low and value <= high
