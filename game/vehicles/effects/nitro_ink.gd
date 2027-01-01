extends MultiMeshInstance3D
## Hand-drawn ink strokes that flash up around the player's car under nitro. The nitro
## flames set the rhythm: many strokes at the ignition, a few while it burns.

const FLANK := 16
const OUTLINE := 6
const STEPS := 14


func _ready() -> void:
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://vehicles/effects/nitro_ink.gdshader")
	ink.set_shader_parameter("flank_strokes", FLANK)
	material_override = ink
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-4, -1, -3), Vector3(8, 4, 10))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _ribbon()
	multimesh.instance_count = FLANK + OUTLINE
	for index in range(multimesh.instance_count):
		multimesh.set_instance_transform(index, Transform3D.IDENTITY)
	visible = false


## Fit the outline to the shape of a car.
func fit(body: StringName) -> void:
	var shape: Dictionary = CarBodies.SHAPES[body]
	var top: Vector3 = shape.roof.back()
	material_override.set_shader_parameter("roof", top.x)
	material_override.set_shader_parameter("cabin", shape.cabin_z)


func draw_ink(power: float, flare: float, seconds: float) -> void:
	visible = power > 0.0
	if not visible:
		return
	material_override.set_shader_parameter("power", power)
	material_override.set_shader_parameter("flare", flare)
	material_override.set_shader_parameter("clock", seconds)


func _ribbon() -> ArrayMesh:
	var ribbon := SurfaceTool.new()
	ribbon.begin(Mesh.PRIMITIVE_TRIANGLES)
	for step in range(STEPS):
		for corner: Vector2i in [
			Vector2i(0, 0),
			Vector2i(1, 0),
			Vector2i(1, 1),
			Vector2i(0, 0),
			Vector2i(1, 1),
			Vector2i(0, 1)
		]:
			ribbon.set_uv(Vector2(corner.x, float(step + corner.y) / STEPS))
			ribbon.add_vertex(Vector3(corner.x - 0.5, 0, float(step + corner.y) / STEPS))
	return ribbon.commit()
