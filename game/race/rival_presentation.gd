class_name RivalPresentation
extends RefCounted
## Everything that shows and sounds one rival: the car, its wheels, engine and nitro
## flames. The race keeps one per entrant, so the parts of a rival cannot get mixed up.

const Preview := preload("res://vehicles/models/preview_car.gd")
const Flames := preload("res://vehicles/effects/nitro_trails.gd")

var car := Node3D.new()
var wheels: ShaderMaterial
var engine := PassingEngine.new()
var flames := Flames.new()


func _init(parent: Node) -> void:
	parent.add_child(car)
	car.add_child(engine)
	car.add_child(flames)


## Take over another car, for example when the player picks a different one.
func fit(definition: VehicleDefinition, look: Dictionary) -> void:
	wheels = Preview.racer(car, definition, look)
	engine.fit(definition)


func show_nitro(vehicle: VehicleController, body: Transform3D) -> void:
	flames.level(body)
	flames.update_effect(vehicle.boost, vehicle.time_s, vehicle.speed_mps)
