class_name TrackQuery
extends RefCounted

const STEP_M := TrackDefinition.STEP_M

var definition: TrackDefinition
var length_m: float
var half_width_m: float
var tunnels: Array[Vector2i] = []
var lanes: Array[float] = []
var _frames: Array[Transform3D] = []


func _init(track: TrackDefinition) -> void:
	definition = track
	length_m = track.length_m
	half_width_m = track.lane_count * track.lane_width_m * 0.5
	for index in range(track.lane_count):
		lanes.append((index + 0.5) * track.lane_width_m - half_width_m)
	if track.tunnel != Vector2i.ZERO:
		tunnels.append(track.tunnel)
	_build_frames()


func heading(distance_m: float) -> float:
	return definition.turn_radians * sin(distance_m * TAU / definition.wavelength_m)


func curvature(distance_m: float) -> float:
	var frequency := TAU / definition.wavelength_m
	return -definition.turn_radians * frequency * cos(distance_m * frequency)


func grade(distance_m: float) -> float:
	return definition.peak_grade * sin(distance_m * TAU / definition.wavelength_m)


func pose(distance_m: float, lateral_m: float = 0.0) -> Transform3D:
	var sample := clampf(distance_m / STEP_M, 0.0, _frames.size() - 1)
	var index := mini(floori(sample), _frames.size() - 2)
	var frame := _frames[index].interpolate_with(_frames[index + 1], sample - index)
	return frame.translated_local(Vector3.RIGHT * lateral_m)


func project(point: Vector3) -> Vector2:
	var best := INF
	var result := Vector2.ZERO
	for index in range(_frames.size() - 1):
		var start := _frames[index].origin
		var end := _frames[index + 1].origin
		var nearest := Geometry3D.get_closest_point_to_segment(point, start, end)
		var error := point.distance_squared_to(nearest)
		if error < best:
			best = error
			var station := index * STEP_M + start.distance_to(nearest)
			var lateral := (point - nearest).dot(pose(station).basis.x)
			result = Vector2(station, lateral)
	return result


func _build_frames() -> void:
	var center := Vector3.ZERO
	for station in range(0, definition.length_m + 1, STEP_M):
		var basis := Basis.from_euler(Vector3(asin(grade(station)), heading(station), 0.0))
		_frames.append(Transform3D(basis, center))
		center -= basis.z * STEP_M
