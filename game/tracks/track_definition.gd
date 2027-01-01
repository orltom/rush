class_name TrackDefinition
extends Resource

const STEP_M := 2
const RAIL_CLEARANCE_M := 1.2
# Two parts of the road that are not neighbours keep this distance, so hairpins fit but the
# road never meets itself.
const APART_M := 46.0
const CHECK_M := 20.0

@export var id: StringName
## Name shown to the player. Without one the id stands in.
@export var display_name := ""
@export var length_m: int
## A short course for tests and studies. The selection leaves it out.
@export var for_tests := false
@export var lane_width_m := 5.0
@export_range(2, 4) var lane_count := 4
@export var turn_radians := 0.0
@export var wavelength_m := 440.0
@export var peak_grade := 0.0
@export var tunnel := Vector2i.ZERO
@export var ceiling_m := 8.0
## The road as a list of stretches, for tracks longer than one wave. When there are any,
## they replace turn_radians, wavelength_m, peak_grade and tunnel.
@export var sections: Array[TrackSection] = []
## The world around the road: a scene with a CourseView at its root. Without one the
## track is shown as a plain road. It is a path, so only the world that is raced gets
## loaded. Two skies in memory at once also spoil the reflections in the paint.
@export_file("*.tscn") var landscape := ""
## The side with a drop instead of a wall: -1 left, 1 right, 0 for none. A wreck can
## leave the road there, outside the tunnel.
@export_range(-1, 1) var open_side := 0
## The soundtrack of this landscape, a loop. Without one the menu keeps what is playing.
@export var music: AudioStream


## The name to show for this track.
func title() -> String:
	return display_name if not display_name.is_empty() else String(id).capitalize()


## Every tunnel from start to finish, as first and last station.
func tunnels() -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	if sections.is_empty():
		if tunnel != Vector2i.ZERO:
			found.append(tunnel)
		return found
	var from := 0
	for section in sections:
		if section.tunnel:
			if not found.is_empty() and found[-1].y == from:
				found[-1].y = from + section.length_m
			else:
				found.append(Vector2i(from, from + section.length_m))
		from += section.length_m
	return found


func validation_error() -> String:
	if id.is_empty() or not String(id).is_valid_identifier():
		return "Invalid track id"
	if length_m < 40 or length_m % STEP_M != 0:
		return "Finish must lie on a road section"
	if not is_finite(lane_width_m) or lane_width_m < 4 or lane_width_m > 6:
		return "Unsafe lane or respawn width"
	if lane_count < 2 or lane_count > 4:
		return "Two to four lanes"
	var error := _geometry_error() if sections.is_empty() else _section_error()
	if error.is_empty() and music is AudioStreamOggVorbis and not music.loop:
		error = "Music must loop"
	return error


func _section_error() -> String:
	var total := 0
	for section in sections:
		var error := section.validation_error() if section else "Missing section"
		if not error.is_empty():
			return error
		total += section.length_m
	if total != length_m:
		return "Sections add up to %d m, not %d m" % [total, length_m]
	if _meets_itself():
		return "The road meets itself"
	for interval in tunnels():
		var error := _interval_error(interval)
		if not error.is_empty():
			return error
	return ""


## Walk along the road seen from above and look for an earlier part close by.
func _meets_itself() -> bool:
	var cells := {}
	var spot := Vector2.ZERO
	var heading := 0.0
	var walked := 0.0
	for section in sections:
		var steps := maxi(1, roundi(section.length_m / CHECK_M))
		var step_m := float(section.length_m) / steps
		for index in range(steps):
			var done := (index + 0.5) / steps
			var turned := done - sin(TAU * done) / TAU
			var way := heading + deg_to_rad(section.turn_deg) * turned
			spot += Vector2(sin(way), -cos(way)) * step_m
			walked += step_m
			var cell := Vector2i((spot / APART_M).floor())
			for x: int in [-1, 0, 1]:
				for y: int in [-1, 0, 1]:
					for other: Vector3 in cells.get(cell + Vector2i(x, y), []):
						# A bend brings the road close to itself, but not from far along it.
						if walked - other.z < APART_M * PI:
							continue
						if spot.distance_to(Vector2(other.x, other.y)) < APART_M:
							return true
			if not cells.has(cell):
				cells[cell] = []
			cells[cell].append(Vector3(spot.x, spot.y, walked))
		heading += deg_to_rad(section.turn_deg)
	return false


func _geometry_error() -> String:
	if not is_finite(wavelength_m) or wavelength_m < 80:
		return "Invalid curve period"
	if not is_finite(turn_radians) or absf(turn_radians) > 1.0:
		return "Road must progress towards the finish"
	if absf(turn_radians) * TAU / wavelength_m > 0.02:
		return "Bend too tight"
	if not is_finite(peak_grade) or absf(peak_grade) > 0.12:
		return "Invalid grade"
	return _tunnel_error()


func _tunnel_error() -> String:
	return "" if tunnel == Vector2i.ZERO else _interval_error(tunnel)


func _interval_error(interval: Vector2i) -> String:
	if not is_finite(ceiling_m) or ceiling_m < 7.5:
		return "Insufficient tunnel clearance"
	if interval.x < 10 or interval.y > length_m - 10 or interval.y - interval.x < 12:
		return "Invalid tunnel interval"
	if interval.x % STEP_M or interval.y % STEP_M:
		return "Portal must lie on a road section"
	return ""
