extends Node3D

enum Finish { PLAIN, ASPHALT, MARKING, RAIL, LINING, PORTAL, ARCH_FACE }

const Fixture := preload("res://shared/fixture.gd")

const STEP_M := TrackDefinition.STEP_M
const MARGIN_M := TrackQuery.MARGIN_M
# The road is drawn in pieces of this length, so what lies behind a bend costs nothing.
const PIECE_M := 800
const PAINT := Color("efe9cf")
const STEEL := Color("696769")
const CONCRETE := Color("484342")

var road: TrackQuery
var paving := ShaderMaterial.new()
var _station := 0
var _mounts: Array[Transform3D] = []
var _surface := SurfaceTool.new()


func build(course: TrackQuery, markers := false, finish_line := true) -> void:
	road = course
	road.build_frames()
	var size := road.definition.length_m
	paving.shader = preload("res://tracks/pacific_coast/materials/mineral.gdshader")
	paving.set_shader_parameter("pavement", true)
	paving.set_shader_parameter("half_width", road.half_width_m)
	light_tunnel(0.0)
	_show_ice()
	_begin()
	for distance in range(-MARGIN_M, size + MARGIN_M, STEP_M):
		if distance > -MARGIN_M and (distance + MARGIN_M) % PIECE_M == 0:
			_finish_piece()
			_begin()
		var a := pose(distance, 0)
		var b := pose(distance + STEP_M, 0)
		_station = distance
		if road.over_gap(distance + 1):
			continue
		_road(a, b, distance)
		if road.over_gap(distance - 1) or road.over_gap(distance + STEP_M + 1):
			_broken_edge(a if road.over_gap(distance - 1) else b)
		if markers and distance % 12 == 0:
			_markers(a, distance)
		if finish_line and distance == size:
			_strip(
				a,
				a.translated_local(Vector3.FORWARD * 0.65),
				Vector2(-road.half_width_m, 0.04),
				Vector2(road.half_width_m, 0.04),
				PAINT
			)
		for tunnel in road.tunnels:
			if distance >= tunnel.x and distance < tunnel.y:
				_tunnel(a, b, distance, tunnel)
	_finish_piece()


## The surface knows one tunnel at a time. Tell it which one the car is close to.
func light_tunnel(distance_m: float) -> void:
	var tunnel := road.nearest_tunnel(distance_m)
	paving.set_shader_parameter(
		"tunnel", Vector2(-200, -100) if tunnel == Vector2i.ZERO else Vector2(tunnel)
	)


## Tell the surface where ice lies on the road.
func _show_ice() -> void:
	var spans := PackedVector2Array()
	var from := 0
	for section in road.definition.sections:
		if section.grip < 0.8:
			if not spans.is_empty() and spans[-1].y == from:
				spans[-1].y = from + section.length_m
			else:
				spans.append(Vector2(from, from + section.length_m))
		from += section.length_m
	spans.resize(8)
	paving.set_shader_parameter("ice", spans)
	var wet := PackedVector2Array()
	for place in road.waterfalls:
		wet.append(Vector2(place - 34.0, place + 60.0))
	wet.resize(4)
	paving.set_shader_parameter("soaked", wet)


## Torn concrete with bent steel sticking out, where the road breaks off.
func _broken_edge(frame: Transform3D) -> void:
	var half := road.half_width_m
	var out := frame.basis.z * (1.0 if road.over_gap(_station - 1) else -1.0)
	_surface.set_color(CONCRETE * 0.8)
	var top: Array[Vector3] = []
	var low: Array[Vector3] = []
	for index in range(15):
		var x := lerpf(-half, half, index / 14.0)
		var ragged := absf(sin(index * 12.9898) * 43758.5453)
		ragged -= floorf(ragged)
		top.append(frame * Vector3(x, 0, 0))
		low.append(frame * Vector3(x, -0.9 - 1.6 * ragged, 0) + out * (0.2 + 1.1 * ragged))
	for index in range(14):
		for order: Array in [[0, 1, 2, 0, 2, 3], [0, 2, 1, 0, 3, 2]]:
			var corners := [top[index], top[index + 1], low[index + 1], low[index]]
			for corner: int in order:
				_surface.add_vertex(corners[corner])
	for index in range(9):
		var x := lerpf(-half + 0.4, half - 0.4, index / 8.0)
		var bend := sin(index * 7.3) * 0.35
		var root := frame * Vector3(x, -0.5, 0)
		var tip := root + out * (1.1 + 0.5 * absf(bend)) + Vector3(0, bend, 0)
		_surface.set_color(Color("6b4a38"))
		for side: Vector3 in [Vector3.UP * 0.035, frame.basis.x * 0.035]:
			for corner: Vector3 in [
				root - side, tip - side, tip + side, root - side, tip + side, root + side
			]:
				_surface.add_vertex(corner)


