extends RefCounted
## Each grid position selects a stamped digit. Both meshes are shared across cars.

const PLATE := preload("res://vehicles/models/registration.glb")


static func mount(car: Node3D, slot: int, depth: float, body: StringName) -> void:
	var source := PLATE.instantiate()
	var plate := MeshInstance3D.new()
	plate.name = "Registration"
	var series: String = {&"muscle": "RIDGE", &"wedge": "TIDE"}.get(body, "PACIFIC")
	plate.mesh = source.get_node(series).mesh
	plate.position = Vector3(0, 0.515, depth)
	var digit := MeshInstance3D.new()
	digit.name = "Digit"
	digit.mesh = source.get_node("Digit%d" % (slot + 1)).mesh
	source.free()
	var enamel := StandardMaterial3D.new()
	enamel.vertex_color_use_as_albedo = true
	enamel.roughness = 0.43
	enamel.clearcoat_enabled = true
	enamel.clearcoat = 0.22
	plate.material_override = enamel
	digit.material_override = enamel
	plate.add_child(digit)
	car.add_child(plate)
