class_name TrackQuery
extends RefCounted

const MARGIN_M := 80
const STEP_M := TrackDefinition.STEP_M
# Beside a valley this deep the edge counts as open.
const EDGE_DROP_M := 12.0
# Shape of a broken bridge: a ramp of this length ends this steep. The far side lies lower
# and leads down again.
const RAMP_M := 36.0
const LIP_GRADE := 0.11
const LANDING_M := 30.0
const LANDING_DROP_M := 1.0
# Over this length the road gets wider or narrower.
const TAPER_M := 80.0
# A rest stop widens the road by this much. Between it and the road lies an island, given
# as its near and far side beyond the edge of the road.
const REST_M := 9.0
const ISLAND := Vector2(0.8, 3.8)
# Where the pumps stand, as half a length around the middle of the stop.
const PUMPS_M := 24.0

var definition: TrackDefinition
var length_m: float
var half_width_m: float
var rail_limit_m: float
var lanes: Array[float] = []
## Every tunnel, in the order of the road.
var tunnels: Array[Vector2i] = []
## Every hole in the road, as first and last station.
var gaps: Array[Vector2i] = []
## Where rocks fall and where water does, as stations.
var rockfalls: Array[float] = []
var waterfalls: Array[float] = []
## Every rest stop, as first and last station of its island.
var rest_stops: Array[Vector2i] = []
## Snow and wind along the way.
var weather: TrackWeather
# Where the road is wider or narrower: first and last station and the change in metres.
var _changes: Array[Vector3] = []
var _frames: Array[Transform3D] = []
# Where each section starts, and the heading there. One more than there are sections.
var _starts := PackedFloat64Array([0.0])
var _headings := PackedFloat64Array([0.0])


func _init(track: TrackDefinition) -> void:
	definition = track
	length_m = track.length_m
	half_width_m = track.lane_width_m * track.lane_count * 0.5
	rail_limit_m = half_width_m - TrackDefinition.RAIL_CLEARANCE_M
	for i in range(track.lane_count):
		lanes.append((i + 0.5) * track.lane_width_m - half_width_m)
	if track.sections.any(func(section: TrackSection) -> bool: return section.lanes > 0):
		# The lane that exists only here and there comes last.
		lanes.append(half_width_m + 0.5 * track.lane_width_m)
	tunnels = track.tunnels()
	weather = TrackWeather.new(track, tunnels)
	for section in track.sections:
		if section.gap_m > 0:
			var from := int(_starts[-1]) + (section.length_m - section.gap_m) / 2
			from += from % STEP_M
			gaps.append(Vector2i(from, from + section.gap_m))
		if section.rockfall:
			rockfalls.append(_starts[-1] + section.length_m * 0.5)
		if section.waterfall:
			waterfalls.append(_starts[-1] + section.length_m * 0.5)
		var to := _starts[-1] + section.length_m
		if section.rest_stop:
			var ramp := int(TAPER_M) + 20
			rest_stops.append(Vector2i(int(_starts[-1]) + ramp, int(to) - ramp))
		if section.lanes != 0:
			var change := section.lanes * track.lane_width_m
			if (
				not _changes.is_empty()
				and _changes[-1].y == _starts[-1]
				and _changes[-1].z == change
			):
				_changes[-1].y = to
			else:
				_changes.append(Vector3(_starts[-1], to, change))
		_starts.append(to)
		_headings.append(_headings[-1] - deg_to_rad(section.turn_deg))


## The section at a station, or -1 before the start, behind the finish and on a track
## without sections.
func section_at(distance_m: float) -> int:
	if distance_m < 0.0 or distance_m >= _starts[-1]:
		return -1
	return _starts.bsearch(distance_m, false) - 1


