class_name RoadsideTerrain
extends Node3D
## The land along a road of any length, derived from the track itself. The landward side
## rises to `bank_m` of each section, the seaward side falls to the water, and every
## tunnel gets a hill. It is built in pieces, so the camera only pays for what it sees.

const STEP_M := 4
const PIECE_M := 400
const RUNOFF_M := 72
const GORGE_ROWS := 40
const GORGE_M := 46.0
const COLUMNS := 28
const HILL_COLUMNS := 28
const SHEETS := "res://tracks/scenery/land/land_%s.jpg"
# How far ledges and gullies stand out of the slope.
const CRAGS_M := 2.6
# A sheer wall stands this far from the rail, leans back by this much and bulges by this much.
const WALL_FOOT_M := 2.2
const WALL_LEAN_M := 13.0
const WALL_BULGE_M := 3.4
# The ground never reaches further than this, and less where the road bends back.
const REACH_M := 240.0
const SKIRT_M := 90.0
const BLEND_M := 60.0
const ROOM_STEP_M := 16
const HAIRPIN_REACH := 56
# Material kinds of mineral.gdshader.
const STONE := Vector2(0, 0)
const CLIFF := Vector2(4, 0)
const FOAM := 2.0

var style := SceneryStyle.new()
## Surf, and the ridges on the horizon.
var material := ShaderMaterial.new()
## Rock, ground and snow in photographs.
var land := ShaderMaterial.new()
var sea_level := -8.0
## The ground starts here, just outside the rail.
var edge_m := 10.15
var _road: TrackQuery
var _noise := FastNoiseLite.new()
var _crags := FastNoiseLite.new()
var _surface := SurfaceTool.new()
var _foam := SurfaceTool.new()
# Free ground beside the road, per side, one value every ROOM_STEP_M.
var _room := {}
# Height halfway to another part of the road on that side, as between two hairpins, or INF.
var _shared := {}
# The last road frame asked for. A row of ground needs the same one many times.
var _frame := Transform3D.IDENTITY
var _frame_m := INF
# The heights of the land at that place.
var _bank := 0.0
var _far := 0.0
var _gorge := 0.0
var _shelf := 0.0
var _wall := 0.0
var _bridge := 0.0
# 0 where the left is open sea, 1 where there is land.
var _inland := 0.0


func build(road: TrackQuery) -> void:
	_road = road
	edge_m = road.half_width_m + 0.15
	_noise.seed = 123
	_noise.frequency = 0.08
	_noise.fractal_octaves = 4
	_crags.seed = 77
	_crags.frequency = 0.045
	_crags.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_crags.fractal_octaves = 3
	material.shader = preload("res://tracks/pacific_coast/materials/mineral.gdshader")
	for part: Array in [
		["scrub_tint", style.scrub],
		["haze_tint", style.haze],
		["ridge_haze", style.ridge_haze],
	]:
		var tint: Color = part[1]
		material.set_shader_parameter(part[0], Vector3(tint.r, tint.g, tint.b))
	material.set_shader_parameter("snow_line", style.snow_line_m)
	material.set_shader_parameter("bands", style.bands)
	material.set_shader_parameter("scrub_cover", style.scrub_cover)
	_dress_land()
	_measure_room()
	var from := -RUNOFF_M
	while from < road.length_m + RUNOFF_M:
		var to := mini(from + PIECE_M, int(road.length_m) + RUNOFF_M)
		_piece(from, to)
		from = to
	for tunnel in road.tunnels:
		_hill(tunnel)
	for gap in road.gaps:
		_gorge_across(gap)


func _dress_land() -> void:
	land.shader = preload("res://tracks/scenery/land.gdshader")
	land.set_shader_parameter("sheet_color", load(SHEETS % "diff"))
	land.set_shader_parameter("sheet_normal", load(SHEETS % "normal"))
	land.set_shader_parameter("rock_layer", float(style.rock_layer))
	land.set_shader_parameter("rock_tile", style.rock_tile_m)
	land.set_shader_parameter("ground_layer", float(style.ground_layer))
	land.set_shader_parameter("scree_layer", float(style.scree_layer))
	land.set_shader_parameter("near_layer", float(style.near_layer))
	land.set_shader_parameter("cover", style.cover)
	land.set_shader_parameter("snow_line", style.snow_line_m)
	for part: Array in [
		["rock_tint", style.rock_tint],
		["ground_tint", style.ground_tint],
		["haze_tint", style.haze],
	]:
		var tint: Color = part[1]
		land.set_shader_parameter(part[0], Vector3(tint.r, tint.g, tint.b))


