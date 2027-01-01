extends Node3D
## Places the Blender kit beside the road and enables the
## detailed road surface between two stations. Remove this node to revert.

const KIT := preload("res://tracks/pacific_coast/art/roadside_kit/coast_kit.glb")
const FOLIAGE := preload("res://tracks/pacific_coast/art/roadside_kit/foliage.gdshader")
const ASPHALT := preload("res://tracks/pacific_coast/art/coastal_details/asphalt_02_diff_1k.jpg")
const ROAD_DETAIL := preload("res://tracks/pacific_coast/art/roadside_kit/road_detail.png")
const STUDY_M := Vector2(180, 280)
const FADE_M := 9.0
# No part of the kit comes closer to the centre line. The rail stands at 10 m.
const CLEAR_M := 10.6
# The seaward shelf carries a low hedge. Plants root in it instead of below it.
const HEDGE_M := -0.3
const ROCKS := ["Boulder", "Crag", "Bluff"]
# Half the depth of a rock across the slope and how deep its base is buried, per unit
# of scale.
const FOOT_M := {"Crag": 2.0, "Bluff": 2.7}
const BURY_M := {"Crag": 0.7, "Bluff": 1.9}

# Rocks stand in groups that read as one outcrop. Station, lateral offset, scale and
# main part of each group. Companions, scree and plants gather around the main rock.
# Groups near the rail form buttresses, those on the seaward bank show only their
# crowns above the rail, and the far ones are sea stacks.
const OUTCROPS := [
	[188.0, 13.2, 1.45, "Bluff"],
	[213.0, 13.4, 1.65, "Crag"],
	[239.0, 13.2, 1.45, "Bluff"],
	[265.0, 13.6, 1.6, "Crag"],
	[201.0, 19.5, 1.25, "Crag"],
	[252.0, 19.5, 1.3, "Bluff"],
	[197.0, -15.0, 1.15, "Bluff"],
	[246.0, -15.0, 1.1, "Crag"],
	[214.0, -70.0, 1.3, "Crag"],
	[234.0, -46.0, 1.4, "Crag"],
	[258.0, -62.0, 1.5, "Crag"],
]
# The cliff of the headland is warmer and darker than the baked stone.
const CLIFF_TINT := Color(0.88, 0.85, 0.8)
# Station, lateral offset, scale and yaw of each cypress on the cliff.
const TREES := [
	[203.0, 15.5, 1.15, 20.0],
	[236.0, 15.0, 1.3, -25.0],
	[254.0, 15.8, 1.1, 40.0],
	[273.0, 15.2, 1.2, 0.0],
]

# Kit part name to its Array[Transform3D]. The headless renderer keeps no instance data.
var placed := {}
# Kit part name to the station of each placement, in the same order.
var stations := {}
var _rng := RandomNumberGenerator.new()
var _drift := FastNoiseLite.new()
var _pose: Callable
var _height: Callable
var _shapes := {}
var _reach := {}


func build(pose: Callable, height: Callable, paving: ShaderMaterial) -> void:
	_pose = pose
	_height = height
	# A separate stream leaves the seeded landscape untouched.
	_rng.seed = 123
	_drift.seed = 123
	_drift.frequency = 0.11
	paving.set_shader_parameter("study", STUDY_M)
	paving.set_shader_parameter("study_fade", FADE_M)
	paving.set_shader_parameter("road_detail", ROAD_DETAIL)
	paving.set_shader_parameter("asphalt_scan", ASPHALT)
	var kit := KIT.instantiate()
	for part in kit.get_children():
		var points := (part as MeshInstance3D).mesh.get_faces()
		var reach := 0.0
		for point in points:
			reach = maxf(reach, Vector2(point.x, point.z).length())
		placed[String(part.name)] = [] as Array[Transform3D]
		stations[String(part.name)] = PackedFloat32Array()
		_shapes[String(part.name)] = points
		_reach[String(part.name)] = reach
	_outcrops()
	_trees()
	_grass(460)
	_thickets(44)
	_rosettes(28)
	for part in kit.get_children():
		_add(part)
	kit.free()


func presence(station_m: float) -> float:
	return (
		smoothstep(STUDY_M.x - FADE_M, STUDY_M.x + FADE_M, station_m)
		* (1.0 - smoothstep(STUDY_M.y - FADE_M, STUDY_M.y + FADE_M, station_m))
	)


## Smallest distance from the centre line of any vertex that could reach the road.
func clearance(part: String, frame: Transform3D, station_m: float) -> float:
	var road: Transform3D = _pose.call(station_m, 0.0)
	var local := road.affine_inverse() * frame
	var nearest := INF
	for point: Vector3 in _shapes[part]:
		var offset := local * point
		if offset.y > -1.5:
			nearest = minf(nearest, absf(offset.x))
	return nearest


