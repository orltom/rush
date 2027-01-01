class_name TownKit
extends Node3D
## Places the building models of tools/blender/scenery. Equal pieces in one cell of the road
## are drawn together, close ones in full and far ones in a plain shape.

const FOLDER := "res://tracks/scenery/town/"
const FULL_M := 135.0
const SIGHT_M := 1800.0
const SMALL_SIGHT_M := 260.0
# Layers of the texture sheets, as in tools/blender/scenery/solid.py, and their tile sizes.
const PLASTER := 0
const RUBBLE := 1
const ASHLAR := 2
const COBBLE := 7
const TILE_M := {PLASTER: 2.6, RUBBLE: 2.0, ASHLAR: 2.4, COBBLE: 2.4}
const WOODWORK: Array[Color] = [
	Color("3f7468"),
	Color("8a4638"),
	Color("54718c"),
	Color("c9bfa8"),
	Color("5e7d4c"),
	Color("7d5a3e"),
]

var material := ShaderMaterial.new()
## The models by name.
var meshes := {}
## What stands where: a list of transform and paint per cell and piece.
var places := {}
var _ground: SurfaceTool


func _init() -> void:
	material.shader = preload("res://tracks/scenery/town.gdshader")
	for sheet: Array in [["color", "diff"], ["normal", "normal"], ["arm", "arm"]]:
		material.set_shader_parameter("sheet_" + sheet[0], load(FOLDER + "town_%s.jpg" % sheet[1]))
	material.set_shader_parameter("posters", load("res://tracks/scenery/posters/posters.jpg"))
	var colors := PackedVector3Array()
	for color in WOODWORK:
		colors.append(Vector3(color.r, color.g, color.b))
	material.set_shader_parameter("woodwork", colors)


## Make the pieces of a file known and return the names of those without a far shape in them.
func open(file: String) -> Array[String]:
	var names: Array[String] = []
	var scene: Node = (load(FOLDER + file + ".glb") as PackedScene).instantiate()
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		meshes[String(part.name)] = part.mesh
		if not part.name.ends_with("_far"):
			names.append(String(part.name))
	scene.free()
	return names


func size_of(piece: String) -> Vector3:
	return (meshes[piece] as Mesh).get_aabb().size


## Put a piece into a cell. `paint` colours its walls, `seed_value` from 0 to 1 picks its
## woodwork and its lit windows.
func put(cell: int, piece: String, frame: Transform3D, paint: Color, seed_value: float) -> void:
	var key := "%d/%s" % [cell, piece]
	if not places.has(key):
		places[key] = []
	var tint := paint.srgb_to_linear()
	tint.a = clampf(seed_value, 0.0, 0.999)
	places[key].append([frame, tint])


## A flat piece of ground or wall with one of the sheets on it. Corners run around it.
func surface(corners: Array[Vector3], uvs: Array[Vector2], layer: int, shade := 1.0) -> void:
	if _ground == null:
		_ground = SurfaceTool.new()
		_ground.begin(Mesh.PRIMITIVE_TRIANGLES)
		_ground.set_smooth_group(-1)
	_ground.set_color(Color(shade, shade, shade, 0.0))
	_ground.set_uv2(Vector2(layer, 2.0))
	for index: int in [0, 1, 2, 0, 2, 3]:
		_ground.set_uv(uvs[index] / float(TILE_M[layer]))
		_ground.add_vertex(corners[index])


## Show the ground gathered since the last call.
func finish_ground(label: String) -> void:
	if _ground == null:
		return
	_ground.generate_normals()
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = _ground.commit()
	part.material_override = material
	part.visibility_range_end = SIGHT_M
	add_child(part)
	_ground = null


## Show everything that was put into the cells.
func finish() -> void:
	for key: String in places:
		var piece := key.get_slice("/", 1)
		var far := piece + "_far"
		if piece.ends_with("_far"):
			_show(key, piece, 0.0, SIGHT_M)
		elif meshes.has(far):
			_show(key, piece, 0.0, FULL_M)
			_show(key, far, FULL_M, SIGHT_M)
		else:
			var small := size_of(piece).length() < 6.0
			_show(key, piece, 0.0, SMALL_SIGHT_M if small else SIGHT_M)


func _show(key: String, piece: String, from_m: float, to_m: float) -> void:
	var spots: Array = places[key]
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	# Without colours of their own, Compatibility multiplies the baked shade by black.
	batch.use_colors = true
	batch.mesh = meshes[piece]
	batch.instance_count = spots.size()
	var middle := Vector3.ZERO
	for place: Array in spots:
		middle += (place[0] as Transform3D).origin / spots.size()
	for index in range(spots.size()):
		var frame: Transform3D = spots[index][0]
		frame.origin -= middle
		batch.set_instance_transform(index, frame)
		batch.set_instance_color(index, Color.WHITE)
		batch.set_instance_custom_data(index, spots[index][1])
	var part := MultiMeshInstance3D.new()
	part.name = (key.replace("/", "_") + ("_far" if from_m > 0.0 else "")).validate_node_name()
	part.multimesh = batch
	part.material_override = material
	part.position = middle
	part.visibility_range_begin = from_m
	part.visibility_range_end = to_m
	# The plain shapes only stand far away, where shadows no longer reach.
	if from_m > 0.0:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
