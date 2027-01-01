extends MeshInstance3D

const LIFETIME := 0.38
const INTERVAL := 1.0 / 60.0
const CORNERS := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]

var clouds: Array[Vector4] = []
var density := PackedFloat32Array()
var haze := ImmediateMesh.new()


func _ready() -> void:
	mesh = haze
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://vehicles/effects/tyre_smoke.gdshader")
	material_override = surface
	extra_cull_margin = 1.5


func clear() -> void:
	clouds.clear()
	density.clear()
	haze.clear_surfaces()


func update_clouds(now: float, opacity: float, row: PackedVector3Array) -> void:
	while not clouds.is_empty() and now - clouds[0].w >= LIFETIME:
		clouds.pop_front()
		density.remove_at(0)
	if opacity > 0.0 and (clouds.is_empty() or now - clouds[-1].w >= INTERVAL - 0.00001):
		for track in [0, 2]:
			var center := row[track].lerp(row[track + 1], 0.5)
			clouds.append(Vector4(center.x, center.y, center.z, now))
			density.append(opacity)
	haze.clear_surfaces()
	if clouds.is_empty():
		return
	haze.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(clouds.size()):
		var puff := clouds[i]
		var age := (now - puff.w) / LIFETIME
		for uv in CORNERS:
			haze.surface_set_color(Color(age, 0, 0, density[i]))
			haze.surface_set_uv(uv)
			haze.surface_add_vertex(Vector3(puff.x, puff.y, puff.z))
	haze.surface_end()
