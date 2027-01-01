class_name RoadsidePlanting
extends Node3D
## Trees, scrub, grass and rocks along a road of any length. Each kind is one batch per
## piece of road, and small things are only drawn close to the camera.

const KIT := preload("res://tracks/pacific_coast/art/roadside_kit/coast_kit.glb")
const FOLIAGE := preload("res://tracks/pacific_coast/art/roadside_kit/foliage.gdshader")
const CARD := preload("res://tracks/scenery/plant_card.gdshader")
const PLANTS := "res://tracks/scenery/plants/"
const STONES := "res://tracks/scenery/rocks/%s.glb"
const PIECE_M := 200
const DEEP_SNOW_M := 60.0
const BOULDERS := 4
const CRAGS := 2
# Kinds shown on a card that turns to the camera.
const CARDS: Array[String] = ["Tree", "Bush"]
# The steepest slope each kind grows on, as height per length.
const STEEPEST := {"GrassPatch": 0.9, "Bush": 1.5, "Tree": 1.5}
# How far away each kind is still drawn.
const SIGHT_M := {
	"GrassPatch": 110.0,
	"Bush": 420.0,
	"Boulder": 300.0,
	"Crag": 900.0,
	"Tree": 1500.0,
}

var _terrain: RoadsideTerrain
var _road: TrackQuery
var _style: SceneryStyle
var _meshes := {}
var _materials := {}
var _places := {}
# Card size and height of every plant in metres, per sheet and row.
var _sizes := {}
var _rng := RandomNumberGenerator.new()
var _drift := FastNoiseLite.new()


func build(road: TrackQuery, terrain: RoadsideTerrain) -> void:
	_road = road
	_terrain = terrain
	_style = terrain.style
	_rng.seed = 123
	_drift.seed = 321
	_drift.frequency = 0.02
	_load_kinds()
	for gap in road.gaps:
		_litter(gap)
	for from in range(0, int(road.length_m) + RoadsideTerrain.RUNOFF_M, PIECE_M):
		_places.clear()
		_plant(from)
		for kind: String in _places:
			_batch(kind, from)


## Rocks along both edges of a gorge, and in the river below.
func _litter(gap: Vector2i) -> void:
	_places.clear()
	for index in range(44):
		var kind := "Boulder%d" % (_rng.randi() % BOULDERS)
		if index % 7 == 0:
			kind = "Crag%d" % (_rng.randi() % CRAGS)
		var before := index % 2 == 0
		var station := (
			gap.x - _rng.randf_range(4, 16) if before else gap.y + _rng.randf_range(4, 16)
		)
		var side := 1 if _rng.randf() < 0.5 else -1
		var size := _rng.randf_range(0.5, 1.6) * (0.55 if kind.begins_with("Crag") else 1.0)
		_put(kind, station, _rng.randf_range(0.03, 0.5), side, size)
	for kind: String in _places:
		_batch(kind, gap.x + 1)


func _load_kinds() -> void:
	var leaves := ShaderMaterial.new()
	leaves.shader = FOLIAGE
	var kit := KIT.instantiate()
	for kind: String in ["GrassPatch"]:
		_meshes[kind] = (kit.get_node(kind) as MeshInstance3D).mesh
		_materials[kind] = leaves
	kit.free()
	var rocks: Node = (load(STONES % _style.rocks) as PackedScene).instantiate()
	for part: MeshInstance3D in rocks.find_children("*", "MeshInstance3D", true, false):
		var kind := String(part.name)
		_meshes[kind] = part.mesh
		var stone: BaseMaterial3D = part.mesh.surface_get_material(0).duplicate()
		stone.vertex_color_use_as_albedo = true
		stone.albedo_color = _style.rock_paint
		_materials[kind] = stone
	rocks.free()
	_sizes = JSON.parse_string(FileAccess.get_file_as_string(PLANTS + "plants.json"))
	var card := QuadMesh.new()
	card.center_offset = Vector3(0, 0.5, 0)
	for kind: String in CARDS:
		var is_tree := kind == "Tree"
		var sheet := _style.tree_sheet if is_tree else _style.bush_sheet
		var look := ShaderMaterial.new()
		look.shader = CARD
		look.set_shader_parameter("sheet_color", load(PLANTS + sheet + "_color.webp"))
		look.set_shader_parameter("sheet_normal", load(PLANTS + sheet + "_normal.webp"))
		look.set_shader_parameter("rows", float(_sizes[sheet].size()))
		look.set_shader_parameter("snow_line", _style.snow_line_m)
		var tint := _style.tree_tint if is_tree else _style.bush_tint
		look.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
		look.set_shader_parameter("haze_tint", Vector3(_style.haze.r, _style.haze.g, _style.haze.b))
		_meshes[kind] = card
		_materials[kind] = look


func set_dusk(dusk: float) -> void:
	for kind: String in CARDS:
		_materials[kind].set_shader_parameter("dusk", dusk)


