extends Node3D

enum Finish { PLAIN, ASPHALT, MARKING, RAIL, LINING, PORTAL, ARCH_FACE }

const Fixture := preload("res://shared/fixture.gd")
const STEP_M := TrackDefinition.STEP_M
const STEEL := Color("696769")
const CONCRETE := Color("484342")

var road: TrackQuery
var _station := 0
var _mounts: Array[Transform3D] = []
var _surface := SurfaceTool.new()


func build(query: TrackQuery, paving: ShaderMaterial) -> void:
	road = query
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for interval in road.tunnels:
		for station in range(interval.x, interval.y, STEP_M):
			_station = station
			_tunnel(road.pose(station), road.pose(station + STEP_M), station, interval)
	_surface.generate_normals()
	var shell := MeshInstance3D.new()
	shell.name = "TunnelShell"
	shell.mesh = _surface.commit()
	shell.material_override = paving
	add_child(shell)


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
