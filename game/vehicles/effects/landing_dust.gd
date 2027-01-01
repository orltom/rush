class_name LandingDust
extends MeshInstance3D
## Dust that bursts out from under a car when it comes down after a jump.

const LIFETIME := 1.25
const PUFFS := 22
const CORNERS := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]

var _puffs: Array[Dictionary] = []
var _cloud := ImmediateMesh.new()
var _now := 0.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	mesh = _cloud
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 8.0
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://vehicles/effects/tyre_smoke.gdshader")
	surface.set_shader_parameter("spread", 2.3)
	surface.set_shader_parameter("tint", Vector3(0.70, 0.60, 0.50))
	material_override = surface


func clear() -> void:
	_puffs.clear()
	_cloud.clear_surfaces()


## `strength` runs from 0 to 1. The dust keeps a part of the car's speed.
func burst(place: Transform3D, speed_mps: float, strength: float) -> void:
	for index in range(roundi(PUFFS * (0.4 + 0.6 * strength))):
		var side := 1.0 if index % 2 else -1.0
		var spot := Vector3(side * _rng.randf_range(0.5, 1.1), 0.1, _rng.randf_range(-1.9, 2.2))
		var out := Vector3(
			side * _rng.randf_range(0.6, 4.2), _rng.randf_range(0.2, 1.5), -speed_mps * 0.28
		)
		_puffs.append(
			{
				"from": place * spot,
				"way": place.basis * out,
				"born": _now - _rng.randf() * 0.12,
				"dense": (0.35 + 0.5 * strength) * _rng.randf_range(0.6, 1.0)
			}
		)


func advance(dt: float) -> void:
	_now += dt
	while not _puffs.is_empty() and _now - _puffs[0].born >= LIFETIME:
		_puffs.pop_front()
	_cloud.clear_surfaces()
	if _puffs.is_empty():
		return
	_cloud.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for puff in _puffs:
		var age := clampf((_now - puff.born) / LIFETIME, 0.0, 1.0)
		# The air stops the dust quickly.
		var spot: Vector3 = puff.from + puff.way * (1.0 - exp(-3.0 * age)) * 0.5
		for uv: Vector2 in CORNERS:
			_cloud.surface_set_color(Color(age, 0, 0, puff.dense))
			_cloud.surface_set_uv(uv)
			_cloud.surface_add_vertex(spot)
	_cloud.surface_end()
