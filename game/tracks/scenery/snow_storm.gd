class_name SnowStorm
extends Node3D
## Bad weather on a pass: snow that streams past, walls of snow beside the road, grey light
## and a howling wind. It follows from the `storm` of the sections.

const FALL := preload("res://tracks/scenery/snowfall.gdshader")
const BANK := preload("res://tracks/scenery/snow_bank.gdshader")
const HOWL := preload("res://tracks/scenery/storm_wind.ogg")
const FLAKES := 6500
const BOX := Vector3(46, 20, 46)
const STEP_M := 4
const PIECE_M := 240
const POLE_M := 32
const WIND := Vector3(13.0, -2.6, 5.0)
const EXPOSURE_S := 0.011
# Light in the middle of the storm.
const SKY := {
	"zenith": Color(0.47, 0.53, 0.61),
	"horizon": Color(0.70, 0.75, 0.81),
	"glow": Color(0.30, 0.31, 0.33),
	"cloud_light": Color(0.78, 0.82, 0.87),
	"cloud_shade": Color(0.50, 0.56, 0.64),
}
const FOG := Color(0.70, 0.75, 0.82)
const FOG_DENSITY := 0.0105
const STEPS := 60.0

## How strong the storm is where the camera is, from 0 to 1. A tunnel keeps it out.
var force := 0.0
var _road: TrackQuery
var _terrain: RoadsideTerrain
var _flakes := MultiMeshInstance3D.new()
var _snow := ShaderMaterial.new()
var _bank := ShaderMaterial.new()
var _voice := AudioStreamPlayer.new()
var _noise := FastNoiseLite.new()
var _last_eye := Vector3.ZERO
var _last_s := -1.0
var _drift := Vector3.ZERO
var _shown := -1.0
var _fair := {}


func build(road: TrackQuery, terrain: RoadsideTerrain) -> void:
	_road = road
	_terrain = terrain
	_noise.seed = 55
	_noise.frequency = 0.05
	_snow.shader = FALL
	_scatter()
	_bank.shader = BANK
	_bank.set_shader_parameter("sheet_color", load(RoadsideTerrain.SHEETS % "diff"))
	_bank.set_shader_parameter("sheet_normal", load(RoadsideTerrain.SHEETS % "normal"))
	_bank.set_shader_parameter("haze_tint", Vector3(FOG.r, FOG.g, FOG.b))
	for from in range(0, int(road.length_m), PIECE_M):
		if _has_snow(from, from + PIECE_M):
			_plough(from, from + PIECE_M)
	_voice.stream = HOWL
	_voice.bus = CarSounds.BUS
	_voice.volume_db = -60.0
	add_child(_voice)


func _has_snow(from: int, to: int) -> bool:
	for station in range(from, to + 1, 40):
		if _road.weather.storm(station) > 0.05:
			return true
	return false


## Every flake gets its seat in the box. The shader does the rest.
func _scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = QuadMesh.new()
	batch.instance_count = FLAKES
	for index in range(FLAKES):
		batch.set_instance_transform(index, Transform3D.IDENTITY)
		var seat := Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		batch.set_instance_custom_data(index, seat)
	batch.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	_flakes.name = "Snowfall"
	_flakes.multimesh = batch
	_flakes.material_override = _snow
	_flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flakes.visible = false
	add_child(_flakes)


## Walls of snow on both sides, with marker poles in them.
func _plough(from: int, to: int) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var poles: Array[Transform3D] = []
	var width := 7
	var first := 0
	for side: int in [-1, 1]:
		for station in range(from, to + 1, STEP_M):
			var deep := _depth(station)
			var frame := _road.pose(station, 0.0)
			var right := Vector3(frame.basis.x.x, 0, frame.basis.x.z).normalized() * side
			var edge := _terrain.edge_at(station, side) + 0.25
			var rough := _noise.get_noise_2d(station * 1.9, side * 70.0)
			var high := deep * (1.9 + 0.9 * _noise.get_noise_2d(station * 0.5, side * 20.0))
			high = maxf(high + 0.35 * rough * deep, 0.0)
			for spot: Vector2 in [
				Vector2(0.0, -0.9),
				Vector2(0.10 + 0.10 * rough, 0.35),
				Vector2(0.28 + 0.2 * rough, 0.78),
				Vector2(0.60 + 0.2 * rough, 0.98),
				Vector2(1.5, 1.04),
				Vector2(3.2, 0.80),
				Vector2(6.0, -0.35)
			]:
				var up := spot.y * high if spot.y > 0.0 else spot.y * 1.2
				surface.set_uv(Vector2(0, maxf(spot.y, 0.0)))
				surface.add_vertex(frame.origin + right * (edge + spot.x) + Vector3.UP * (up - 0.1))
			if station > from:
				var here := first + (station - from) / STEP_M * width
				for column in range(1, width):
					var a := here + column
					var b := a - width
					var order := [b - 1, a - 1, a, b - 1, a, b]
					if side < 0:
						order.reverse()
					for index: int in order:
						surface.add_index(index)
			if station % POLE_M == 0 and deep > 0.3:
				var foot := frame.origin + right * (edge + 0.9)
				poles.append(Transform3D(Basis(Vector3.BACK, 0.05 * side), foot + Vector3.UP * 1.9))
		first += ((to - from) / STEP_M + 1) * width
	surface.generate_normals()
	var part := MeshInstance3D.new()
	part.name = "SnowBank%d" % from
	part.mesh = surface.commit()
	part.material_override = _bank
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end = 900.0
	add_child(part)
	_add_poles(poles, from)