func _begin() -> void:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_uv(Vector2.ZERO)
	_surface.set_uv2(Vector2.ZERO)
	_surface.set_smooth_group(-1)


func _finish_piece() -> void:
	_surface.generate_normals()
	var geometry := MeshInstance3D.new()
	geometry.mesh = _surface.commit()
	geometry.material_override = paving
	add_child(geometry)


func pose(distance_m: float, lateral_m: float) -> Transform3D:
	return road.pose(distance_m, lateral_m)


func _strip(
	a: Transform3D,
	b: Transform3D,
	start: Vector2,
	end: Vector2,
	color: Color,
	finish: Finish = Finish.PLAIN
) -> void:
	var left := Vector3(start.x, start.y, 0)
	var right := Vector3(end.x, end.y, 0)
	_surface.set_color(color)
	var corners := [a * left, b * left, b * right, a * right]
	for index in [0, 1, 2, 0, 2, 3]:
		if finish != Finish.PLAIN:
			# Local cross-road distance keeps wear aligned through bends.
			_surface.set_uv(Vector2(start.x if index < 2 else end.x, finish))
		_surface.set_uv2(
			Vector2(_station + (STEP_M if index in [1, 2] else 0), start.y if index < 2 else end.y)
		)
		_surface.add_vertex(corners[index])
	if finish != Finish.PLAIN:
		_surface.set_uv(Vector2.ZERO)


func _road(a: Transform3D, b: Transform3D, distance: int) -> void:
	var asphalt := Color("49484b")
	var wide := road.widening(distance)
	var next := road.widening(distance + STEP_M)
	_asphalt(a, b, Vector2(wide, next), asphalt)
	for side in [-1, 1]:
		var x: float = side * road.half_width_m
		# The right edge moves where the road gets wider or narrower.
		var c := a.translated_local(Vector3.RIGHT * wide) if side > 0 else a
		var d := b.translated_local(Vector3.RIGHT * next) if side > 0 else b
		_strip(c, d, Vector2(x, 0), Vector2(x, -1.5), CONCRETE)
		_line(c, d, x * 0.95, 0.09)
		_guardrail(c, d, x, distance)
	var is_stop := wide > road.definition.lane_width_m + 0.1
	if distance % 12 in [0, 2]:
		for lane in range(1, road.lanes.size()):
			var x := lane * road.definition.lane_width_m - road.half_width_m
			if (
				x < road.half_width_m + wide - 1.6
				and not (is_stop and lane >= road.definition.lane_count)
			):
				_line(a, b, x, 0.1)
	if is_stop:
		_beside_stop(a, b, distance)


func _line(a: Transform3D, b: Transform3D, x: float, half: float) -> void:
	_strip(a, b, Vector2(x - half, 0.025), Vector2(x + half, 0.025), PAINT, Finish.MARKING)


## The surface from edge to edge. The second texture coordinate tells the shader how much
## wider than usual the road is there.
func _asphalt(a: Transform3D, b: Transform3D, wide: Vector2, color: Color) -> void:
	var half := road.half_width_m
	_surface.set_color(color)
	for corner: Array in [
		[a, -half, wide.x, 0],
		[b, -half, wide.y, STEP_M],
		[b, half + wide.y, wide.y, STEP_M],
		[a, -half, wide.x, 0],
		[b, half + wide.y, wide.y, STEP_M],
		[a, half + wide.x, wide.x, 0],
	]:
		var frame: Transform3D = corner[0]
		_surface.set_uv(Vector2(corner[1], Finish.ASPHALT))
		_surface.set_uv2(Vector2(_station + corner[3], corner[2]))
		_surface.add_vertex(frame * Vector3(corner[1], 0, 0))
	_surface.set_uv(Vector2.ZERO)


## Lines at the mouth of a rest stop, and the island with its kerb and rails.
func _beside_stop(a: Transform3D, b: Transform3D, distance: int) -> void:
	const KERB_M := 0.16
	var island := road.island_at(distance)
	if island == Vector2.ZERO or road.island_at(distance + STEP_M) == Vector2.ZERO:
		if distance % 6 in [0, 2]:
			_line(a, b, road.half_width_m * 0.95, 0.12)
		if road.island_at(distance + STEP_M) != Vector2.ZERO:
			_island_end(b, road.island_at(distance + STEP_M), 1.0)
		elif island != Vector2.ZERO:
			_island_end(a, island, -1.0)
		return
	_line(a, b, road.half_width_m * 0.95, 0.09)
	_line(a, b, island.y + 0.45, 0.07)
	_strip(a, b, Vector2(island.x, 0), Vector2(island.x, KERB_M), CONCRETE * 1.5)
	_strip(a, b, Vector2(island.x, KERB_M), Vector2(island.y, KERB_M), CONCRETE * 1.2)
	_strip(a, b, Vector2(island.y, KERB_M), Vector2(island.y, 0), CONCRETE * 1.5)
	# The rail of the island faces the road. The side of the pumps stays open.
	_guardrail(a, b, island.x + 0.25, distance)


