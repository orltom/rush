class_name TrackDefinition
extends Resource

const STEP_M := 2

@export var id: StringName
@export var length_m := 640
@export_range(2, 4) var lane_count := 4
@export var lane_width_m := 5.0
@export var turn_radians := 0.28
@export var wavelength_m := 640.0
@export var peak_grade := 0.035
@export var tunnel := Vector2i.ZERO
@export var ceiling_m := 8.0
@export var music: AudioStream


func validation_error() -> String:
	if not String(id).is_valid_identifier():
		return "Invalid track ID"
	if length_m < 40 or length_m % STEP_M != 0:
		return "Finish must lie on a road sample"
	if lane_count < 2 or lane_count > 4:
		return "Use two to four lanes"
	if not is_finite(lane_width_m) or lane_width_m < 4.0 or lane_width_m > 6.0:
		return "Invalid lane width"
	if not is_finite(wavelength_m) or wavelength_m < 40.0:
		return "Invalid wavelength"
	return _alignment_error()


func _alignment_error() -> String:
	if not is_finite(turn_radians) or absf(turn_radians) > 0.6:
		return "Invalid bend"
	if not is_finite(peak_grade) or absf(peak_grade) > 0.14:
		return "Invalid grade"
	if tunnel != Vector2i.ZERO:
		if tunnel.x <= 0 or tunnel.y <= tunnel.x or tunnel.y >= length_m:
			return "Tunnel must lie within the road"
		if tunnel.x % STEP_M != 0 or tunnel.y % STEP_M != 0 or ceiling_m < 4.0:
			return "Invalid tunnel dimensions"
	return ""
