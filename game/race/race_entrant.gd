class_name RaceEntrant
extends RefCounted

var vehicle: VehicleController
var driver: AiDriver
var finish_s := -1.0


func _init(car: VehicleController) -> void:
	vehicle = car


func finished() -> bool:
	return finish_s >= 0.0