func heading(distance_m: float) -> float:
	if not definition.sections.is_empty():
		var index := section_at(distance_m)
		if index < 0:
			return _headings[0] if distance_m < 0.0 else _headings[-1]
		var section := definition.sections[index]
		var done := (distance_m - _starts[index]) / section.length_m
		return _headings[index] - deg_to_rad(section.turn_deg) * (done - sin(TAU * done) / TAU)
	return definition.turn_radians * sin(distance_m * TAU / definition.wavelength_m)


# A positive yaw points left, whereas positive steering turns right.
func curvature(distance_m: float) -> float:
	if not definition.sections.is_empty():
		var index := section_at(distance_m)
		return (
			0.0
			if index < 0
			else definition.sections[index].peak_curvature() * _swell(index, distance_m)
		)
	var frequency := TAU / definition.wavelength_m
	return -definition.turn_radians * frequency * cos(distance_m * frequency)


func grade(distance_m: float) -> float:
	if not definition.sections.is_empty():
		var index := section_at(distance_m)
		if index < 0:
			return 0.0
		var section := definition.sections[index]
		if section.gap_m > 0:
			return _jump_grade(distance_m)
		return section.peak_grade() * _swell(index, distance_m) + _wave_grade(index, distance_m)
	return definition.peak_grade * sin(distance_m * TAU / definition.wavelength_m)


## Whole waves fill a section, so the road is level at both of its ends.
func _wave_grade(index: int, distance_m: float) -> float:
	var section := definition.sections[index]
	if section.wave_m == 0.0:
		return 0.0
	var pitch := section.length_m / roundf(section.length_m / section.wave_pitch_m)
	return PI * section.wave_m / pitch * sin(TAU * (distance_m - _starts[index]) / pitch)


## The ramp before a hole, a straight line across it and the way down behind it.
func _jump_grade(distance_m: float) -> float:
	var gap := gap_near(distance_m)
	if distance_m < gap.x:
		return LIP_GRADE * clampf(1.0 - (gap.x - distance_m) / RAMP_M, 0.0, 1.0)
	if distance_m < gap.y:
		return -LANDING_DROP_M / (gap.y - gap.x)
	var left := LIP_GRADE * RAMP_M * 0.5 - LANDING_DROP_M
	return -2.0 * left / LANDING_M * clampf(1.0 - (distance_m - gap.y) / LANDING_M, 0.0, 1.0)


## The hole closest to a station, or zero on a road without one.
func gap_near(distance_m: float) -> Vector2i:
	var best := Vector2i.ZERO
	var reach := INF
	for gap in gaps:
		var away := maxf(gap.x - distance_m, distance_m - gap.y)
		if away < reach:
			reach = away
			best = gap
	return best


## True where there is no road.
func over_gap(distance_m: float) -> bool:
	for gap in gaps:
		if distance_m > gap.x and distance_m < gap.y:
			return true
	return false


## Grip of the surface compared to dry asphalt.
func grip(distance_m: float) -> float:
	var index := section_at(distance_m)
	return 1.0 if index < 0 else definition.sections[index].grip


## How much wider the road is than usual. All of it is added or taken on the right.
func widening(distance_m: float) -> float:
	for change in _changes:
		if distance_m > change.x and distance_m < change.y:
			return change.z * _open_share(distance_m, change.x, change.y)
	for stop in rest_stops:
		var from := stop.x - TAPER_M - 20.0
		var to := stop.y + TAPER_M + 20.0
		if distance_m > from and distance_m < to:
			return REST_M * _open_share(distance_m, from, to)
	return 0.0


func _open_share(distance_m: float, from: float, to: float) -> float:
	return smoothstep(0.0, TAPER_M, minf(distance_m - from, to - distance_m))


## Distance from the middle to the edge of the asphalt on the side of `lateral`.
func edge_at(distance_m: float, lateral: float) -> float:
	return half_width_m + (widening(distance_m) if lateral > 0.0 else 0.0)


## How far out the middle of a car can get before it touches the rail on that side.
func rail_at(distance_m: float, lateral: float) -> float:
	return rail_limit_m + (widening(distance_m) if lateral > 0.0 else 0.0)


