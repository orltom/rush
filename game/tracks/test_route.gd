extends Node3D

const COURSE := preload("res://tracks/short_coast.tres")
const ASPHALT := Color("#333a42")
const MARKING := Color("#f0e6cf")
const COAST := preload("res://tracks/pacific_coast/seaside.tscn")
const MINERAL := preload("res://tracks/pacific_coast/materials/mineral.gdshader")
const ASPHALT_FINISH := 1.0

var track: TrackQuery
var look: Node3D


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
		_asphalt(surface, start, width)
	surface.generate_normals()
	var paving := ShaderMaterial.new()
	paving.shader = MINERAL
	paving.set_shader_parameter("pavement", true)
	paving.set_shader_parameter("half_width", track.half_width_m)
	paving.set_shader_parameter("tunnel", Vector2(COURSE.tunnel))
	var road := MeshInstance3D.new()
	road.mesh = surface.commit()
	road.material_override = paving
	add_child(road)
	road.create_trimesh_collision()
	_add_markings()
	look = COAST.instantiate()
	add_child(look)
	look.build(track, paving)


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


func _asphalt(surface: SurfaceTool, station: int, width: float) -> void:
	var points := [
		Vector2(station, -width),
		Vector2(station + TrackQuery.STEP_M, -width),
		Vector2(station, width),
		Vector2(station + TrackQuery.STEP_M, width),
	]
	for index in [0, 1, 2, 2, 1, 3]:
		var at: Vector2 = points[index]
		surface.set_color(ASPHALT)
		surface.set_uv(Vector2(at.y, ASPHALT_FINISH))
		surface.set_uv2(Vector2(at.x, 0.0))
		surface.add_vertex(track.pose(at.x, at.y).origin)


func _mesh(geometry: Mesh, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.13
	instance.mesh = geometry
	instance.material_override = material
	add_child(instance)
	return instance
