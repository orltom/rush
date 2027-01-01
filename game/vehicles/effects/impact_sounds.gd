class_name ImpactSounds
extends Node3D
## Every contact gets a sound that fits what happened: what was hit, from which side, how
## hard and by how heavy a car. Several takes per kind, never the same one twice in a row.

const BUS := &"Impacts"
const VOICES := 10
const TAKES := {
	&"touch": 3,
	&"swipe": 3,
	&"ram": 3,
	&"graze": 3,
	&"rail": 3,
	&"wreck_car": 3,
	&"wreck_rail": 3,
	&"wreck_edge": 2,
}
## Below this closing speed nothing is heard.
const FAINT_MPS := 0.4
const TOUCH_MPS := 3.0
const GRAZE_MPS := 4.5
## Cars that stay in touch rub on instead of starting a new blow every tick.
const REPEAT_S := 0.28
## One contact is reported by both cars. Within this distance it is heard once.
const SAME_M := 6.0

## Kinds played since the start, latest last. For tests.
var played: Array[StringName] = []
var _streams := {}
var _last_take := {}
var _voices: Array[AudioStreamPlayer3D] = []
var _next := 0
## Per car: when it was last heard and how hard that was.
var _heard := {}
var _recent: Array[Dictionary] = []
var _now := 0.0


func _init() -> void:
	for kind: StringName in TAKES:
		var takes: Array[AudioStream] = []
		for take in range(TAKES[kind]):
			takes.append(load("res://vehicles/sounds/impacts/%s_%d.wav" % [kind, take + 1]))
		_streams[kind] = takes
	for index in range(VOICES):
		var voice := AudioStreamPlayer3D.new()
		voice.bus = BUS
		voice.unit_size = 14.0
		voice.max_distance = 140.0
		voice.attenuation_filter_cutoff_hz = 20500.0
		add_child(voice)
		_voices.append(voice)


func clear() -> void:
	_heard.clear()
	_recent.clear()
	for voice in _voices:
		voice.stop()


func advance(dt: float) -> void:
	_now += dt
	_recent.clear()


## What happened to this car in this tick. `wrecked` is true in the tick of a crash.
static func kind_of(car: VehicleController, road: TrackQuery, wrecked: bool) -> StringName:
	var reach := road.rail_at(car.distance_m, car.offset_m) - VehicleController.NOSE_REACH_M - 0.1
	var at_rail := absf(car.offset_m) >= reach and car.hit_at.y == 0.0
	at_rail = at_rail and car.hit_at.x * car.offset_m > 0.0
	if wrecked:
		if car.wreck_over:
			return &"wreck_edge"
		return &"wreck_rail" if at_rail else &"wreck_car"
	if at_rail:
		return &"graze" if car.hit_mps < GRAZE_MPS else &"rail"
	if car.hit_mps < TOUCH_MPS:
		return &"touch"
	var side := absf(car.hit_at.x) >= VehicleController.CAR_WIDTH * 0.5 - 0.01
	return &"swipe" if side else &"ram"


## Loudness from 0 to 1. Weight counts as well as speed.
static func strength_of(car: VehicleController) -> float:
	var energy := car.hit_mps * sqrt(car.profile.mass_kg / 1440.0)
	return clampf(sqrt(energy / VehicleController.WRECK_MPS), 0.0, 1.0)


func hit(car: VehicleController, road: TrackQuery, place: Vector3, wrecked: bool) -> void:
	if car.hit_mps < FAINT_MPS:
		return
	var last: Dictionary = _heard.get(car, {"at": -INF, "mps": 0.0})
	if not wrecked and _now - last.at < REPEAT_S and car.hit_mps < last.mps * 1.6 + 1.0:
		return
	_heard[car] = {"at": _now, "mps": car.hit_mps}
	var kind := kind_of(car, road, wrecked)
	for other in _recent:
		if other.kind == kind and other.place.distance_to(place) < SAME_M:
			return
	_recent.append({"kind": kind, "place": place})
	_play(kind, place, strength_of(car), car.profile.mass_kg)


## Something heavy hits the road.
func thud(place: Vector3, strength: float) -> void:
	_play(&"wreck_edge", place, clampf(strength * 0.6, 0.2, 0.8), 2600.0)


## A car comes down on its wheels. The blow is dull, whatever the car is made of.
func land(car: VehicleController, place: Vector3) -> void:
	_play(&"ram", place, clampf(car.landing_mps / 9.0, 0.1, 0.9), car.profile.mass_kg * 1.8)


func _play(kind: StringName, place: Vector3, strength: float, mass_kg: float) -> void:
	var takes: Array[AudioStream] = _streams[kind]
	var take := randi_range(0, takes.size() - 1)
	if take == _last_take.get(kind, -1):
		take = (take + 1) % takes.size()
	_last_take[kind] = take
	var voice := _free_voice()
	voice.stream = takes[take]
	voice.position = place
	voice.volume_db = lerpf(-20.0, 2.0, strength)
	# Harder blows and heavier cars sound deeper.
	var weight := pow(1440.0 / mass_kg, 0.6)
	voice.pitch_scale = lerpf(1.18, 0.92, strength) * weight * randf_range(0.95, 1.05)
	voice.play()
	played.append(kind)
	if played.size() > 32:
		played.pop_front()


## A free voice, or the oldest one when all are busy.
func _free_voice() -> AudioStreamPlayer3D:
	for step in range(VOICES):
		var index := (_next + step) % VOICES
		if not _voices[index].playing:
			_next = (index + 1) % VOICES
			return _voices[index]
	var oldest := _voices[_next]
	_next = (_next + 1) % VOICES
	return oldest
