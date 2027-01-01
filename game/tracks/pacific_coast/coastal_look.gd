extends Node3D
## Evening at the sea: sky, sun, water and street lamps.

# The short course samples a full dusk in one drive.
const DUSK_START_S := 5.0
const DUSK_END_S := 22.0
const Headland := preload("res://tracks/pacific_coast/headland.gd")
const Dressing := preload("res://tracks/pacific_coast/art/roadside_kit/roadside_dressing.gd")
const Tunnel := preload("res://tracks/pacific_coast/coastal_tunnel.gd")
const StreetLamps := preload("res://tracks/pacific_coast/street_lamps.gd")
const Sailboat := preload("res://tracks/pacific_coast/art/coastal_details/sailboat.gd")
const Gulls := preload("res://tracks/pacific_coast/art/coastal_details/gulls.gd")

var dusk := -1.0
var _landscape: Node3D
var _lamps: Node3D
var _sailboat: MeshInstance3D
var _gulls: Node3D
var _paving: ShaderMaterial

@onready var environment: Environment = $World.environment
@onready var sky: ShaderMaterial = environment.sky.sky_material
@onready var sun: DirectionalLight3D = $Sun
@onready var ocean: MeshInstance3D = $Ocean
@onready var water: ShaderMaterial = $Ocean.mesh.material


func build(road: TrackQuery, paving: ShaderMaterial) -> void:
	_paving = paving
	_landscape = Headland.new()
	add_child(_landscape)
	_landscape.build(road.pose, road.definition)
	var dressing := Dressing.new()
	add_child(dressing)
	dressing.build(road.pose, _landscape.surface_height, paving)
	var tunnel := Tunnel.new()
	add_child(tunnel)
	tunnel.build(road, paving)
	_lamps = StreetLamps.new()
	add_child(_lamps)
	_lamps.build(road, road.pose)
	_gulls = Gulls.new()
	_gulls.transform = road.pose(213.0, -31.0)
	add_child(_gulls)
	_sailboat = Sailboat.new()
	var lookout := road.pose(200.0, -189.0)
	_sailboat.position = lookout.origin - lookout.basis.z * 200.0
	_sailboat.position.y = ocean.position.y
	_sailboat.rotation = Vector3(0.08, 0.44, 0.0)
	add_child(_sailboat)
	update_view(0.0)


func update_view(seconds: float) -> void:
	_lamps.set_time(seconds)
	water.set_shader_parameter("wave_time", seconds)
	_landscape.set_wave_time(seconds)
	_gulls.fly(seconds)
	var next_dusk := smoothstep(DUSK_START_S, DUSK_END_S, seconds)
	# Avoid invalidating the sky while the opening and final light hold steady.
	if next_dusk == dusk:
		return
	dusk = next_dusk
	_show_dusk()


func _show_dusk() -> void:
	# The disc can set, but direct light must never shine through the ground.
	var elevation := lerpf(0.2, -1.6, dusk)
	sun.light_energy = lerpf(0.86, 0.0, smoothstep(0.15, 0.85, dusk))
	environment.ambient_light_energy = lerpf(0.72, 0.51, dusk)
	environment.fog_light_color = Color(0.44, 0.44, 0.56).lerp(Color(0.25, 0.28, 0.42), dusk)
	sky.set_shader_parameter("elevation", sin(deg_to_rad(elevation)))
	sky.set_shader_parameter("dusk", dusk)
	water.set_shader_parameter("dusk", dusk)
	water.set_shader_parameter("sun_direction", sun.basis.z)
	_paving.set_shader_parameter("dusk", dusk)
	_lamps.set_dusk(dusk)
	_landscape.set_dusk(dusk)
	_sailboat.set_dusk(dusk)