## A height of the sections, blended across their ends.
func _blend(distance_m: float, value: Callable, outside: float) -> float:
	var sum := 0.0
	for offset: float in [-BLEND_M, -BLEND_M * 0.5, 0.0, BLEND_M * 0.5, BLEND_M]:
		var index := _road.section_at(clampf(distance_m + offset, 0.0, _road.length_m - 1.0))
		sum += float(value.call(_road.definition.sections[index])) if index >= 0 else outside
	return sum / 5.0


## How far the ground may reach on a side before it would come close to another part of
## the road.
func room(distance_m: float, side: int) -> float:
	var values: PackedFloat32Array = _room[side]
	var at := clampf((distance_m + RUNOFF_M) / ROOM_STEP_M, 0.0, values.size() - 1.001)
	var index := int(at)
	return minf(values[index], values[index + 1])


func _measure_room() -> void:
	var centres := PackedVector3Array()
	var rights := PackedVector3Array()
	var heights := PackedFloat32Array()
	for station in range(-RUNOFF_M, int(_road.length_m) + RUNOFF_M + ROOM_STEP_M, ROOM_STEP_M):
		var frame := _road.pose(station, 0.0)
		centres.append(Vector3(frame.origin.x, 0, frame.origin.z))
		heights.append(frame.origin.y)
		rights.append(Vector3(frame.basis.x.x, 0, frame.basis.x.z).normalized())
	for side: int in [-1, 1]:
		var free := PackedFloat32Array()
		var shared := PackedFloat32Array()
		for index in range(centres.size()):
			var limit := _free(centres, index, rights[index] * side)
			free.append(limit.x)
			shared.append((heights[index] + heights[int(limit.y)]) * 0.5 if limit.y >= 0.0 else INF)
		_room[side] = free
		_shared[side] = shared


## How far the ground may go, and which other place of the road stops it, or -1.
func _free(centres: PackedVector3Array, index: int, outward: Vector3) -> Vector2:
	var reach := 16.0
	while reach < REACH_M:
		var next := minf(REACH_M, reach * 1.25)
		var point := centres[index] + outward * next
		# Hairpins bring a road back from far along it.
		var span := maxi(HAIRPIN_REACH, ceili(2.0 * next / ROOM_STEP_M))
		for other in range(maxi(0, index - span), mini(centres.size(), index + span + 1), 2):
			if point.distance_squared_to(centres[other]) < pow(next * 0.9, 2):
				var is_far := absi(other - index) * ROOM_STEP_M > 2.0 * next
				return Vector2(reach, other if is_far else -1)
		reach = next
	return Vector2(reach, -1)


## Where the ground starts on a side, just outside the rail there.
func edge_at(distance_m: float, side: int) -> float:
	return edge_m + (_road.widening(distance_m) if side > 0 else 0.0)


## Lateral offset and height of the ground above or below the road, from the rail at t = 0
## outwards to t = 1.
func ground(distance_m: float, t: float, side: int) -> Vector2:
	_frame_at(distance_m)
	var flat := shelf_share(distance_m)
	if t < flat:
		return Vector2(
			minf(edge_at(distance_m, side) + _shelf * t / flat, room(distance_m, side)), -0.2
		)
	var place := _open_ground(distance_m, (t - flat) / (1.0 - flat), side)
	return Vector2(minf(place.x + _shelf, room(distance_m, side)), place.y)


## The part of a row that lies on level ground.
func shelf_share(distance_m: float) -> float:
	_frame_at(distance_m)
	return 0.3 * minf(_shelf / 10.0, 1.0)


## 0 where the left side is open sea, 1 where there is land.
func inland_share(distance_m: float) -> float:
	_frame_at(distance_m)
	return _inland


## How much of a bridge there is at a place, from 0 to 1.
func bridge_share(distance_m: float) -> float:
	_frame_at(distance_m)
	return _bridge


