extends Node3D
## The nitro flames of one car and their light. A short flare marks the ignition, then
## the jets settle. After the release they die down instead of vanishing.

const EXHAUST := Vector3(0.64, 0.311, 2.16)
const RINGS := 14
const SEGMENTS := 18
const FLARE_S := 0.28
const DIE_S := 0.16
const LIGHT := Color("3b86ff")

static var _jet_mesh: ArrayMesh

## How strongly the flames burn, from 0 to 1.
var power := 0.0
## The extra burst right after the ignition, from 1 down to 0.
var flare := 0.0
var jets: Array[ShaderMaterial] = []
var lights: Array[ShaderMaterial] = []
var _last_s := 0.0
var _burning := false
var _on_road: MeshInstance3D
var _road_rest: Transform3D


func _ready() -> void:
	visible = false
	for side in [-1, 1]:
		var pipe := EXHAUST * Vector3(side, 1, 1)
		for is_core: bool in [false, true]:
			var flame := ShaderMaterial.new()
			flame.shader = preload("res://vehicles/effects/nitro.gdshader")
			flame.set_shader_parameter("core", is_core)
			flame.set_shader_parameter("seed", 3.0 + side + (0.5 if is_core else 0.0))
			jets.append(flame)
			var part := _part(_jet(), flame)
			part.position = pipe
			# The shader draws the jet far outside the unit mesh.
			part.custom_aabb = AABB(Vector3(-0.6, -0.6, -0.2), Vector3(1.2, 1.2, 3.2))
		# The mouth of the pipe glows. It faces back, so it never hangs behind the car.
		_light(Transform3D(Basis(), pipe + Vector3(0, 0, 0.02)), Vector2(0.62, 0.52), LIGHT, 0.8)
	# Light of both flames on the asphalt behind the car.
	var road := Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.05, 2.75))
	_on_road = _light(road, Vector2(3.4, 3.4), LIGHT, 0.34)
	_road_rest = road


## Keep the light flat on the road while the body leans and squats above it.
func level(body: Transform3D) -> void:
	_on_road.transform = body.affine_inverse() * _road_rest


func update_effect(active: bool, seconds: float, speed: float) -> void:
	var dt := clampf(seconds - _last_s, 0.0, 0.1)
	_last_s = seconds
	if active and not _burning:
		flare = 1.0
	_burning = active
	flare = move_toward(flare, 0.0, dt / FLARE_S)
	power = move_toward(power, 1.0 if active else 0.0, dt / (0.06 if active else DIE_S))
	if active:
		power = maxf(power, 0.25)
	visible = power > 0.0
	if not visible:
		return
	var reach := 0.85 + 0.55 * smoothstep(0, 55, speed) + 0.7 * flare * flare
	for index in range(jets.size()):
		var is_core := index % 2 == 1
		jets[index].set_shader_parameter("clock", seconds)
		jets[index].set_shader_parameter("power", minf(power * (1.0 + 0.5 * flare), 1.5))
		jets[index].set_shader_parameter("reach", reach * lerpf(0.45, 1.0, power))
		jets[index].set_shader_parameter(
			"width", (0.075 if is_core else 0.17) * (1.0 + 0.35 * flare)
		)
	for light in lights:
		var base: float = light.get_meta("base")
		light.set_shader_parameter("power", base * glow(seconds))


## Light the flames throw on the car and the road. It flickers without going dark.
func glow(seconds: float) -> float:
	var flicker := 0.86 + 0.09 * sin(seconds * 47.0) + 0.05 * sin(seconds * 83.0)
	return power * flicker * (1.0 + 0.7 * flare)


func _light(place: Transform3D, size: Vector2, tint: Color, base: float) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://vehicles/effects/nitro_glow.gdshader")
	surface.set_shader_parameter("tint", tint)
	# Above the soft contact shadow, which would otherwise swallow the light.
	surface.render_priority = 1
	surface.set_meta("base", base)
	lights.append(surface)
	var part := _part(quad, surface)
	part.transform = place
	return part


func _part(shape: Mesh, surface: ShaderMaterial) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.material_override = surface
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part


## An open tube of radius 1 and length 1. The shader gives it its shape.
static func _jet() -> ArrayMesh:
	if _jet_mesh:
		return _jet_mesh
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in range(RINGS):
		for segment in range(SEGMENTS):
			for corner: Vector2i in [
				Vector2i(0, 0),
				Vector2i(0, 1),
				Vector2i(1, 1),
				Vector2i(0, 0),
				Vector2i(1, 1),
				Vector2i(1, 0)
			]:
				var angle := TAU * (segment + corner.x) / SEGMENTS
				var place := Vector3(cos(angle), sin(angle), float(ring + corner.y) / RINGS)
				mesh.set_normal(Vector3(place.x, place.y, 0))
				mesh.add_vertex(place)
	mesh.index()
	_jet_mesh = mesh.commit()
	return _jet_mesh
