extends Node3D
## A loose flock circles above the sea. Sample race time so pause and retry are exact.

const GULL := preload("res://tracks/pacific_coast/art/coastal_details/gull.glb")
const FORMATION := [Vector3.ZERO, Vector3(-5, 1.4, 5), Vector3(4, -1.4, 9)]


func _ready() -> void:
	# Backlit against the sunset. Avoid white specular flashes on subpixel feathers.
	var silhouette := StandardMaterial3D.new()
	silhouette.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	silhouette.albedo_color = Color("32293a")
	for index in range(FORMATION.size()):
		var bird := GULL.instantiate()
		add_child(bird)
		for mesh: MeshInstance3D in bird.get_children():
			mesh.material_override = silhouette
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fly(0.0)


func fly(seconds: float) -> void:
	for index in range(FORMATION.size()):
		var bird := get_child(index) as Node3D
		var phase := seconds * 0.58 - 3.45 + 0.08 * index
		var offset: Vector3 = FORMATION[index]
		bird.position = offset + Vector3(11 * cos(phase), 7 + sin(phase * 2), -16 * sin(phase))
		var forward := Vector3(-11 * sin(phase), 2 * cos(phase * 2), -16 * cos(phase))
		bird.basis = Basis.looking_at(forward).rotated(forward.normalized(), -0.33)
		# Two or three power strokes followed by a glide, staggered between birds.
		var effort := smoothstep(-0.15, 0.55, cos(seconds * 2.1 + index * 2.2))
		var lift := 0.08 + effort * 0.49 * sin(seconds * 18.0 + index * 1.7)
		bird.get_node("Left").rotation.z = -lift
		bird.get_node("Right").rotation.z = lift