## None where a wall of the land, a tunnel or open water below a bridge is beside the road.
func _depth(station: float) -> float:
	var deep := (
		smoothstep(0.05, 0.75, _road.weather.storm(station))
		* (1.0 - _terrain.bridge_share(station))
	)
	for tunnel in _road.tunnels:
		var out := maxf(tunnel.x - station, station - tunnel.y)
		deep *= smoothstep(-2.0, 26.0, out)
	return deep


func _add_poles(poles: Array[Transform3D], from: int) -> void:
	if poles.is_empty():
		return
	for band in range(4):
		var stick := CylinderMesh.new()
		stick.top_radius = 0.045
		stick.bottom_radius = 0.045
		stick.height = 0.85
		stick.radial_segments = 8
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = stick
		batch.instance_count = poles.size()
		for index in range(poles.size()):
			batch.set_instance_transform(
				index, poles[index].translated_local(Vector3.UP * (band * 0.85 - 0.9))
			)
		var look := StandardMaterial3D.new()
		look.albedo_color = Color("d8541c") if band % 2 == 1 else Color("20201f")
		look.roughness = 0.6
		var part := MultiMeshInstance3D.new()
		part.name = "Poles%d_%d" % [from, band]
		part.multimesh = batch
		part.material_override = look
		part.visibility_range_end = 420.0
		add_child(part)


## Move the snow, and turn the weather of the scene to what the place asks for.
func blow(
	seconds: float, station_m: float, camera: Camera3D, sun: DirectionalLight3D, air: Environment
) -> void:
	var tunnel := _road.nearest_tunnel(station_m)
	var inside := minf(station_m - tunnel.x, tunnel.y - station_m)
	var weather := _road.weather.storm(station_m)
	force = weather * (1.0 - smoothstep(-4.0, 12.0, inside))
	_voice.volume_db = linear_to_db(clampf(force, 0.0, 1.0) * 0.55 + 0.0001)
	if force > 0.02 and is_inside_tree() and not _voice.playing:
		_voice.play()
	elif force <= 0.02 and _voice.playing:
		_voice.stop()
	_flakes.visible = force > 0.02
	var dt := clampf(seconds - _last_s, 0.0, 0.1) if _last_s >= 0.0 else 0.0
	_last_s = seconds
	if _flakes.visible and camera.is_inside_tree():
		var eye := camera.global_position
		var gust := 0.75 + 0.35 * sin(seconds * 0.9) + 0.2 * sin(seconds * 2.3 + 1.7)
		var wind := Vector3(WIND.x * gust, WIND.y, WIND.z * gust)
		# Kept small, so the numbers stay exact through a whole race.
		_drift += wind * dt
		var pace := (eye - _last_eye) / dt if dt > 0.0 else Vector3.ZERO
		if pace.length() < 120.0:
			_snow.set_shader_parameter("streak", (wind - pace) * EXPOSURE_S)
		_last_eye = eye
		_snow.set_shader_parameter("eye", eye)
		_snow.set_shader_parameter("drift", _drift)
		_snow.set_shader_parameter("density", force)
	_bank.set_shader_parameter("clock", seconds)
	_bank.set_shader_parameter("storm", force)
	_cloud_over(weather, sun, air)


## The sun goes behind the clouds and the far side of the valley disappears.
func _cloud_over(weather: float, sun: DirectionalLight3D, air: Environment) -> void:
	var step := roundf(weather * STEPS) / STEPS
	if step == _shown:
		return
	_shown = step
	var look: ShaderMaterial = air.sky.sky_material
	if _fair.is_empty():
		_fair = {
			"energy": sun.light_energy,
			"ambient": air.ambient_light_energy,
			"fog": air.fog_light_color,
			"density": air.fog_density,
			"cover": look.get_shader_parameter("cover"),
			"affect": air.fog_sky_affect,
		}
		for key: String in SKY:
			var tint: Variant = look.get_shader_parameter(key)
			if tint == null:
				tint = RenderingServer.shader_get_parameter_default(look.shader.get_rid(), key)
			_fair[key] = tint if tint is Color else SKY[key]
	sun.light_energy = lerpf(_fair.energy, 0.22, step)
	air.ambient_light_energy = lerpf(_fair.ambient, 0.95, step)
	air.fog_light_color = (_fair.fog as Color).lerp(FOG, step)
	air.fog_density = lerpf(_fair.density, FOG_DENSITY, step * step)
	air.fog_sky_affect = lerpf(_fair.affect, 0.85, step)
	look.set_shader_parameter("cover", lerpf(_fair.cover, 1.25, step))
	for key: String in SKY:
		look.set_shader_parameter(key, (_fair[key] as Color).lerp(SKY[key], step))