func _site(station_m: float, lateral_m: float, sink_m: float, floor_m := -INF) -> Vector3:
	var frame: Transform3D = _pose.call(station_m, lateral_m)
	var ground: float = maxf(_height.call(station_m, lateral_m), floor_m)
	return frame.origin + Vector3.UP * (ground - sink_m)


func _place(part: String, station_m: float, frame: Transform3D) -> void:
	placed[part].append(frame)
	stations[part].append(station_m)


## Moves a lateral offset outwards until a part of the given scale clears the rail.
func _clear(part: String, lateral_m: float, widest: float) -> float:
	return signf(lateral_m) * maxf(absf(lateral_m), CLEAR_M + _reach[part] * widest + 0.02)


func _rock(part: String, station: float, offset_m: float, size: float, yaw: float) -> void:
	var stretch := Vector3(_rng.randf_range(0.92, 1.1), _rng.randf_range(0.9, 1.1), 1.0) * size
	var lateral := offset_m
	var frame := Transform3D.IDENTITY
	# Rocks are large and irregular. Measure the real geometry and move out once.
	for attempt in range(2):
		var road: Transform3D = _pose.call(station, lateral)
		# The base stays buried at the lower of both feet while the slope swallows the back.
		var foot: float = FOOT_M[part] * size
		var low: float = minf(
			_height.call(station, lateral - foot), _height.call(station, lateral + foot)
		)
		var origin: Vector3 = road.origin + Vector3.UP * (low - BURY_M[part] * size)
		var basis := road.basis * Basis.from_euler(Vector3(0, yaw, 0))
		frame = Transform3D(basis.scaled_local(stretch), origin)
		var short := CLEAR_M + 0.02 - clearance(part, frame, station)
		if short <= 0.0:
			break
		lateral += signf(lateral) * short
	_place(part, station, frame)


func _outcrops() -> void:
	for site: Array in OUTCROPS:
		var station: float = site[0]
		var lateral: float = site[1]
		var size: float = site[2]
		var side := signf(lateral)
		var offshore := absf(lateral) > 30.0
		# Long rocks lie along the road, tall ones may turn freely.
		_rock(site[3], station, lateral, size, _turn(site[3]))
		# Smaller rocks overlap the main one on both sides and one step up the slope.
		var other: String = "Crag" if site[3] == "Bluff" else "Bluff"
		for step: Array in [[-1.0, 0.7, other], [1.0, 0.62, site[3]], [0.35, 0.55, other]]:
			var along: float = station + step[0] * _rng.randf_range(3.2, 4.6) * size
			var across := (
				lateral + side * _rng.randf_range(0.4, 2.6) * (1.0 if step[0] != 0.35 else 2.2)
			)
			_rock(
				step[2], along, across, size * step[1] * _rng.randf_range(0.9, 1.1), _turn(step[2])
			)
		if offshore:
			continue
		# Scree and plants gather at the foot and tie the group to the ground.
		for index in range(5):
			var along := station + _rng.randf_range(-8.0, 8.0) * size
			var across := lateral - side * _rng.randf_range(0.5, 2.6) * size
			var chip := _rng.randf_range(0.2, 0.5)
			var basis := Basis.from_euler(
				Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf_range(0, TAU), 0)
			)
			across = _clear("Boulder", across, chip)
			var origin := _site(along, across, 0.7 * chip, -INF if side > 0.0 else HEDGE_M)
			_place("Boulder", along, Transform3D(basis.scaled(Vector3.ONE * chip), origin))
		for index in range(12):
			var along := station + _rng.randf_range(-9.0, 9.0) * size
			var across := lateral - side * _rng.randf_range(0.2, 2.8) * size
			var tuft := _rng.randf_range(0.8, 1.3)
			_ground_cover("GrassPatch", along, across, _rng.randf_range(0, TAU), Vector3.ONE * tuft)


func _turn(part: String) -> float:
	if part == "Bluff":
		return (
			deg_to_rad(90.0 + _rng.randf_range(-22.0, 22.0)) + (PI if _rng.randf() < 0.5 else 0.0)
		)
	return _rng.randf_range(0, TAU)


func _trees() -> void:
	for site: Array in TREES:
		var lateral := _clear("Cypress", site[1], site[2])
		var road: Transform3D = _pose.call(site[0], lateral)
		var basis := road.basis * Basis.from_euler(Vector3(0, deg_to_rad(site[3]), 0))
		var origin := _site(site[0], lateral, 0.3)
		_place("Cypress", site[0], Transform3D(basis.scaled_local(Vector3.ONE * site[2]), origin))


