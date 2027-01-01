extends MeshInstance3D
## A single vertex-coloured Blender mesh, lit by the coastal environment.

const SLOOP := preload("res://tracks/pacific_coast/art/coastal_details/sloop.glb")

var paint := StandardMaterial3D.new()


func _init() -> void:
	var model := SLOOP.instantiate()
	var hull := model.get_node("Sloop") as MeshInstance3D
	mesh = hull.mesh
	model.free()
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = 0.82
	material_override = paint
	cast_shadow = SHADOW_CASTING_SETTING_OFF


func set_dusk(dusk: float) -> void:
	paint.albedo_color = Color.WHITE.lerp(Color("877f99"), smoothstep(0.5, 1.0, dusk))
