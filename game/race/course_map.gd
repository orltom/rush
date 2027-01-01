class_name CourseMap
extends Control
## A sketch of the road ahead, turned so the car always drives up. A red dot warns of
## falling rocks, a pale blue one stands for a waterfall. Tight bends glow, tunnels
## are hollow, a blue way beside the road leads past the pumps of a rest stop, a hole in the
## road is a red break, towns have blocks beside the road and rivals are dots. The slim bar
## on the left is the whole course.

const AHEAD_M := 1300.0
const BEHIND_M := 110.0
const STEP_M := 20
# Curvature at which a bend counts as gentle and as tight.
const GENTLE := 0.002
const TIGHT := 0.0085
const ROAD := Color("eef1f4")
const EDGE := Color(0.02, 0.03, 0.05, 0.9)
const WARN := Color("ffb21e")
const HOT := Color("ff4a2e")
const STOP := Color("4fa3ff")
const OWN := Color("ffd23c")
const BAR_X := 24.0

var plate: StyleBox
var _road: TrackQuery
var _spans: Array[Dictionary] = []
# Centre line on flat ground, one point every STEP_M from the start.
var _line := PackedVector2Array()
var _at_m := 0.0
var _rivals := PackedVector2Array()


func show_road(road: TrackQuery) -> void:
	_road = road
	_spans = Settlements.spans(road.definition)
	_line.clear()
	for station in range(0, int(road.length_m + AHEAD_M) + STEP_M, STEP_M):
		_line.append(_flat(station, 0.0))


## `rivals` holds station and lateral offset of every other racer.
func follow(distance_m: float, rivals: PackedVector2Array) -> void:
	if _road == null:
		return
	_at_m = clampf(distance_m, 0.0, _road.length_m)
	_rivals = rivals
	queue_redraw()


## The colour a stretch of road gets for its bend.
static func bend_color(curvature: float) -> Color:
	var bend := inverse_lerp(GENTLE, TIGHT, absf(curvature))
	if bend <= 0.0:
		return ROAD
	return ROAD.lerp(WARN, minf(bend * 2.0, 1.0)).lerp(HOT, clampf(bend * 2.0 - 1.0, 0.0, 1.0))


func _flat(station: float, lateral: float) -> Vector2:
	var spot := _road.pose(station, lateral).origin
	return Vector2(spot.x, spot.z)


func _draw() -> void:
	if _road == null:
		return
	if plate:
		draw_style_box(plate, Rect2(Vector2.ZERO, size))
	_draw_course()
	var scale_px := (size.y - 34.0) / (AHEAD_M + BEHIND_M)
	var own := Vector2((size.x + BAR_X) * 0.5, size.y - 20.0 - BEHIND_M * scale_px)
	var ahead := _flat(_at_m + 30.0, 0.0) - _flat(_at_m, 0.0)
	var turn := -PI * 0.5 - ahead.angle()
	draw_set_transform(own, turn, Vector2.ONE)
	var centre := _flat(_at_m, 0.0)
	var first := maxi(0, int((_at_m - BEHIND_M) / STEP_M))
	var last := mini(_line.size() - 1, int((_at_m + AHEAD_M) / STEP_M))
	var points := PackedVector2Array()
	for index in range(first, last + 1):
		points.append((_line[index] - centre) * scale_px)
	if points.size() < 2:
		return
	_draw_places(points, first)
	draw_polyline(points, EDGE, 13.0, true)
	for index in range(points.size() - 1):
		var station := (first + index + 0.5) * STEP_M
		var color := bend_color(_road.curvature(station))
		if station > _road.length_m:
			color = Color(ROAD, 0.25)
		draw_line(points[index], points[index + 1], color, 6.0, true)
		if _road.over_gap(station) or _road.over_gap(station + STEP_M * 0.4):
			draw_line(points[index], points[index + 1], EDGE, 13.0, true)
			draw_line(points[index], points[index + 1], HOT, 3.0, true)
		if _inside_tunnel(station):
			draw_line(points[index], points[index + 1], EDGE, 2.6, true)
	var finish := (int(_road.length_m / STEP_M)) - first
	if finish > 0 and finish < points.size():
		var across := (points[finish] - points[finish - 1]).orthogonal().normalized() * 13.0
		draw_line(points[finish] - across, points[finish] + across, OWN, 4.0, true)
	for place in _road.rockfalls:
		if place > _at_m and place < _at_m + AHEAD_M:
			var spot := (_flat(place, 0.0) - centre) * scale_px
			draw_circle(spot, 8.5, EDGE)
			draw_circle(spot, 6.5, HOT)
	for place in _road.waterfalls:
		if place > _at_m and place < _at_m + AHEAD_M:
			var spot := (_flat(place, 0.0) - centre) * scale_px
			draw_circle(spot, 8.5, EDGE)
			draw_circle(spot, 6.5, Color("8fd3ff"))
	for stop in _road.rest_stops:
		var middle := (stop.x + stop.y) * 0.5
		if stop.y > _at_m and middle < _at_m + AHEAD_M:
			# A second line beside the road shows the way past the pumps.
			var way := PackedVector2Array()
			for index in range(9):
				var share := index / 8.0
				var station := lerpf(
					stop.x - TrackQuery.TAPER_M, stop.y + TrackQuery.TAPER_M, share
				)
				var out := 34.0 * smoothstep(0.0, 0.3, minf(share, 1.0 - share))
				way.append((_flat(station, out) - centre) * scale_px)
			draw_polyline(way, EDGE, 7.0, true)
			draw_polyline(way, STOP, 4.0, true)
	for rival in _rivals:
		if rival.x > _at_m - BEHIND_M and rival.x < _at_m + AHEAD_M:
			var spot := (_flat(rival.x, rival.y) - centre) * scale_px
			draw_circle(spot, 6.0, EDGE)
			draw_circle(spot, 4.2, Color("58b8ff"))
	draw_set_transform(own, 0.0, Vector2.ONE)
	draw_colored_polygon([Vector2(0, -13), Vector2(10, 11), Vector2(-10, 11)], EDGE)
	draw_colored_polygon([Vector2(0, -9), Vector2(6.5, 8), Vector2(-6.5, 8)], OWN)
	draw_set_transform(Vector2.ZERO)


