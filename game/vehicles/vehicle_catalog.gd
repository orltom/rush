class_name VehicleCatalog
extends RefCounted
## The cars the game offers, in the order of the selection.

# Loaded when a catalog is made: a preload here would pull the data in while the
# definition script that it depends on is still being compiled.
const SOURCES: Array[String] = [
	"res://vehicles/definitions/balanced.tres",
	"res://vehicles/definitions/power.tres",
	"res://vehicles/definitions/handling.tres",
]

var _vehicles: Array[VehicleDefinition] = []


func _init() -> void:
	for path in SOURCES:
		var vehicle := load(path) as VehicleDefinition
		if not register(vehicle):
			push_error("%s: %s" % [path, vehicle.validation_error() if vehicle else "no vehicle"])


func register(vehicle: VehicleDefinition) -> bool:
	if vehicle == null or not vehicle.validation_error().is_empty() or find(vehicle.id) != null:
		return false
	_vehicles.append(vehicle)
	return true


func find(id: StringName) -> VehicleDefinition:
	for vehicle in _vehicles:
		if vehicle.id == id:
			return vehicle
	return null


func all() -> Array[VehicleDefinition]:
	return _vehicles.duplicate()
