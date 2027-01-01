extends LitCourse
## Evening at the sea, shared by every course on this coast: sky, sun, water, and street
## lamps. A course adds its own land.

const DUSK_START_S := 60.0
const DUSK_END_S := 330.0

var lamps := preload("res://tracks/pacific_coast/street_lamps.gd").new()
var _last_dusk := -1.0

@onready var environment: Environment = $World.environment
@onready var sky: ShaderMaterial = environment.sky.sky_material
@onready var sun: DirectionalLight3D = $Sun
@onready var ocean: MeshInstance3D = $Ocean
@onready var water: ShaderMaterial = $Ocean.mesh.material


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		discard(lamps)


func car_lighting() -> Dictionary:
	var lighting := super()
	(
		lighting
		. merge(
			{
				"dusk": maxf(_last_dusk, 0.0),
				"street_lamps": Vector3(lamps.PITCH_M, lamps.HEIGHT_M, lamps.head_lateral),
				"street_span": lamps.span,
				"street_strike": Vector2(lamps.FIRST_STRIKE_S, lamps.STRIKE_STEP_S),
				"portal_gap": float(lamps.PORTAL_GAP_M),
				"lamp_clock": lamps.clock,
			}
		)
	)
	return lighting


func _set_dusk(seconds: float) -> void:
	lamps.set_time(seconds)
	var dusk := smoothstep(DUSK_START_S, DUSK_END_S, seconds)
	# Avoid invalidating the sky while the opening and final light hold steady.
	if dusk == _last_dusk:
		return
	_last_dusk = dusk
	_show_dusk(dusk)


func _show_dusk(dusk: float) -> void:
	# The disc can set, but direct light must never shine through the ground.
	var elevation := lerpf(0.2, -1.6, dusk)
	sun.light_energy = lerpf(0.86, 0.0, smoothstep(0.15, 0.85, dusk))
	environment.ambient_light_energy = lerpf(0.72, 0.51, dusk)
	environment.fog_light_color = Color(0.44, 0.44, 0.56).lerp(Color(0.25, 0.28, 0.42), dusk)
	sky.set_shader_parameter("elevation", sin(deg_to_rad(elevation)))
	sky.set_shader_parameter("dusk", dusk)
	water.set_shader_parameter("dusk", dusk)
	water.set_shader_parameter("sun_direction", sun.basis.z)
	lamps.set_dusk(dusk)


func update_view(seconds: float, player: Node3D, camera: Camera3D) -> void:
	_set_dusk(seconds)
	water.set_shader_parameter("wave_time", seconds)
	# Keep the far edge level in view. Waves still sample world coordinates.
	var eye := camera.global_position
	ocean.global_transform = Transform3D(
		player.global_basis, Vector3(eye.x, ocean.position.y, eye.z)
	)