## The whole course as a bar: towns, tunnels, the start at the bottom and the own place.
func _draw_course() -> void:
	var foot := size.y - 20.0
	var tall := size.y - 40.0
	draw_line(Vector2(BAR_X, foot), Vector2(BAR_X, foot - tall), Color(ROAD, 0.28), 4.0)
	for span in _spans:
		var from := foot - tall * float(span.from) / _road.length_m
		var to := foot - tall * float(span.to) / _road.length_m
		draw_line(Vector2(BAR_X, from), Vector2(BAR_X, to), Color(ROAD, 0.75), 8.0)
	for tunnel in _road.tunnels:
		var from := foot - tall * tunnel.x / _road.length_m
		var to := foot - tall * tunnel.y / _road.length_m
		draw_line(Vector2(BAR_X, from), Vector2(BAR_X, to), EDGE, 4.0)
	for rival in _rivals:
		var share := clampf(rival.x / _road.length_m, 0.0, 1.0)
		draw_circle(Vector2(BAR_X, foot - tall * share), 3.4, Color("58b8ff"))
	var here := Vector2(BAR_X, foot - tall * _at_m / _road.length_m)
	draw_circle(here, 7.0, EDGE)
	draw_circle(here, 5.0, OWN)


## Small blocks on both sides stand for a town. A harbour has them on the land side only,
## and a bridge shows its rails.
func _draw_places(points: PackedVector2Array, first: int) -> void:
	for index in range(points.size() - 1):
		var station := (first + index) * STEP_M
		for span in _spans:
			if station < span.from or station >= span.to:
				continue
			var along := (points[index + 1] - points[index]).normalized()
			var across := Vector2(-along.y, along.x)
			var middle := points[index].lerp(points[index + 1], 0.5)
			for side: float in [-1.0, 1.0]:
				if span.place == "camp" or span.place == "harbour" and side < 0.0:
					continue
				if span.place == "bridge":
					var rail := middle + across * side * 8.5
					draw_line(rail - along * 2.0, rail + along * 2.0, Color(ROAD, 0.6), 2.0, true)
				elif index % 3 != 2:
					var block := middle + across * side * 14.0
					draw_line(block - along * 2.0, block + along * 2.0, Color(ROAD, 0.45), 8.0)


func _inside_tunnel(station: float) -> bool:
	for tunnel in _road.tunnels:
		if station > tunnel.x and station < tunnel.y:
			return true
	return false
