extends Node3D
## Sparks, fire, dust and debris where cars touch each other or a rail. Purely visual.
## Shaders compute every fragment from the age of its burst, so the effect follows the
## clock of the race: a pause freezes it and the slow motion at the finish slows it down.

## What a burst can consist of.
enum Effect { SPARKS, DEBRIS, DUST, FIRE }

const BURSTS := 14
const WRECK_MPS := VehicleController.WRECK_MPS
const SPARKS := 240
const DEBRIS := 54
const PUFFS := 16
const LIFE_S := 1.9
## A car that scrapes along a rail throws a small burst this often.
const SCRAPE_S := 0.055
const HEIGHT_M := 0.55
const CLOUD := preload("res://vehicles/effects/impact/cloud.gdshader")

# Bursts that are on screen right now. Only this class changes them.
var _alive: Array[Dictionary] = []
var _pool: Array[Dictionary] = []
var _next := 0
var _count := 0
var _scrapes: Dictionary[VehicleController, float] = {}


func _ready() -> void:
	for index in range(BURSTS):
		_pool.append(_build())


func active_count() -> int:
	return _alive.size()


## Whether any burst on screen shows this kind of effect.
func is_showing(effect: Effect) -> bool:
	for burst in _alive:
		var part: Node3D = {
			Effect.SPARKS: burst.sparks,
			Effect.DEBRIS: burst.debris,
			Effect.DUST: burst.dust,
			Effect.FIRE: burst.fire_cloud,
		}[effect]
		if part.visible:
			return true
	return false


func clear() -> void:
	_scrapes.clear()
	for burst in _alive:
		_hide(burst)
	_alive.clear()


func advance(dt: float) -> void:
	for car in _scrapes:
		_scrapes[car] -= dt
	for burst: Dictionary in _alive.duplicate():
		burst.age += dt
		if burst.age >= LIFE_S:
			_hide(burst)
			_alive.erase(burst)
			continue
		for look: ShaderMaterial in burst.looks:
			look.set_shader_parameter("age", burst.age)
		# The light dies with the fire, not at once, and flickers while it does.
		var glow := exp(-burst.age * (9.0 - 4.5 * burst.fire))
		var flicker := 0.8 + 0.2 * sin(burst.age * 71.0 + burst.seed)
		var light: OmniLight3D = burst.light
		light.light_energy = burst.power * glow * flicker
		light.visible = light.light_energy > 0.05


## Show what one contact does. Glances throw sparks, harder hits add debris and dust, and a
## wreck burns for a moment and leaves soot in the air.
func show_hit(
	car: VehicleController, place: Transform3D, wrecked: bool, is_player := false
) -> void:
	var strength := car.hit_mps
	if strength < 1.0:
		if _scrapes.get(car, 0.0) > 0.0:
			return
		_scrapes[car] = SCRAPE_S
	var burst := _pool[_next]
	_next = (_next + 1) % BURSTS
	_count += 1
	_alive.erase(burst)
	_alive.append(burst)
	var on_side := absf(car.hit_at.x) >= VehicleController.CAR_WIDTH * 0.5 - 0.01
	var pace := car.speed_mps
	if wrecked:
		pace = maxf(car.wreck_mps, 6.0)
	# +X points back from the contact towards the car.
	var frame := place.translated_local(Vector3.UP * HEIGHT_M)
	if on_side and car.hit_at.x > 0.0:
		frame.basis = Basis(-frame.basis.x, frame.basis.y, frame.basis.z)
	var force := clampf(strength / 14.0, 0.06, 1.0)
	burst.age = 0.0
	burst.fire = 1.0 if wrecked else 0.0
	burst.seed = float(_count % 97) + 0.5
	burst.power = lerpf(0.6, 9.0, force) if wrecked else 3.2 * force
	burst.light.global_transform = frame.orthonormalized()
	burst.light.light_energy = burst.power
	burst.light.visible = true
	_set_amount(burst.sparks, 16 if strength < 1.0 else roundi(lerpf(50.0, SPARKS, force)))
	_set_amount(burst.debris, 0 if strength < 5.0 else roundi(lerpf(8.0, DEBRIS, force)))
	_set_amount(burst.dust, 0 if strength < 3.5 else roundi(lerpf(3.0, 9.0, force)))
	_set_amount(burst.fire_cloud, PUFFS if wrecked else 0)
	burst.flash.visible = strength >= 2.5
	for part: Node3D in [burst.sparks, burst.debris, burst.dust, burst.fire_cloud, burst.flash]:
		part.global_transform = frame
	for look: ShaderMaterial in burst.looks:
		look.set_shader_parameter("age", 0.0)
		look.set_shader_parameter("seed", burst.seed)
		look.set_shader_parameter("speed", pace)
		look.set_shader_parameter("force", force)
		look.set_shader_parameter("aside", 1.0 if on_side else 0.0)
	var trace: ShaderMaterial = burst.sparks.material_override
	trace.set_shader_parameter("chase", pace if is_player and not wrecked else pace * 0.4)
	var shards: ShaderMaterial = burst.debris.material_override
	shards.set_shader_parameter("paint", car.profile.paint)