func _open_ground(distance_m: float, t: float, side: int) -> Vector2:
	var broad := _noise.get_noise_2d(distance_m * 0.13, 12.0 * side)
	var detail := _noise.get_noise_2d(distance_m * 0.8 + t * 9.0, t * 42.0 + 60.0 * side)
	if side < 0:
		if _inland >= 1.0:
			return _valley(distance_m, t, broad, detail)
		var sea := _sea(distance_m, t, broad, detail)
		return sea if _inland <= 0.0 else sea.lerp(_valley(distance_m, t, broad, detail), _inland)
	if t > 0.8:
		# Behind the crest the land runs on, so a low bank does not end in the air.
		var away := (t - 0.8) / 0.2
		var crest := _open_ground(distance_m, 0.8, 1)
		var x := minf(lerpf(crest.x, REACH_M, away * away), room(distance_m, 1))
		return Vector2(maxf(crest.x, x), crest.y + 14.0 * away * (1.0 + 2.0 * broad))
	var climb := pow(t / 0.8, 1.25)
	var rise := _step(_bank * (1.0 + 0.45 * broad) * climb)
	if _bridge > 0.0:
		rise = lerpf(rise, -_depth() * pow(t / 0.8, 0.22), _bridge)
	var seam := _noise.get_noise_2d(distance_m - t * 15.0, t * 14.0)
	var edge := edge_at(distance_m, 1)
	var x := edge + 9.0 * t + 52.0 * pow(t, 3) + (5.0 * seam + detail) * smoothstep(0.0, 0.3, t)
	var slope := Vector2(x, -0.5 + rise + 3.0 * detail * minf(t * 5.0, 1.0))
	slope = slope.lerp(_sheer(edge, t / 0.8, _bank * (1.0 + 0.3 * broad)), _wall)
	return Vector2(clampf(slope.x, edge, room(distance_m, 1)), slope.y)


## From the road down to a little below the water.
func _depth() -> float:
	return _frame.origin.y - sea_level + 6.0


func _sea(distance_m: float, t: float, broad: float, detail: float) -> Vector2:
	var drop := _frame.origin.y - sea_level + 3.0
	var width := 9.0 + 5.0 * broad + minf(80.0, drop * 0.8)
	var fall := pow(t, lerpf(1.5, 0.16, _bridge))
	return Vector2(
		minf(edge_m + width * t, room(distance_m, -1)), -0.35 - drop * fall + 2.0 * detail * t
	)


## Down into a valley and up the far side.
func _valley(distance_m: float, t: float, broad: float, detail: float) -> Vector2:
	var down := smoothstep(0.0, 0.32, t) * (1.0 - smoothstep(0.36, 0.72, t))
	var up := smoothstep(lerpf(0.18, 0.42, smoothstep(2.0, 8.0, _gorge)), 0.95, t)
	var x := edge_m + 14.0 * t + 150.0 * pow(t, 2.4) + 4.0 * detail * t
	var y := -0.4 - _gorge * down + _step(_far * (1.0 + 0.5 * broad) * up)
	var slope := Vector2(x, y + 3.0 * detail * minf(t * 4.0, 1.0))
	var sheer := _sheer(edge_m, minf(t / 0.75, 1.0), _far * (1.0 + 0.3 * broad))
	# Behind its crest the land runs on.
	sheer.x += 90.0 * pow(maxf(t - 0.75, 0.0) * 4.0, 2.0)
	slope = slope.lerp(sheer, _wall)
	return Vector2(clampf(slope.x, edge_m, room(distance_m, -1)), slope.y)


## A wall that stands close to the road and rises `high_m` almost straight up.
func _sheer(edge: float, share: float, high_m: float) -> Vector2:
	var foot := WALL_FOOT_M * smoothstep(0.0, 0.12, share)
	var rise := high_m * smoothstep(0.0, 1.0, pow(share, 0.75))
	return Vector2(edge + foot + WALL_LEAN_M * share * share, -0.4 + rise)


## Turn a smooth rise into ledges with steep faces between them.
func _step(rise: float) -> float:
	const LEDGE_M := 11.0
	var level := floorf(rise / LEDGE_M)
	var climb := smoothstep(0.45, 0.9, rise / LEDGE_M - level)
	return lerpf(rise, (level + climb) * LEDGE_M, style.terraces)