## A round cushion in warning colours, so nobody misses where the island begins.
func _island_end(frame: Transform3D, island: Vector2, way: float) -> void:
	const RIBS := 10
	var half := (island.y - island.x) * 0.5
	var middle := frame.translated_local(Vector3.RIGHT * (island.x + half))
	for level in range(4):
		_surface.set_color(Color("e8b21c") if level % 2 == 0 else Color("191a1c"))
		for rib in range(RIBS):
			var a := PI * rib / RIBS
			var b := PI * (rib + 1) / RIBS
			var from := Vector3(-cos(a) * half, 0, way * sin(a) * half * 1.3)
			var to := Vector3(-cos(b) * half, 0, way * sin(b) * half * 1.3)
			var low := Vector3.UP * level * 0.26
			var high := low + Vector3.UP * 0.26
			for corner: Vector3 in [
				from + low, to + low, to + high, from + low, to + high, from + high
			]:
				_surface.add_vertex(middle * corner)
			if level == 3:
				for corner: Vector3 in [from + high, to + high, high]:
					_surface.add_vertex(middle * corner)


func _markers(frame: Transform3D, distance: int) -> void:
	# Fixed roadside references make lateral motion legible in the grey course.
	var back := frame.translated_local(Vector3.FORWARD * 0.26)
	for side in [-1.0, 1.0]:
		var x: float = side * (road.half_width_m + 0.25)
		var height := 3.2 if distance % 48 == 0 else 1.8
		var face := frame.translated_local(Vector3.RIGHT * 0.24)
		var base := Vector2(x, 0.0)
		var top := Vector2(x, height)
		var band := Vector2(x, height - 0.48)
		_strip(frame, back, base, top, Color("263343"))
		_strip(frame, face, base, band, Color("344153"))
		_strip(frame, face, band, top, Color("ffad45"))


func _guardrail(a: Transform3D, b: Transform3D, x: float, distance: int) -> void:
	# Folded W-beam. The raised lips catch light independently of the web.
	var lip := x * 0.985
	var last := Vector2(x, 0.46)
	for point: Vector2 in [
		Vector2(lip, 0.51),
		Vector2(x, 0.61),
		Vector2(lip, 0.71),
		Vector2(lip, 0.75),
		Vector2(x, 0.8)
	]:
		_strip(a, b, last, point, STEEL, Finish.RAIL)
		last = point
	if distance % 4 != 0:
		return
	var post := a.translated_local(Vector3.FORWARD * 0.16)
	_strip(a, post, Vector2(x, 0), Vector2(x, 0.87), STEEL, Finish.RAIL)
	_strip(
		a,
		a.translated_local(Vector3.UP * 0.87),
		Vector2(x, 0),
		Vector2(x * 1.018, 0),
		STEEL,
		Finish.RAIL
	)
	if distance % 8 == 0:
		# The reflector belongs to the rail, so it goes with the rail where a wreck tears it.
		var low := Vector2(lip * 0.997, 0.65)
		_strip(a, post, low, Vector2(lip * 0.997, 0.79), Color("ffa320"), Finish.RAIL)


func _tunnel(a: Transform3D, b: Transform3D, distance: int, tunnel: Vector2i) -> void:
	for side in [-1, 1]:
		var x: float = side * (road.half_width_m + 0.4)
		_strip(a, b, Vector2(x, -1), Vector2(x, 3), Color("918779"), Finish.LINING)
		_strip(a, b, Vector2(x * 0.99, 1.2), Vector2(x * 0.99, 1.42), Color("d48c3f"))
		if distance % 8 == 0:
			_lamp(a, side)
	for segment in range(24):
		var start := _arch(segment)
		var end := _arch(segment + 1)
		_strip(a, b, start, end, Color("68635f"), Finish.LINING)
		_strip(a, b, start + Vector2(0, 1.5), end + Vector2(0, 1.5), CONCRETE)
	if distance == tunnel.x:
		_portal(a, 1)
	if distance == tunnel.y - STEP_M:
		_portal(b, -1)
		_hang_lamps()


