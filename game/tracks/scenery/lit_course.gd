class_name LitCourse
extends CourseView
## A course with weathered asphalt, rails that break and light that the cars reflect.

## Rail damage on show: station, side and whether the rail is torn open.
var rail_breaks := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _next_break := 0


func break_rail(distance_m: float, side: float, is_torn: bool) -> void:
	# The road surface shows the last few hits. Older damage is mended.
	rail_breaks[_next_break] = Vector3(distance_m, signf(side), 1.0 if is_torn else 0.0)
	_next_break = (_next_break + 1) % rail_breaks.size()
	route.paving.set_shader_parameter("rail_breaks", rail_breaks)


func mend_rails() -> void:
	rail_breaks.fill(Vector3.ZERO)
	_next_break = 0
	route.paving.set_shader_parameter("rail_breaks", rail_breaks)


func car_lighting() -> Dictionary:
	return {
		"sun_direction": $Sun.basis.z,
		"tunnel": Vector2(road.nearest_tunnel(station_m)),
		# Spacing along the road, height and lateral position of each row of lamps.
		"tunnel_lamps": Vector3(8.0, road.definition.ceiling_m - 1.76, road.half_width_m * 0.645),
	}


## The scanned asphalt covers the whole road, not only a study.
func detail_road() -> void:
	const Dressing := preload("res://tracks/pacific_coast/art/roadside_kit/roadside_dressing.gd")
	route.paving.set_shader_parameter("study", Vector2(0, road.length_m))
	route.paving.set_shader_parameter("road_detail", Dressing.ROAD_DETAIL)
	route.paving.set_shader_parameter("asphalt_scan", Dressing.ASPHALT)