func point(distance_m: float, t: float, side: int) -> Vector3:
	var frame := _frame_at(distance_m)
	var place := ground(distance_m, t, side)
	var right := Vector3(frame.basis.x.x, 0, frame.basis.x.z).normalized()
	var spot := frame.origin + right * (place.x * side) + Vector3.UP * place.y
	# Away from the road the slope breaks into ledges and gullies.
	var wild := smoothstep(0.08, 0.35, t - shelf_share(distance_m)) * (1.0 - _bridge)
	if _wall > 0.0:
		# The water has carved hollows and buttresses into it. They only lead away from the road.
		var carved := _crags.get_noise_3dv(spot * Vector3(0.8, 0.45, 0.8)) + 1.0
		spot += right * side * carved * WALL_BULGE_M * _wall * smoothstep(0.03, 0.22, t)
	if wild > 0.0:
		spot.y += CRAGS_M * wild * _crags.get_noise_3dv(spot * Vector3(1.0, 1.6, 1.0))
	# Between two parts of the road the ground is one slope from one to the other.
	var meet := shared_height(distance_m, side)
	if meet < INF:
		var flat := frame.origin.y + 0.35 * place.y
		var slope := lerpf(minf(flat, frame.origin.y + 2.0), meet, smoothstep(0.05, 1.0, t))
		spot.y = minf(spot.y, slope) if meet > frame.origin.y else slope
	return spot


## Height at which the ground meets the slope of a neighbouring part of the road, or INF.
func shared_height(distance_m: float, side: int) -> float:
	var values: PackedFloat32Array = _shared[side]
	var at := clampi(roundi((distance_m + RUNOFF_M) / ROOM_STEP_M), 0, values.size() - 1)
	return values[at]


func _frame_at(distance_m: float) -> Transform3D:
	if distance_m != _frame_m:
		_frame_m = distance_m
		_frame = _road.pose(distance_m, 0.0)
		_bank = _blend(distance_m, func(s: TrackSection) -> float: return s.bank_m, 28.0)
		_wall = _blend(distance_m, func(s: TrackSection) -> float: return s.wall, 0.0)
		_shelf = _blend(distance_m, func(s: TrackSection) -> float: return s.shelf_m, 0.0)
		var crosses := func(s: TrackSection) -> float: return float(s.place == "bridge")
		_bridge = _blend(distance_m, crosses, 0.0)
		_far = _blend(distance_m, func(s: TrackSection) -> float: return s.far_bank_m, 8.0)
		_gorge = _blend(distance_m, func(s: TrackSection) -> float: return s.gorge_m, 0.0)
		var inland := func(s: TrackSection) -> float: return float(s.far_bank_m > 0.0)
		_inland = 1.0 if style.valley else _blend(distance_m, inland, 0.0)
	return _frame


func _piece(from: int, to: int) -> void:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_uv(CLIFF)
	_foam.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first := 0
	for side: int in [1, -1]:
		var last := PackedVector3Array()
		for distance in range(from, to + 1, STEP_M):
			var row := PackedVector3Array()
			for column in range(COLUMNS + 1):
				var spot := point(distance, float(column) / COLUMNS, side)
				# The outer edge hangs down, so nobody sees the land end in the air.
				if column == COLUMNS and (side > 0 or _inland > 0.0):
					spot.y -= SKIRT_M
				row.append(spot)
				var tint := _noise.get_noise_2d(distance * 0.4, column * 0.7)
				_surface.set_color(style.rock.lightened(0.06 + tint * 0.12))
				_surface.add_vertex(spot)
				if distance > from and column > 0 and not _in_gorge(distance):
					var here := first + (distance - from) / STEP_M * (COLUMNS + 1) + column
					_cell(here, COLUMNS + 1, side > 0)
			if side < 0 and not style.valley and not last.is_empty():
				_breaker(last, row)
			last = row
		first += ((to - from) / STEP_M + 1) * (COLUMNS + 1)
	_surface.generate_normals()
	_show(_surface.commit(), land, "Land%d" % from)
	if not style.valley:
		_show(_foam.commit(), material, "Foam%d" % from)


## Whether the row that ends here reaches into a gorge that cuts through the road.
func _in_gorge(distance: int) -> bool:
	for gap in _road.gaps:
		var rims := _rims(gap)
		if distance > rims.x and distance <= rims.y:
			return true
	return false


