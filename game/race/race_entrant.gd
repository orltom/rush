class_name RaceEntrant
extends RefCounted
## One car in a race. The player has no driver. Rivals carry the driver that steers them.

var label: String
var vehicle: VehicleController
var driver: AiDriver
var finish_s := -1.0


func _init(title: String, car: VehicleController, pilot: AiDriver = null) -> void:
	label = title
	vehicle = car
	driver = pilot


func finished() -> bool:
	return finish_s >= 0.0
