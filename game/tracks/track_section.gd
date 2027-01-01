class_name TrackSection
extends Resource
## One stretch of road. Bend and climb start and end at zero, so any two stretches fit
## together without a kink. The tightest and steepest point is in the middle.

## The place this stretch belongs to, for the people who edit the track.
@export var title := ""
## An even number of metres, because the road is built in steps of two.
@export var length_m := 100
## Change of direction over the stretch in degrees. Positive turns right.
@export var turn_deg := 0.0
## Height gained over the stretch. Negative goes downhill.
@export var rise_m := 0.0
@export var tunnel := false
## How high the ground rises on the landward side. Scenery only.
@export var bank_m := 28.0
## The other side, on courses that have a valley there instead of the sea: how high the
## ground rises beyond it, and how deep it falls first. Scenery only, but where it falls
## a wreck can leave the road.
@export var far_bank_m := 0.0
@export var gorge_m := 0.0
## How much the ground beside the road is a sheer wall, from 0 for a slope to 1 for a slot
## canyon. Scenery only.
@export_range(0.0, 1.0) var wall := 0.0
## Snow and wind, from 0 for fair weather to 1 for a blizzard. The gusts push every car.
@export_range(0.0, 1.0) var storm := 0.0
## Waves in the road: height from trough to crest, and the length of one wave. Over a crest
## at speed the car gets light or takes off.
@export var wave_m := 0.0
@export var wave_pitch_m := 70.0
## Grip of the surface compared to dry asphalt. Ice has less, for every car alike.
@export_range(0.3, 1.0) var grip := 1.0
## Length of a hole in the middle of the stretch. A ramp leads up to it, and whoever is too
## slow falls in.
@export var gap_m := 0
## Rocks come down in the middle of the stretch when the race gets there.
@export var rockfall := false
## A waterfall crosses the road in the middle of the stretch.
@export var waterfall := false
## One lane more or less than the track has, on the right. The road opens and closes over
## the ends of the stretch. Neighbours with the same value join.
@export_range(-1, 1) var lanes := 0
## A lane of its own on the right leads through a petrol station, behind an island.
@export var rest_stop := false
## What stands there: a village, a harbour or a bridge. Empty for open country.
@export_enum("village", "harbour", "bridge", "camp") var place: String = ""
## Level ground beside the road before the land rises or falls.
@export var shelf_m := 0.0


## Curvature at the tightest point.
func peak_curvature() -> float:
	return 2.0 * deg_to_rad(turn_deg) / length_m


## Grade at the steepest point.
func peak_grade() -> float:
	return 2.0 * rise_m / length_m


func validation_error() -> String:
	var error := _surface_error()
	if error.is_empty():
		error = _width_error()
	if not error.is_empty():
		return error
	if length_m < 40 or length_m % 2 != 0:
		return "Invalid section length"
	if not is_finite(turn_deg) or absf(peak_curvature()) > 0.034:
		return "Bend too tight"
	if not is_finite(rise_m) or absf(peak_grade()) > 0.14:
		return "Invalid grade"
	return ""


func _surface_error() -> String:
	if wave_m < 0.0 or wave_pitch_m < 30.0 or PI * wave_m / wave_pitch_m > 0.07:
		return "Waves too steep"
	if grip < 0.3 or grip > 1.0:
		return "Invalid grip"
	if gap_m != 0 and (gap_m < 8 or gap_m > 40 or gap_m % 2 != 0 or length_m < gap_m + 160):
		return "Invalid gap"
	if gap_m != 0 and (turn_deg != 0.0 or rise_m != 0.0 or wave_m != 0.0 or tunnel):
		return "A gap needs a straight and level road"
	return ""


func _width_error() -> String:
	if absi(lanes) > 1 or (lanes != 0 or rest_stop) and (tunnel or gap_m != 0 or place != ""):
		return "Only an open road changes its width"
	if rest_stop and (lanes != 0 or length_m < 400 or absf(turn_deg) > 30.0):
		return "A rest stop needs a long and nearly straight stretch"
	if lanes != 0 and (rockfall or waterfall):
		return "Rocks and water need the whole road"
	return ""
