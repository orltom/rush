extends MeshInstance3D

# Roadside reflections stretch with speed. Keep the lane centre clear.
const SPACING_M := 12.0
const COUNT := 7

var strips := ImmediateMesh.new()


func _ready() -> void:
	mesh = strips
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface := StandardMaterial3D.new()
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.vertex_color_use_as_albedo = true
	surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	surface.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = surface


func draw_marks(pose: Callable, car: VehicleController, boosting: bool) -> void:
	var strength := (
		smoothstep(8, 38, car.speed_mps) if boosting else smoothstep(24, 58, car.speed_mps)
	)
	visible = strength > 0
	if not visible:
		return
	var length := strength * (6.0 if boosting else 3.8)
	var tint := Color("78e5ff") if boosting else Color("ffb75b")
	strips.clear_surfaces()
	strips.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var start := floori(car.distance_m / SPACING_M) - 2
	for i in range(start, start + COUNT):
		var station := i * SPACING_M
		tint.a = (
			(0.19 if boosting else 0.10)
			* strength
			* (1 - smoothstep(20, 44, station - car.distance_m))
		)
		var a: Transform3D = pose.call(station, 0)
		var b: Transform3D = pose.call(station + length, 0)
		for side in [-1.0, 1.0]:
			var height := 2.96 if i % 4 == 0 else 1.56
			_ribbon(a, b, Vector2(side * 10.3, height), tint, 0.05)
			if boosting:
				_ribbon(a, b, Vector2(side * 9.72, 0.62), tint, 0.032)
	strips.surface_end()


func _ribbon(
	a: Transform3D, b: Transform3D, position_m: Vector2, tint: Color, width: float
) -> void:
	for index in [0, 1, 2, 0, 2, 3]:
		var end: bool = index >= 2
		var height := position_m.y + (width if index in [1, 2] else -width)
		strips.surface_set_color(Color(tint, 0.0) if end else tint)
		strips.surface_add_vertex((b if end else a) * Vector3(position_m.x, height, 0))