func _grass(count: int) -> void:
	# Dry grass grows in drifts. Noise opens bare rock between them.
	for index in range(count):
		var station := _station(index, count)
		var inland := _rng.randf() < 0.68
		var reach := _rng.randf()
		var lateral := 10.9 + 6.0 * reach * reach if inland else -(10.9 + 2.6 * reach)
		var size := _rng.randf_range(0.9, 1.5)
		var yaw := _rng.randf_range(0, TAU)
		var chance := (
			presence(station) * smoothstep(-0.35, 0.1, _drift.get_noise_2d(station, lateral * 3.0))
		)
		if _rng.randf() > chance:
			continue
		_ground_cover(
			"GrassPatch",
			station,
			lateral,
			yaw,
			Vector3(size, size * _rng.randf_range(0.9, 1.35), size)
		)


func _thickets(count: int) -> void:
	# Scrub stands in groups of a large mound with smaller ones around it.
	for index in range(count):
		var station := _station(index, count)
		var inland := _rng.randf() < 0.62
		var lateral := _rng.randf_range(12.6, 18.5) if inland else -_rng.randf_range(12.6, 14.0)
		var members := _rng.randi_range(2, 4)
		var keep := _rng.randf() <= presence(station)
		for member in range(members):
			var size := _rng.randf_range(1.2, 1.9) if member == 0 else _rng.randf_range(0.6, 1.1)
			var along := station + (_rng.randf_range(-1.8, 1.8) if member > 0 else 0.0)
			var across := lateral + (_rng.randf_range(-1.2, 1.2) if member > 0 else 0.0)
			var yaw := _rng.randf_range(0, TAU)
			var tall := _rng.randf_range(0.85, 1.2)
			if keep:
				_ground_cover("Scrub", along, across, yaw, Vector3(size, size * tall, size))


func _rosettes(count: int) -> void:
	for index in range(count):
		var station := _station(index, count)
		var lateral := _rng.randf_range(11.6, 14.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
		var size := _rng.randf_range(0.8, 1.5)
		var yaw := _rng.randf_range(0, TAU)
		if _rng.randf() <= presence(station):
			_ground_cover("Rosette", station, lateral, yaw, Vector3.ONE * size)


func _station(index: int, count: int) -> float:
	# Stratified stations avoid both gaps and obvious rows.
	var span := STUDY_M.y - STUDY_M.x + 2.0 * FADE_M
	return STUDY_M.x - FADE_M + span * (index + _rng.randf()) / count


func _ground_cover(
	part: String, station_m: float, offset_m: float, yaw: float, size: Vector3
) -> void:
	var lateral_m := _clear(part, offset_m, maxf(size.x, size.z))
	var side := signf(lateral_m)
	var floor_m := -INF if side > 0.0 else HEDGE_M
	var road: Transform3D = _pose.call(station_m, lateral_m)
	# Lean halfway into the bank so plants neither float nor lie flat on it.
	var rise: float = (
		_height.call(station_m, lateral_m + 0.5) - _height.call(station_m, lateral_m - 0.5)
	)
	var lean := 0.0 if side < 0.0 else -0.5 * atan(rise)
	var basis := (
		road.basis * Basis.from_euler(Vector3(0, 0, lean)) * Basis.from_euler(Vector3(0, yaw, 0))
	)
	var origin := _site(station_m, lateral_m, 0.08 * size.y, floor_m)
	_place(part, station_m, Transform3D(basis.scaled_local(size), origin))


func _add(source: MeshInstance3D) -> void:
	var part := String(source.name)
	var frames: Array[Transform3D] = placed[part]
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = source.mesh
	batch.instance_count = frames.size()
	for index in range(frames.size()):
		batch.set_instance_transform(index, frames[index])
		if part in ROCKS:
			# Each rock leans a little warmer or cooler, like weathered faces of one cliff.
			var warm := _rng.randf_range(-0.11, 0.09)
			var value := _rng.randf_range(0.79, 1.03)
			batch.set_instance_color(index, Color(value + warm, value, value - warm))
		else:
			# Dry and green plants of one species alternate along the verge.
			var dry := _rng.randf()
			batch.set_instance_color(
				index, Color(0.8 + 0.35 * dry, 0.82 + 0.22 * dry, 0.85 - 0.1 * dry)
			)
	var instances := MultiMeshInstance3D.new()
	instances.name = part
	instances.multimesh = batch
	if part in ROCKS:
		# Vertex colours carry soil at the base and lichen on top of each rock.
		var stone: BaseMaterial3D = source.mesh.surface_get_material(0).duplicate()
		stone.vertex_color_use_as_albedo = true
		stone.albedo_color = CLIFF_TINT
		# Dark basalt at the foot, warmer bleached caps on the taller outcrops.
		if part == "Boulder":
			stone.albedo_color *= Color(0.67, 0.73, 0.82)
		elif part == "Crag":
			stone.albedo_color *= Color(1.0, 0.86, 0.74)
		stone.normal_scale = 1.3
		instances.material_override = stone
	else:
		var leaves := ShaderMaterial.new()
		leaves.shader = FOLIAGE
		instances.material_override = leaves
	if part not in ROCKS and part != "Cypress":
		instances.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instances)
