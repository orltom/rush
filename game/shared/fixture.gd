extends RefCounted


static func add(
	parent: Node3D, frame: Transform3D, size: Vector3, color: Color, lit := false, oval := false
) -> void:
	var part := MeshInstance3D.new()
	part.transform = frame
	if oval:
		var dome := SphereMesh.new()
		dome.radial_segments = 24
		dome.rings = 8
		part.mesh = dome
		part.scale = size
	else:
		var box := BoxMesh.new()
		box.size = size
		part.mesh = box
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	if lit:
		surface.emission_enabled = true
		surface.emission = color
		surface.emission_energy_multiplier = 3.0
	part.material_override = surface
	parent.add_child(part)


static func glow(parent: Node3D, frame: Transform3D, size: Vector2, tint: Color) -> void:
	var part := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	part.mesh = quad
	part.transform = frame
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://shared/shaders/glow.gdshader")
	surface.set_shader_parameter("tint", tint)
	part.material_override = surface
	parent.add_child(part)