func _plant(from: int) -> void:
	for index in range(_style.grass):
		var station := from + _rng.randf() * PIECE_M
		var side := 1 if _rng.randf() < 0.55 else -1
		# Grass grows in drifts close to the rail.
		if _drift.get_noise_2d(station * 1.7, 9.0 * side) > -0.25:
			_put("GrassPatch", station, _rng.randf() * 0.12, side, _rng.randf_range(0.9, 1.6))
	for index in range(_style.bushes):
		var side := 1 if _rng.randf() < 0.65 else -1
		var height := pow(_rng.randf(), 1.6) * (0.75 if side > 0 else 0.4) + 0.03
		_grow("Bush", from + _rng.randf() * PIECE_M, height, side)
	for index in range(_style.stones):
		var side := 1 if _rng.randf() < 0.7 else -1
		var station := from + _rng.randf() * PIECE_M
		# Stones lie in clusters: a large one and what broke off it.
		var height := _rng.randf_range(0.05, 0.5)
		for member in range(_rng.randi_range(1, 4)):
			var kind := "Boulder%d" % (_rng.randi() % BOULDERS)
			var size := _rng.randf_range(0.7, 1.5) / (1.0 + member)
			_put(kind, station + member * _rng.randf_range(-1.6, 1.6), height, side, size)
	for index in range(_style.outcrops):
		var kind := "Crag%d" % (_rng.randi() % CRAGS)
		var side := 1 if _rng.randf() < 0.7 else -1
		var height := _rng.randf_range(0.12, 0.6)
		_put(kind, from + _rng.randf() * PIECE_M, height, side, _rng.randf_range(0.7, 1.5))
	# Trees stand in groups on the slope and along the crest.
	for group in range(_style.tree_groups):
		var station := from + _rng.randf() * PIECE_M
		if _drift.get_noise_2d(station, 77.0) < -0.12:
			continue
		var height := _rng.randf_range(_style.tree_belt.x, _style.tree_belt.y)
		var side := -1 if _terrain.inland_share(station) >= 1.0 and _rng.randf() < 0.5 else 1
		for member in range(_rng.randi_range(2, 5)):
			var spot := clampf(height + _rng.randf_range(-0.08, 0.08), 0.2, 0.92)
			_grow("Tree", station + _rng.randf_range(-14, 14), spot, side)


## Put a scanned plant on the slope. Its card is as large as the picture of it.
func _grow(kind: String, station_m: float, height: float, side: int) -> void:
	var is_tree := kind == "Tree"
	var options := _style.tree_rows if is_tree else _style.bush_rows
	var sheet := _style.tree_sheet if is_tree else _style.bush_sheet
	var row := options[_rng.randi() % options.size()]
	var reach := _style.tree_scale if is_tree else _style.bush_scale
	var size: Array = _sizes[sheet][row]
	var tall: float = size[1] * _rng.randf_range(reach.x, reach.y)
	var wide: float = size[0] / size[1]
	_put(kind, station_m, height, side, tall, Color(row, _rng.randf(), _rng.randf(), wide))


func _put(
	kind: String, station_m: float, height: float, side: int, size: float, card := Color.WHITE
) -> void:
	if station_m > _road.length_m + RoadsideTerrain.RUNOFF_M - 4.0:
		return
	for tunnel in _road.tunnels:
		if station_m > tunnel.x - 14 and station_m < tunnel.y + 14:
			return
	# Nothing grows on a bridge or on paved ground.
	if _terrain.bridge_share(station_m) > 0.02 or height < _terrain.shelf_share(station_m) + 0.02:
		return
	var place := _terrain.point(station_m, height, side)
	# Under deep snow neither stones nor grass show.
	if place.y > _style.snow_line_m + DEEP_SNOW_M and kind not in CARDS:
		return
	# Bare walls stay bare. Trees hold on to steeper ground than grass does.
	var above := _terrain.point(station_m, minf(height + 0.03, 1.0), side) - place
	var steep := absf(above.y) / maxf(Vector2(above.x, above.z).length(), 0.01)
	if steep > float(STEEPEST.get(kind, 100.0)):
		return
	# Nothing may lean over the rail.
	var is_card := kind in CARDS
	var spread: float = _meshes[kind].get_aabb().size.x * 0.5 * size
	if is_card:
		spread *= card.a
	var gap := absf(_terrain.ground(station_m, height, side).x) - _terrain.edge_at(station_m, side)
	if gap < spread * 0.8:
		if kind != "GrassPatch":
			return
		var frame := _road.pose(station_m, 0.0)
		place += frame.basis.x * side * (spread * 0.8 - gap)
	# Rocks grow out of the slope. Only the crown of a tall one shows.
	var sink := 0.02 * size
	if kind.begins_with("Crag"):
		sink = 0.35 * size * _meshes[kind].get_aabb().size.y
	elif kind.begins_with("Boulder"):
		sink = 0.3 * size
	var turn := Basis(Vector3.UP, 0.0 if is_card else _rng.randf() * TAU)
	var where := Transform3D(turn.scaled(Vector3.ONE * size), place - Vector3.UP * sink)
	if not _places.has(kind):
		_places[kind] = []
	_places[kind].append([where, card])


func _batch(kind: String, from: int) -> void:
	var places: Array = _places[kind]
	var is_card := kind in CARDS
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = is_card
	batch.mesh = _meshes[kind]
	batch.instance_count = places.size()
	var top := 1.0
	for index in range(places.size()):
		var where: Transform3D = places[index][0]
		batch.set_instance_transform(index, where)
		top = maxf(top, where.basis.get_scale().y)
		var dry := _rng.randf()
		var tone := Color(0.8 + 0.35 * dry, 0.82 + 0.22 * dry, 0.85 - 0.1 * dry)
		var is_rock := kind.begins_with("Boulder") or kind.begins_with("Crag")
		batch.set_instance_color(
			index,
			(
				Color(tone * (0.92 if is_rock else 1.0), 1.0)
				* (Color.WHITE if is_rock else _style.foliage)
			)
		)
		if is_card:
			batch.set_instance_custom_data(index, places[index][1])
	var part := MultiMeshInstance3D.new()
	part.name = "%s%d" % [kind, from]
	part.multimesh = batch
	part.material_override = _materials[kind]
	# Cards turn in the shader, so they reach further than their flat shape.
	part.extra_cull_margin = top if is_card else 0.0
	var sight: float = SIGHT_M[kind.rstrip("0123456789")]
	part.visibility_range_end = sight + PIECE_M * 0.5
	if sight < 290.0:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
