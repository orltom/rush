extends Node3D

const COURSE := preload("res://tracks/short_coast.tres")
const ASPHALT := Color("#333a42")
const MARKING := Color("#f0e6cf")

var track: TrackQuery


func _ready() -> void:
	var error := COURSE.validation_error()
	if not error.is_empty():
		push_error(error)
		return
	track = TrackQuery.new(COURSE)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for start in range(0, COURSE.length_m, TrackQuery.STEP_M):
		var width := track.half_width_m
		_strip(surface, start, start + TrackQuery.STEP_M, -width, width, 0.0)
	surface.generate_normals()
	var road := _mesh(surface.commit(), ASPHALT)
	road.create_trimesh_collision()
	_add_markings()
	_add_coast()


func _add_markings() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width := track.half_width_m
	for edge: float in [-width + 0.2, width - 0.2]:
		for start in range(0, COURSE.length_m, TrackQuery.STEP_M):
			_strip(surface, start, start + TrackQuery.STEP_M, edge - 0.08, edge + 0.08, 0.02)
	for lane in range(1, COURSE.lane_count):
		var offset := -width + lane * COURSE.lane_width_m
		for start in range(8, COURSE.length_m - 8, 12):
			_strip(surface, start, start + 5, offset - 0.09, offset + 0.09, 0.025)
	var inner := track.lanes.size() >> 1
	for slot in range(RaceDirector.RIVAL_COUNT + 1):
		var start := RaceDirector.REAR_GRID_M
		start += (RaceDirector.RIVAL_COUNT - slot) * RaceDirector.GRID_SPACING_M
		var lane := track.lanes[inner - 1 + slot % 2]
		_strip(surface, start, start + 0.6, lane - 1.2, lane + 1.2, 0.03)
	_strip(surface, track.length_m - 1, track.length_m, -width, width, 0.03)
	surface.generate_normals()
	_mesh(surface.commit(), MARKING)


func _strip(
	surface: SurfaceTool, start: float, end: float, left: float, right: float, lift: float
) -> void:
	var a := track.pose(start, left).origin + Vector3.UP * lift
	var b := track.pose(start, right).origin + Vector3.UP * lift
	var c := track.pose(end, left).origin + Vector3.UP * lift
	var d := track.pose(end, right).origin + Vector3.UP * lift
	for point in [a, c, b, b, c, d]:
		surface.add_vertex(point)


func _add_coast() -> void:
	var sea := PlaneMesh.new()
	sea.size = Vector2(1800, 1800)
	_mesh(sea, Color("#326d82")).position = Vector3(0, -5, -320)

	var land := SurfaceTool.new()
	land.begin(Mesh.PRIMITIVE_TRIANGLES)
	for start in range(0, COURSE.length_m, TrackQuery.STEP_M):
		_strip(land, start, start + TrackQuery.STEP_M, -180.0, -track.half_width_m, -2.0)
	land.generate_normals()
	_mesh(land.commit(), Color("#58644f"))


func _mesh(geometry: Mesh, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	instance.mesh = geometry
	instance.material_override = material
	add_child(instance)
	return instance
