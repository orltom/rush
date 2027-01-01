extends Node3D
## Street lamps on the seaward side of the open road. They strike one after another
## at dusk. Their light is drawn, not computed, so it costs one draw call.

const PITCH_M := 40
const FIRST_M := 24
const HEIGHT_M := 7.4
const REACH_M := 3.6
const BEND_M := 1.8
const BEND_STEPS := 10
## Lamps keep this distance from the tunnel, which has its own lighting.
const PORTAL_GAP_M := 20
const FIRST_STRIKE_S := 0.8
const STRIKE_STEP_S := 0.12
const STEEL := Color("3c3f45")

var clock := 0.0
## First and last station of the row, and the lateral position of the lamp heads.
var span := Vector2.ZERO
var head_lateral := 0.0
var stations := PackedInt32Array()
## The row starts at the first lamp place from here on.
var from_m := 0
var _light := ShaderMaterial.new()


func build(road: TrackQuery, pose: Callable) -> void:
	var mast_lateral := -(road.half_width_m + 1.3)
	head_lateral = mast_lateral + REACH_M
	var places: Array[Transform3D] = []
	var glow := SurfaceTool.new()
	glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first := FIRST_M + ceili(maxf(0.0, from_m - FIRST_M) / PITCH_M) * PITCH_M
	var last := first
	for station in range(first, road.definition.length_m, PITCH_M):
		last = station
		if _covered(road, station):
			continue
		stations.append(station)
		var frame: Transform3D = pose.call(station, 0.0)
		var strike := FIRST_STRIKE_S + STRIKE_STEP_S * (station - first) / PITCH_M
		places.append(frame)
		var head := frame.translated_local(Vector3(head_lateral, HEIGHT_M, 0))
		_quad(glow, head, Vector3(0, -0.1, 0), Vector3.RIGHT * 0.3, Vector3.BACK * 0.5, strike, 0)
		_quad(glow, head, Vector3(0, -0.2, 0), Vector3.RIGHT * 1.7, Vector3.UP * 1.2, strike, 1)
		var ground := frame.translated_local(Vector3(head_lateral + 1.5, 0.05, 0))
		_quad(glow, ground, Vector3.ZERO, Vector3.RIGHT * 7.0, Vector3.BACK * 9.0, strike, 2)
	span = Vector2(first, last)
	_masts(places, mast_lateral)
	_light.shader = preload("res://tracks/pacific_coast/materials/street_lamp.gdshader")
	var part := MeshInstance3D.new()
	part.name = "Light"
	part.mesh = glow.commit()
	part.material_override = _light
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)


func _covered(road: TrackQuery, station: int) -> bool:
	for tunnel in road.tunnels:
		if station > tunnel.x - PORTAL_GAP_M and station < tunnel.y + PORTAL_GAP_M:
			return true
	return false


func set_dusk(dusk: float) -> void:
	_light.set_shader_parameter("dusk", dusk)


func set_time(seconds: float) -> void:
	clock = seconds
	_light.set_shader_parameter("clock", clock)


## All masts are alike, so they share one mesh and one draw call.
func _masts(places: Array[Transform3D], lateral: float) -> void:
	var surface := SurfaceTool.new()
	# The pole starts below the road, because the ground falls away towards the sea.
	var straight := HEIGHT_M - BEND_M
	var pole := CylinderMesh.new()
	pole.top_radius = 0.07
	pole.bottom_radius = 0.11
	pole.height = straight + 4.0
	pole.radial_segments = 8
	surface.append_from(pole, 0, Transform3D(Basis(), Vector3(lateral, straight * 0.5 - 2.0, 0)))
	# The top sweeps over the road in one curve instead of a square arm.
	var last := Vector3(lateral, straight, 0)
	for step in range(1, BEND_STEPS + 1):
		var turn := PI * 0.5 * step / BEND_STEPS
		var point := Vector3(
			lateral + REACH_M * (1.0 - cos(turn)), straight + BEND_M * sin(turn), 0
		)
		var piece := CylinderMesh.new()
		piece.top_radius = 0.06
		piece.bottom_radius = 0.07
		piece.height = last.distance_to(point) + 0.03
		piece.radial_segments = 8
		var along := Basis(Quaternion(Vector3.UP, (point - last).normalized()))
		surface.append_from(piece, 0, Transform3D(along, (last + point) * 0.5))
		last = point
	var head := SphereMesh.new()
	head.radial_segments = 16
	head.rings = 8
	var seat := Transform3D(Basis.from_scale(Vector3(0.5, 0.2, 1.15)), last)
	surface.append_from(head, 0, seat)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = STEEL
	paint.roughness = 0.7
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = surface.commit()
	batch.instance_count = places.size()
	for index in range(places.size()):
		batch.set_instance_transform(index, places[index])
	var masts := MultiMeshInstance3D.new()
	masts.name = "Masts"
	masts.multimesh = batch
	masts.material_override = paint
	add_child(masts)


func _quad(
	glow: SurfaceTool,
	frame: Transform3D,
	offset: Vector3,
	half_u: Vector3,
	half_v: Vector3,
	strike: float,
	kind: int
) -> void:
	var corners := [
		[-half_u - half_v, Vector2(0, 0)],
		[half_u - half_v, Vector2(1, 0)],
		[half_u + half_v, Vector2(1, 1)],
		[-half_u + half_v, Vector2(0, 1)]
	]
	for index: int in [0, 1, 2, 0, 2, 3]:
		glow.set_uv(corners[index][1])
		glow.set_uv2(Vector2(strike, kind))
		glow.add_vertex(frame * (offset + corners[index][0]))
