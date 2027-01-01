class_name TrackWeather
extends RefCounted
## Snow and wind along a track. Both follow from place and time alone, so they are the same
## for every car.

# A storm comes up over this length, and its strongest gust pushes a car this hard.
const BLEND_M := 140.0
const WIND_MPS2 := 1.5

var _ends := PackedFloat32Array()
var _storms := PackedFloat32Array()
var _tunnels: Array[Vector2i] = []


func _init(track: TrackDefinition, tunnels: Array[Vector2i]) -> void:
	_tunnels = tunnels
	if not track.sections.any(func(section: TrackSection) -> bool: return section.storm > 0.0):
		return
	var end := 0.0
	for section in track.sections:
		end += section.length_m
		_ends.append(end)
		_storms.append(section.storm)


func has_storm() -> bool:
	return not _storms.is_empty()


## Strength of the snowstorm at a place, from 0 to 1.
func storm(distance_m: float) -> float:
	if _storms.is_empty():
		return 0.0
	var sum := 0.0
	for step in range(-2, 3):
		var index := _ends.bsearch(distance_m + step * BLEND_M * 0.5, false)
		sum += _storms[clampi(index, 0, _storms.size() - 1)]
	return sum / 5.0


## Sideways push of the wind in m/s2, positive to the right. A tunnel keeps it out.
func wind(distance_m: float, time_s: float) -> float:
	var force := storm(distance_m)
	if force == 0.0:
		return 0.0
	for tunnel in _tunnels:
		if distance_m > tunnel.x and distance_m < tunnel.y:
			return 0.0
	var gust := sin(time_s * 0.9 + distance_m * 0.004) + 0.6 * sin(time_s * 2.3 + 1.7)
	return WIND_MPS2 * force * clampf(0.35 + 0.65 * gust, -0.6, 1.0)