## The gorge starts and ends on a row of the ground, so both fit together.
func _rims(gap: Vector2i) -> Vector2i:
	var first := posmod(-RUNOFF_M, STEP_M)
	var from := floori(float(gap.x - 2 - first) / STEP_M) * STEP_M + first
	return Vector2i(from, ceili(float(gap.y + 2 - first) / STEP_M) * STEP_M + first)


## A gorge across the road: two rock walls that face each other and a river at the bottom.
func _gorge_across(gap: Vector2i) -> void:
	var rims := _rims(gap)
	var near := _rim(rims.x)
	var far := _rim(rims.y)
	var width := near.size()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_uv(CLIFF)
	_surface.set_color(style.rock)
	var river := PackedVector3Array()
	for row in range(GORGE_ROWS + 1):
		var share := float(row) / GORGE_ROWS
		# Down one wall, across the bottom and up the other one.
		var across := share
		var drop := 1.0
		if share < 0.38:
			drop = pow(share / 0.38, 0.8)
			across = 0.17 * drop
		elif share > 0.62:
			drop = pow((1.0 - share) / 0.38, 0.8)
			across = 1.0 - 0.17 * drop
		else:
			across = remap(share, 0.38, 0.62, 0.17, 0.83)
		for column in range(width):
			var spot := near[column].lerp(far[column], across)
			var bottom := minf(near[column].y, far[column].y) - GORGE_M
			var rim := lerpf(near[column].y, far[column].y, across)
			spot.y = lerpf(rim, bottom, drop)
			# Ledges and buttresses, but none at the rim, where the ground has to fit.
			var rough := smoothstep(0.0, 0.25, drop)
			var along := (far[column] - near[column]).normalized()
			var out := _crags.get_noise_3d(spot.x * 1.3, spot.y * 2.2, spot.z * 1.3)
			spot += along * out * 5.0 * rough * (1.0 if share < 0.5 else -1.0)
			spot.y += 1.6 * out * rough
			if row == GORGE_ROWS / 2:
				river.append(Vector3(spot.x, bottom + 1.9, spot.z))
			_surface.add_vertex(spot)
			if row > 0 and column > 0:
				_cell(row * width + column, width, true)
	_surface.generate_normals()
	_show(_surface.commit(), land, "Gorge%d" % gap.x)
	_river(river, (far[width / 2] - near[width / 2]).normalized())


## The upper edge of the gorge at a station, from far left across the road to far right.
func _rim(distance: int) -> PackedVector3Array:
	var rim := PackedVector3Array()
	for column in range(COLUMNS, -1, -1):
		rim.append(point(distance, float(column) / COLUMNS, -1))
	for step in range(1, 12):
		var spot := _road.pose(distance, lerpf(-edge_m, edge_m, step / 12.0)).origin
		rim.append(spot + Vector3.DOWN * 0.55)
	for column in range(COLUMNS + 1):
		rim.append(point(distance, float(column) / COLUMNS, 1))
	return rim


func _river(line: PackedVector3Array, along: Vector3) -> void:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(1, line.size()):
		var corners := [
			line[index - 1] - along * 9.0,
			line[index] - along * 9.0,
			line[index] + along * 9.0,
			line[index - 1] + along * 9.0
		]
		for corner: int in [0, 1, 2, 0, 2, 3]:
			_surface.set_normal(Vector3.UP)
			_surface.add_vertex(corners[corner])
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.10, 0.17, 0.16)
	water.roughness = 0.08
	water.metallic_specular = 0.8
	water.cull_mode = BaseMaterial3D.CULL_DISABLED
	var part := MeshInstance3D.new()
	part.name = "River"
	part.mesh = _surface.commit()
	part.material_override = water
	add_child(part)


func _cell(here: int, width: int, landward: bool) -> void:
	var before := here - width
	var order := [before - 1, here - 1, here, before - 1, here, before]
	if not landward:
		order.reverse()
	for index: int in order:
		_surface.add_index(index)


## A strip of surf where the slope meets the water.
func _breaker(last: PackedVector3Array, row: PackedVector3Array) -> void:
	if last[-1].y > sea_level or row[-1].y > sea_level:
		return
	var a := _waterline(last)
	var b := _waterline(row)
	var out := Vector3(row[-1].x - row[0].x, 0, row[-1].z - row[0].z).normalized()
	var corners := [a - out, b - out, b + out * 9.0, a + out * 9.0]
	for index: int in [0, 1, 2, 0, 2, 3]:
		_foam.set_color(Color.WHITE)
		_foam.set_normal(Vector3.UP)
		_foam.set_uv(Vector2(FOAM, 0.0 if index < 2 else 1.0))
		_foam.add_vertex(corners[index])


