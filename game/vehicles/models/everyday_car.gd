class_name EverydayCar
extends RefCounted
## The cars of people who are not in the race. Two models from Blender, an estate and a
## delivery van, in many paints and with different things on the roof.

const MODELS := "res://vehicles/models/everyday/%s.glb"
const LOOKS := "res://vehicles/models/everyday/%s_look.png"
const KINDS := "res://vehicles/models/everyday/%s_kind.png"
const SURFACE := preload("res://vehicles/materials/everyday.gdshader")
const WHEEL_SHADER := preload("res://vehicles/materials/wheel.gdshader")
const Preview := preload("res://vehicles/models/preview_car.gd")
const Wheel := preload("res://vehicles/models/sport_wheel.gd")

## Model, paint, what it carries, and for some a second paint with the height it reaches.
const FLEET: Array[Dictionary] = [
	{"model": "estate", "paint": Color("7d2620"), "extra": "RoofBox"},
	{"model": "van", "paint": Color("b9b6ad"), "extra": "Ladder"},
	{"model": "estate", "paint": Color("2f5d73"), "extra": ""},
	{
		"model": "van",
		"paint": Color("c8891f"),
		"extra": "Cooler",
		"second": Color("bdb9ae"),
		"up_to": 1.12
	},
	{"model": "estate", "paint": Color("a8976f"), "extra": "Boards"},
	{
		"model": "van",
		"paint": Color("3c6e8f"),
		"extra": "",
		"second": Color("b4b1a8"),
		"up_to": 1.17
	},
	{"model": "estate", "paint": Color("3f5a3a"), "extra": "RoofBox"},
	{"model": "van", "paint": Color("8c2f28"), "extra": "Ladder"},
	{"model": "estate", "paint": Color("8f969b"), "extra": ""},
	{"model": "van", "paint": Color("4b5258"), "extra": ""},
	{"model": "estate", "paint": Color("b4b2ac"), "extra": "Boards"},
]


## Put a car of the fleet together below `car`. Returns the material that turns its wheels.
static func build(car: Node3D, index: int) -> ShaderMaterial:
	var entry: Dictionary = FLEET[index % FLEET.size()]
	car.set_meta("body", StringName(entry.model))
	var skin := ShaderMaterial.new()
	skin.shader = SURFACE
	skin.set_shader_parameter("look", load(LOOKS % entry.model))
	skin.set_shader_parameter("kind", load(KINDS % entry.model))
	skin.set_shader_parameter("paint", entry.paint)
	if entry.has("second"):
		skin.set_shader_parameter("second", entry.second)
		skin.set_shader_parameter("second_from", entry.up_to)
	Preview._contact_shadow(car)
	var kit: Node = (load(MODELS % entry.model) as PackedScene).instantiate()
	for part: MeshInstance3D in kit.find_children("*", "MeshInstance3D", true, false):
		if part.name not in ["Hull", "Trim", entry.extra]:
			continue
		var shown := MeshInstance3D.new()
		# The race looks for the body under this name to light and to scratch it.
		shown.name = "Body" if part.name == "Hull" else String(part.name)
		shown.mesh = part.mesh
		shown.material_override = skin
		car.add_child(shown)
	kit.free()
	var wheels := ShaderMaterial.new()
	wheels.shader = WHEEL_SHADER
	wheels.set_shader_parameter("radius", Wheel.RADIUS)
	for side: int in [-1, 1]:
		var rim := Wheel.build_plain(side)
		for z: float in [Wheel.AXLES.x, Wheel.AXLES.y]:
			var wheel := MeshInstance3D.new()
			wheel.name = ("Front" if z < 0.0 else "Rear") + ("Left" if side < 0 else "Right")
			wheel.mesh = rim
			wheel.position = Vector3(Wheel.CENTER_X * side, Wheel.RADIUS, z)
			wheel.material_override = wheels
			car.add_child(wheel)
			Preview._wheel_house(car, side, z)
	return wheels
