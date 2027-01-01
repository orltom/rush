class_name TestCourse
extends TrackQuery


func _init() -> void:
	var track := TrackDefinition.new()
	track.id = &"handling"
	track.length_m = 640
	super(track)


func heading(distance_m: float) -> float:
	return -clampf(distance_m - 180, 0, 120) / 180 + clampf(distance_m - 320, 0, 80) / 95


func curvature(distance_m: float) -> float:
	if distance_m >= 180 and distance_m < 300:
		return 1.0 / 180.0
	if distance_m >= 320 and distance_m < 400:
		return -1.0 / 95.0
	return 0.0


func grade(distance_m: float) -> float:
	if distance_m >= 410 and distance_m < 610:
		return 0.09 * sin(TAU * (distance_m - 410) / 200)
	return 0.0