## Near and far side of the island of a rest stop, or zero where there is none.
func island_at(distance_m: float) -> Vector2:
	for stop in rest_stops:
		if distance_m >= stop.x and distance_m <= stop.y:
			return Vector2(half_width_m, half_width_m) + ISLAND
	return Vector2.ZERO


## Whether a car passes the pumps of a rest stop here.
func at_pumps(distance_m: float, lateral: float) -> bool:
	if lateral < half_width_m + ISLAND.y:
		return false
	for stop in rest_stops:
		if absf(distance_m - (stop.x + stop.y) * 0.5) < PUMPS_M:
			return true
	return false


## Whether a lane has its full width at a place.
func lane_open(index: int, distance_m: float) -> bool:
	var extra := 0.0
	for change in _changes:
		if distance_m > change.x and distance_m < change.y:
			extra = change.z * _open_share(distance_m, change.x, change.y)
	return lanes[index] + definition.lane_width_m * 0.5 <= half_width_m + extra + 0.3


## Road left in a lane before it ends, or INF if it goes on beyond `reach_m`.
func lane_left(index: int, distance_m: float, reach_m: float) -> float:
	if index < definition.lane_count - 1:
		return INF
	var ahead := 0.0
	while ahead <= reach_m:
		if not lane_open(index, distance_m + ahead):
			return ahead
		ahead += 20.0
	return INF


## From 0 at both ends of a section to 1 in its middle.
func _swell(index: int, distance_m: float) -> float:
	var done := (distance_m - _starts[index]) / definition.sections[index].length_m
	return 0.5 - 0.5 * cos(TAU * done)


func build_frames() -> void:
	_frames.clear()
	var center := Vector3(0, 0, MARGIN_M)
	for station in range(-MARGIN_M, definition.length_m + MARGIN_M + 1, STEP_M):
		var angles := Vector3(asin(grade(station)), heading(station), 0)
		var frame := Transform3D(Basis.from_euler(angles), center)
		_frames.append(frame)
		center -= frame.basis.z * STEP_M


func pose(distance_m: float, lateral_m: float) -> Transform3D:
	var sample := clampf((distance_m + MARGIN_M) / STEP_M, 0, _frames.size() - 1)
	var index := mini(floori(sample), _frames.size() - 2)
	var frame := _frames[index].interpolate_with(_frames[index + 1], sample - index)
	return frame.translated_local(Vector3.RIGHT * lateral_m)


# Project onto the nearest centreline segment. Only used for validation and recovery.
func project(point: Vector3) -> Vector2:
	var best := INF
	var result := Vector2.ZERO
	for index in range(_frames.size() - 1):
		var a := _frames[index]
		var b := _frames[index + 1]
		var nearest := Geometry3D.get_closest_point_to_segment(point, a.origin, b.origin)
		var error := point.distance_squared_to(nearest)
		if error < best:
			best = error
			var station := index * STEP_M - MARGIN_M + a.origin.distance_to(nearest)
			var lateral := (point - nearest).dot(pose(station, 0).basis.x)
			result = Vector2(station, lateral)
	return result


## Whether a wreck can leave the road at this place towards the given side.
func open_edge(distance_m: float, side: float) -> bool:
	if definition.open_side == 0 or signf(side) != definition.open_side:
		return false
	for tunnel in tunnels:
		if distance_m > tunnel.x - 20 and distance_m < tunnel.y + 20:
			return false
	var index := section_at(distance_m)
	if index < 0 or definition.sections[index].far_bank_m == 0.0:
		return true
	return definition.sections[index].gorge_m >= EDGE_DROP_M


## The tunnel that is closest to a station, or zero on a track without one.
func nearest_tunnel(distance_m: float) -> Vector2i:
	var best := Vector2i.ZERO
	var reach := INF
	for tunnel in tunnels:
		var gap := maxf(tunnel.x - distance_m, distance_m - tunnel.y)
		if gap < reach:
			reach = gap
			best = tunnel
	return best