func _waterline(row: PackedVector3Array) -> Vector3:
	for index in range(1, row.size()):
		if row[index].y <= sea_level:
			var share := inverse_lerp(row[index - 1].y, row[index].y, sea_level)
			return row[index - 1].lerp(row[index], share) + Vector3.UP * 0.09
	return row[-1]


## The hill over a tunnel: half a dome swept along the road, closed by a rock face around
## each portal.
func _hill(tunnel: Vector2i) -> void:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_uv(CLIFF)
	var rows := (tunnel.y - tunnel.x) / STEP_M
	var width := HILL_COLUMNS + 1
	for row in range(rows + 1):
		var distance := lerpf(tunnel.x, tunnel.y, float(row) / rows)
		for column in range(width):
			_surface.set_color(style.rock)
			_surface.add_vertex(_dome(distance, column, tunnel))
			if row > 0 and column > 0:
				_cell(row * width + column, width, false)
	_surface.generate_normals()
	_show(_surface.commit(), land, "Hill%d" % tunnel.x)
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_uv(CLIFF)
	_surface.set_smooth_group(-1)
	_surface.set_color(style.rock)
	for end: int in [tunnel.x, tunnel.y]:
		for column in range(1, width):
			for ring in range(3):
				var corners: Array[Vector3] = []
				for spot: Vector2i in [
					Vector2i(column - 1, ring),
					Vector2i(column, ring),
					Vector2i(column, ring + 1),
					Vector2i(column - 1, ring + 1)
				]:
					corners.append(_face(end, spot.x, spot.y / 3.0, tunnel))
				for index: int in [0, 1, 2, 0, 2, 3]:
					_surface.add_vertex(corners[index])
	_surface.generate_normals()
	_show(_surface.commit(), land, "Face%d" % tunnel.x)


func _dome(distance_m: float, column: int, tunnel: Vector2i) -> Vector3:
	var angle := PI * column / HILL_COLUMNS
	var inside := minf(distance_m - tunnel.x, tunnel.y - distance_m)
	var size := smoothstep(-10.0, 60.0, inside)
	var rough := _noise.get_noise_2d(distance_m * 0.9, column * 2.3)
	var wide := lerpf(24.0, 40.0, size) * (1.0 + 0.22 * rough)
	var high := lerpf(19.0, 34.0, size) * (1.0 + 0.30 * rough)
	# The foot reaches below the road, down into the slopes on both sides.
	var spot := Vector2(-cos(angle) * wide, sin(angle) * high - 3.0)
	var frame := _frame_at(distance_m)
	var right := Vector3(frame.basis.x.x, 0, frame.basis.x.z).normalized()
	if column in [0, HILL_COLUMNS]:
		spot.y -= 14.0
	return frame.origin + right * spot.x + Vector3.UP * spot.y


## From the rim of the portal at share 0 to the outline of the hill at share 1.
func _face(end: int, column: int, share: float, tunnel: Vector2i) -> Vector3:
	var frame := _road.pose(end, 0.0)
	var angle := PI * column / HILL_COLUMNS
	var rim := Vector3(
		-(_road.half_width_m + 1.5) * cos(angle),
		(3.0 if sin(angle) > 0.01 else -3.0) + (_road.definition.ceiling_m - 1.9) * sin(angle),
		0
	)
	var place := (frame * rim).lerp(_dome(end, column, tunnel), share)
	if share > 0.0 and share < 1.0:
		var out := 1.0 if end == tunnel.x else -1.0
		place += frame.basis.z * out * 2.2 * _noise.get_noise_2d(column * 5.0, share * 31.0 + end)
	return place


func _show(mesh: ArrayMesh, look: ShaderMaterial, label: String) -> void:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.material_override = look
	add_child(part)


func set_dusk(dusk: float) -> void:
	material.set_shader_parameter("dusk", dusk)
	land.set_shader_parameter("dusk", dusk)


func set_wave_time(seconds: float) -> void:
	material.set_shader_parameter("wave_time", seconds)
