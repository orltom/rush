class_name VehicleDefinition
extends Resource
## One car as data: a stable id, a name, its look and the values the shared vehicle
## controller drives with.

@export var id: StringName
@export var display_name := ""
@export var paint := Color.WHITE
## One of CarBodies.SHAPES. It has no effect on driving.
@export var body := CarBodies.DEFAULT
@export var model: PackedScene
@export var preview: Texture2D
@export var mass_kg := 1440.0
@export var power_w := 306000.0
@export var launch_n := 13750.0
@export var brake_n := 16400.0
@export var grip := 1.24
@export var response_s := 0.19
@export var steer_limit := 0.23
## How far the tail steps out under the handbrake. 1 is neutral.
@export var tail_slide := 1.0
## Firmness of the springs. It shows in the body motion only. 1 is neutral.
@export var ride_stiffness := 1.0
## A car without a voice of its own borrows one, see CarSounds.
@export var sound: VehicleSound


func validation_error() -> String:
	if not String(id).is_valid_identifier():
		return "Invalid vehicle ID"
	if display_name.strip_edges().is_empty():
		return "Missing vehicle name"
	if not is_equal_approx(paint.a, 1.0):
		return "Paint must be opaque"
	var error := _look_error()
	return error if not error.is_empty() else _driving_error()


func _look_error() -> String:
	if not CarBodies.SHAPES.has(body):
		return "Unknown body"
	if model == null or preview == null:
		return "Missing model or image"
	return sound.validation_error() if sound else ""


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