func _lamp(frame: Transform3D, side: int) -> void:
	_mounts.append(
		frame.translated_local(
			Vector3(side * road.half_width_m * 0.645, road.definition.ceiling_m - 1.58, 0)
		)
	)


## All tunnel lamps are alike. Each part of them is one batch per tunnel.
func _hang_lamps() -> void:
	const HOUSING_LENGTH := 1.50
	var model := Node3D.new()
	Fixture.add(model, Transform3D(Basis(), Vector3.UP * 0.32), Vector3(0.16, 0.62, 0.62), STEEL)
	var shell := Vector3(0.87, 0.39, HOUSING_LENGTH)
	Fixture.add(model, Transform3D.IDENTITY, shell, Color("25272b"), false, true)
	var lens := Transform3D(Basis(), Vector3(0, -0.18, 0))
	Fixture.add(model, lens, Vector3(0.74, 0.21, 1.27), Color("ffdfa6"), true, true)
	# Keep the glow plane in front of the entire shell to avoid a hard depth cut.
	var glow := lens.translated_local(Vector3(0, -0.12, HOUSING_LENGTH * 0.5 + 0.04))
	Fixture.glow(model, glow, Vector2(3.4, 1.8), Color("ffbf75"))
	for part: MeshInstance3D in model.get_children():
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = part.mesh
		batch.instance_count = _mounts.size()
		for index in range(_mounts.size()):
			batch.set_instance_transform(index, _mounts[index] * part.transform)
		var lamps := MultiMeshInstance3D.new()
		lamps.multimesh = batch
		lamps.material_override = part.material_override
		lamps.cast_shadow = part.cast_shadow
		add_child(lamps)
	model.free()
	_mounts.clear()


func _portal(frame: Transform3D, direction: int) -> void:
	var front := frame.translated_local(Vector3.BACK * direction * 6.5)
	var lip := front.translated_local(Vector3.BACK * direction * 0.34)
	for side in [-1, 1]:
		var x: float = (road.half_width_m + 0.38) * side
		_strip(frame, front, Vector2(x, 0), Vector2(x, 3), Color("857866"), Finish.PORTAL)
		_strip(frame, front, Vector2(x * 0.99, 1.2), Vector2(x * 0.99, 1.42), Color("d48c3f"))
		Fixture.add(
			self,
			frame.translated_local(
				Vector3(side * (road.half_width_m + 1.27), 1.36, 3.25 * direction)
			),
			Vector3(1.74, 3.34, 6.5),
			Color("867d70")
		)
		Fixture.add(
			self,
			front.translated_local(Vector3(side * (road.half_width_m + 1.27), 0.58, 0)),
			Vector3(1.96, 1.32, 1.1),
			CONCRETE
		)
		# Continue the arch facing down to the plinth, flush with the projecting lip.
		var inner: float = (road.half_width_m + 0.4) * side
		var outer: float = inner + 1.74 * side
		var low := [Vector2(inner, 1.2), Vector2(outer, 1.2)]
		var high := [Vector2(inner, 3.0), Vector2(outer, 3.0)]
		_surface.set_color(Color("958979"))
		_arch_block(lip, low + high if side < 0 else high + low, -1 if side < 0 else 24)
		_strip(lip, front, low[0], high[0], CONCRETE)
		_strip(front, lip, low[1], high[1], CONCRETE)
	for i in range(24):
		var a := _arch(i)
		var b := _arch(i + 1)
		var c := _arch(i, 1.74)
		var d := _arch(i + 1, 1.74)
		_strip(front, frame, a, b, CONCRETE, Finish.PORTAL)
		_strip(frame, front, c, d, Color("716960"))
		_strip(front, lip, a, b, Color("302e2c"))
		_surface.set_color(Color("aea28f") if i % 2 else Color("a69a86"))
		_arch_block(lip, [a, c, b, d], i)
		_strip(lip, front, c, d, CONCRETE)


func _arch_block(face: Transform3D, corners: Array, block: int) -> void:
	# UV2 follows the blocks around the opening and from the inner to the outer edge.
	for index in [0, 1, 2, 2, 1, 3]:
		var v: Vector2 = corners[index]
		_surface.set_uv(Vector2(v.x, Finish.ARCH_FACE))
		_surface.set_uv2(Vector2(block + (1 if index >= 2 else 0), index % 2))
		_surface.add_vertex(face * Vector3(v.x, v.y, 0))
	_surface.set_uv(Vector2.ZERO)


func _arch(segment: int, offset := 0.0) -> Vector2:
	var angle := PI * segment / 24.0
	return Vector2(
		-(road.half_width_m + 0.4 + offset) * cos(angle),
		3 + (road.definition.ceiling_m - 3 + offset) * sin(angle)
	)
