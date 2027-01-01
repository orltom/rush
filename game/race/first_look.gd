class_name FirstLook
extends CanvasLayer
## Draws every material of a race once before the start. The graphics driver translates a
## shader when it is first drawn, which takes many times longer than a frame. Without this
## the picture stops at the first nitro, the first crash or the first snow.

# A material needs another version of its shader for every kind of light that reaches it.
const LIGHTS: Array[Array] = [[], ["omni"], ["spot"], ["omni", "spot"]]
# High above the track, so nothing else is in the picture and no other light reaches it.
const ABOVE_M := 900.0
const GROUP_M := 8.0
const COLUMNS := 16
const FRAMES := 3
const COVER := Color("0a0c10")

var _stage := Node3D.new()


## Nobody sees anything in a headless run, so there is nothing to prepare.
static func is_useful() -> bool:
	return DisplayServer.get_name() != "headless"


func _init() -> void:
	layer = 100


func _exit_tree() -> void:
	if is_instance_valid(_stage) and not _stage.is_inside_tree():
		_stage.free()


## Cover the screen, draw everything of the scene in a far corner, and clean up.
func prepare(scene: Node3D) -> void:
	_cover()
	_stage.top_level = true
	_stage.position = Vector3.UP * ABOVE_M
	scene.add_child(_stage)
	var before := scene.get_viewport().get_camera_3d()
	_build_stage(looks_of(scene))
	_copy_flat_effects(scene)
	for frame in range(FRAMES):
		await get_tree().process_frame
	_stage.queue_free()
	if is_instance_valid(before):
		before.make_current()
	# The first view of the track is drawn under the cover as well.
	for frame in range(FRAMES):
		await get_tree().process_frame


## One of each material below the node, shown or not. Key: the material, value: whether it
## is drawn on single meshes (x) and on crowds of instances (y).
static func looks_of(scene: Node) -> Dictionary[Material, Vector2i]:
	var found: Dictionary[Material, Vector2i] = {}
	var seen := {}
	for node: GeometryInstance3D in scene.find_children("*", "GeometryInstance3D", true, false):
		var crowd := node as MultiMeshInstance3D
		var mesh: Mesh = null
		if crowd:
			mesh = crowd.multimesh.mesh if crowd.multimesh else null
		elif node is MeshInstance3D:
			mesh = (node as MeshInstance3D).mesh
		var looks: Array[Material] = [node.material_override, node.material_overlay]
		if mesh and node.material_override == null:
			for surface in range(mesh.get_surface_count()):
				looks.append(mesh.surface_get_material(surface))
				if node is MeshInstance3D:
					looks.append((node as MeshInstance3D).get_surface_override_material(surface))
		for look in looks:
			if look == null:
				continue
			# Materials with the same shader share its translation.
			var key: Variant = (look as ShaderMaterial).shader if look is ShaderMaterial else look
			if seen.has([key, crowd != null]):
				continue
			seen[[key, crowd != null]] = true
			var use: Vector2i = found.get(look, Vector2i.ZERO)
			found[look] = use + (Vector2i.DOWN if crowd else Vector2i.RIGHT)
	return found


func _cover() -> void:
	var sheet := ColorRect.new()
	sheet.color = COVER
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(sheet)


func _build_stage(looks: Dictionary[Material, Vector2i]) -> void:
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0, 20)
	camera.fov = 90.0
	_stage.add_child(camera)
	camera.make_current()
	for group in range(LIGHTS.size()):
		var middle := Vector3((group - 1.5) * GROUP_M, 0, 0)
		for kind: String in LIGHTS[group]:
			var light: Light3D = OmniLight3D.new() if kind == "omni" else SpotLight3D.new()
			light.position = middle + Vector3(0, 0, 1.5)
			light.set("omni_range", GROUP_M * 0.5)
			light.set("spot_range", GROUP_M * 0.5)
			light.set("spot_angle", 70.0)
			_stage.add_child(light)
		var index := 0
		for look in looks:
			for crowd: bool in [false, true]:
				if (looks[look].y if crowd else looks[look].x) == 0:
					continue
				var spot := Vector3(
					index % COLUMNS - COLUMNS * 0.5, floorf(index / COLUMNS) - 2.0, 0
				)
				_stage.add_child(_sample(look, crowd, middle + spot * 0.25))
				index += 1


func _sample(look: Material, crowd: bool, place: Vector3) -> GeometryInstance3D:
	var patch := QuadMesh.new()
	patch.size = Vector2.ONE * 0.2
	var part: GeometryInstance3D
	if crowd:
		var swarm := MultiMesh.new()
		swarm.transform_format = MultiMesh.TRANSFORM_3D
		swarm.use_colors = true
		swarm.use_custom_data = true
		swarm.mesh = patch
		swarm.instance_count = 1
		swarm.set_instance_transform(0, Transform3D.IDENTITY)
		part = MultiMeshInstance3D.new()
		(part as MultiMeshInstance3D).multimesh = swarm
	else:
		part = MeshInstance3D.new()
		(part as MeshInstance3D).mesh = patch
	part.material_override = look
	part.position = place
	# Some shaders move their points far away. They must not be left out for that.
	part.custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
	return part


## Effects over the whole picture, like the start wave, are hidden until they are needed.
func _copy_flat_effects(scene: Node) -> void:
	for part: ColorRect in scene.find_children("*", "ColorRect", true, false):
		if part.material == null:
			continue
		var copy := ColorRect.new()
		copy.material = part.material
		copy.size = Vector2.ONE * 4.0
		add_child(copy)
		move_child(copy, 0)
