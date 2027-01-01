class_name InlandCourse
extends LitCourse
## A course away from the sea, in steady daylight. Sky, sun and style come from its scene.

const Skyline := preload("res://tracks/scenery/skyline.gd")

## How long the sun takes to climb from the horizon to where the scene puts it. Zero keeps
## the light of the scene all along.
@export var dawn_s := 0.0
@export var style: SceneryStyle

var terrain := RoadsideTerrain.new()
var planting := RoadsidePlanting.new()
var settlements := Settlements.new()
var waterfalls := Waterfalls.new()
## Only in the desert, otherwise null.
var life: CanyonLife
## Only on a track with a storm, otherwise null.
var storm: SnowStorm
# How far the morning has come, from 0 to 1, and the light the scene ends with.
var _day := -1.0
var _noon := {}


func build(finish_line := true) -> void:
	super(finish_line)
	detail_road()
	terrain.style = style
	add_child(terrain)
	terrain.build(road)
	add_child(planting)
	planting.build(road, terrain)
	add_child(settlements)
	settlements.build(road, terrain.style.town)
	add_child(waterfalls)
	waterfalls.build(road, terrain)
	if style.canyon_life:
		life = CanyonLife.new()
		add_child(life)
		life.build(road, terrain)
	if road.weather.has_storm():
		storm = SnowStorm.new()
		add_child(storm)
		storm.build(road, terrain)
		# The scene keeps its own light for the next race.
		$World.environment = $World.environment.duplicate(true)
	add_child(Skyline.build(road, style, terrain.material, [-1, 1]))


func rock_kind() -> String:
	return style.rocks


func rock_paint() -> Color:
	return style.rock_paint


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for part: Node in [terrain, planting, settlements, waterfalls]:
			discard(part)


func car_lighting() -> Dictionary:
	var lighting := super()
	if dawn_s > 0.0:
		lighting["dusk"] = _night(maxf(_day, 0.0))
	return lighting


## The colours of the first light. They fade into those of the scene.
func _rise(seconds: float) -> void:
	const STEPS := 600.0
	const SUN_DEG := -1.5
	const EMBER := Color(1.0, 0.42, 0.24)
	const SKY := {
		"zenith": Color(0.055, 0.085, 0.24),
		"horizon": Color(0.86, 0.42, 0.34),
		"glow": Color(1.0, 0.42, 0.20),
		"cloud_light": Color(1.0, 0.56, 0.42),
		"cloud_shade": Color(0.27, 0.21, 0.34),
	}
	# Small steps keep the shadows calm and the sky from being drawn anew every frame.
	var day := floorf(clampf(seconds / dawn_s, 0.0, 1.0) * STEPS) / STEPS
	if day == _day:
		return
	_day = day
	var sun: DirectionalLight3D = $Sun
	if _noon.is_empty():
		# The scene keeps its own light for the next race.
		$World.environment = $World.environment.duplicate(true)
	var air: Environment = $World.environment
	var look: ShaderMaterial = air.sky.sky_material
	if _noon.is_empty():
		_noon = {
			"pitch": sun.rotation_degrees.x,
			"energy": sun.light_energy,
			"color": sun.light_color,
			"ambient": air.ambient_light_energy,
			"shade": air.ambient_light_color,
			"fog": air.fog_light_color,
		}
		for key: String in SKY:
			_noon[key] = look.get_shader_parameter(key)
	sun.rotation_degrees.x = lerpf(SUN_DEG, _noon.pitch, pow(day, 0.85))
	sun.light_energy = _noon.energy * lerpf(0.42, 1.0, smoothstep(0.0, 0.55, day))
	sun.light_color = EMBER.lerp(_noon.color, smoothstep(0.0, 0.8, day))
	air.ambient_light_energy = _noon.ambient * lerpf(1.05, 1.0, smoothstep(0.0, 0.7, day))
	air.ambient_light_color = Color(0.66, 0.60, 0.82).lerp(_noon.shade, smoothstep(0.0, 0.7, day))
	air.fog_light_color = Color(0.46, 0.27, 0.32).lerp(_noon.fog, smoothstep(0.0, 0.8, day))
	for key: String in SKY:
		look.set_shader_parameter(
			key, (SKY[key] as Color).lerp(_noon[key], smoothstep(0.0, 0.85, day))
		)
	var night := _night(day)
	for part: Node in [terrain, planting, settlements, waterfalls]:
		part.set_dusk(night)


## What is left of the night, as the materials of the evening coast know it.
func _night(day: float) -> float:
	return 0.42 * (1.0 - smoothstep(0.0, 0.6, day))


func update_view(seconds: float, _player: Node3D, camera: Camera3D) -> void:
	route.light_tunnel(station_m)
	if dawn_s > 0.0:
		_rise(seconds)
	if life != null:
		life.fly(seconds, station_m)
	if storm != null:
		storm.blow(seconds, station_m, camera, $Sun, $World.environment)
		route.paving.set_shader_parameter("powder_clock", seconds)
