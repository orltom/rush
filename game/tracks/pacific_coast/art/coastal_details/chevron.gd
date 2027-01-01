extends MeshInstance3D
## One right-pointing marker on the outside of the bend before the tunnel.


func _init() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(
		surface,
		Color("68717a"),
		-0.04,
		[Vector2(-0.055, -1), Vector2(-0.055, 2.7), Vector2(0.055, 2.7), Vector2(0.055, -1)]
	)
	var ink := Color("201e21")
	_quad(
		surface,
		ink,
		0.0,
		[Vector2(-0.51, 1.6), Vector2(-0.51, 2.86), Vector2(0.51, 2.86), Vector2(0.51, 1.6)]
	)
	_quad(
		surface,
		Color("efab33"),
		0.012,
		[Vector2(-0.47, 1.64), Vector2(-0.47, 2.82), Vector2(0.47, 2.82), Vector2(0.47, 1.64)]
	)
	for side in [-1, 1]:
		var y: float = 2.23 + 0.55 * side
		_quad(
			surface,
			ink,
			0.024,
			[Vector2(-0.38, y), Vector2(-0.04, y), Vector2(0.39, 2.23), Vector2(0.05, 2.23)]
		)
	mesh = surface.commit()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material_override = paint
	cast_shadow = SHADOW_CASTING_SETTING_OFF


func _quad(surface: SurfaceTool, tint: Color, depth: float, corners: Array[Vector2]) -> void:
	surface.set_color(tint)
	for i in [0, 1, 2, 0, 2, 3]:
		var point := corners[i]
		surface.add_vertex(Vector3(point.x, point.y, depth))