func _build() -> Dictionary:
	var burst := {"age": 0.0, "fire": 0.0, "seed": 0.0, "power": 0.0, "looks": []}
	burst.sparks = _swarm(burst, _trace(), "res://vehicles/effects/impact/sparks.gdshader", SPARKS)
	var chip := BoxMesh.new()
	chip.size = Vector3.ONE
	burst.debris = _swarm(burst, chip, "res://vehicles/effects/impact/debris.gdshader", DEBRIS)
	burst.dust = _swarm(burst, QuadMesh.new(), CLOUD.resource_path, 9)
	var dust: ShaderMaterial = burst.dust.material_override
	dust.set_shader_parameter("ash", Color("4b4643"))
	dust.set_shader_parameter("lit", Color("a08c80"))
	dust.set_shader_parameter("life", 1.0)
	burst.fire_cloud = _swarm(burst, QuadMesh.new(), CLOUD.resource_path, PUFFS)
	var fire: ShaderMaterial = burst.fire_cloud.material_override
	fire.set_shader_parameter("burn", 1.0)
	fire.set_shader_parameter("life", LIFE_S)
	# Fire is drawn over dust, sparks over both.
	fire.render_priority = 1
	burst.sparks.material_override.render_priority = 2
	var flash := MeshInstance3D.new()
	flash.mesh = QuadMesh.new()
	flash.material_override = _look(burst, "res://vehicles/effects/impact/flash.gdshader")
	flash.material_override.render_priority = 3
	_place(flash)
	burst.flash = flash
	var light := OmniLight3D.new()
	light.light_color = Color("ff9a45")
	light.omni_range = 13.0
	light.top_level = true
	light.visible = false
	add_child(light)
	burst.light = light
	_hide(burst)
	return burst


func _swarm(burst: Dictionary, shape: Mesh, shader: String, most: int) -> MultiMeshInstance3D:
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.mesh = shape
	crowd.instance_count = most
	for index in range(most):
		crowd.set_instance_transform(index, Transform3D.IDENTITY)
	var swarm := MultiMeshInstance3D.new()
	swarm.multimesh = crowd
	swarm.material_override = _look(burst, shader)
	_place(swarm)
	return swarm


func _look(burst: Dictionary, shader: String) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = load(shader)
	look.set_shader_parameter("drop", HEIGHT_M - 0.02)
	burst.looks.append(look)
	return look


func _place(part: GeometryInstance3D) -> void:
	part.top_level = true
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shaders move the fragments far away from the unit mesh.
	part.custom_aabb = AABB(Vector3(-30, -3, -140), Vector3(60, 24, 160))
	add_child(part)


func _set_amount(swarm: MultiMeshInstance3D, amount: int) -> void:
	swarm.multimesh.visible_instance_count = amount
	swarm.visible = amount > 0


func _hide(burst: Dictionary) -> void:
	for part: Node3D in [
		burst.sparks, burst.debris, burst.dust, burst.fire_cloud, burst.flash, burst.light
	]:
		part.visible = false


## A ribbon with enough steps to bend along the path of its spark.
func _trace() -> ArrayMesh:
	var ribbon := SurfaceTool.new()
	ribbon.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS := 5
	for step in range(STEPS):
		for corner: Vector2i in [
			Vector2i(0, 0),
			Vector2i(1, 0),
			Vector2i(1, 1),
			Vector2i(0, 0),
			Vector2i(1, 1),
			Vector2i(0, 1)
		]:
			ribbon.set_uv(Vector2(corner.x, float(step + corner.y) / STEPS))
			ribbon.add_vertex(Vector3(corner.x - 0.5, -float(step + corner.y) / STEPS, 0))
	return ribbon.commit()
