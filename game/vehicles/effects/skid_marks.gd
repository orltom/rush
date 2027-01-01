extends MeshInstance3D

const MAX_ROWS := 144
const MIN_STEP := 0.25
const Wheel := preload("res://vehicles/models/sport_wheel.gd")
const REAR_AXLE := Wheel.AXLES.y
const HALF_TRACK := Wheel.CENTER_X
const HALF_WIDTH := 0.105

var rows: Array[PackedVector3Array] = []
var strength := PackedFloat32Array()
var last_m := -1.0
var smoke := preload("res://vehicles/effects/tyre_smoke.gd").new()
var strips := ImmediateMesh.new()


func _ready() -> void:
	add_child(smoke)
	mesh = strips
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://vehicles/effects/rubber.gdshader")
	material_override = surface


func clear() -> void:
	smoke.clear()
	rows.clear()
	strength.clear()
	last_m = -1.0
	strips.clear_surfaces()


func amount(car: VehicleController, handbrake: bool) -> float:
	return slip(car, handbrake)


## How much the tyres slide, from 0 to 1. The marks and the tyre sound share it.
static func slip(car: VehicleController, handbrake: bool) -> float:
	if car.reset_s > 0:
		return 0
	var speed := smoothstep(3, 19, car.speed_mps)
	var turn := smoothstep(0.24, 1.0, absf(car.steer))
	var sliding := turn * (0.42 + 0.45 * car.steering_hold + 0.13 * car.drift_amount)
	if handbrake:
		sliding = maxf(sliding, 0.85 + 0.15 * turn)
	return speed * sliding


func record(pose: Callable, car: VehicleController, yaw: float, handbrake: bool) -> void:
	var opacity := amount(car, handbrake)
	if opacity < 0.025:
		last_m = -1
	if opacity < 0.025 or (last_m >= 0 and car.distance_m - last_m < MIN_STEP):
		if car.reset_s > 0:
			smoke.clear()
		else:
			smoke.update_clouds(car.time_s, 0, PackedVector3Array())
		return
	# An empty row separates strokes after a release or respawn.
	if last_m < 0 and not rows.is_empty():
		rows.append(PackedVector3Array())
		strength.append(0)
	last_m = car.distance_m
	var row := PackedVector3Array()
	for side in [-1.0, 1.0]:
		for edge in [-1.0, 1.0]:
			var x: float = side * HALF_TRACK + edge * HALF_WIDTH
			var point := Vector3(x, 0, REAR_AXLE).rotated(Vector3.UP, yaw)
			var frame: Transform3D = pose.call(car.distance_m - point.z, car.offset_m + point.x)
			row.append(frame.origin + frame.basis.y * 0.036)
	var haze := smoothstep(0.46, 1.0, opacity) * lerpf(0.24, 0.40, car.drift_amount)
	# Avoid stacking dense clouds when the car covers less ground per tick.
	haze *= minf(1.0, car.speed_mps / 40.0)
	smoke.update_clouds(car.time_s, haze, row)
	rows.append(row)
	strength.append(opacity)
	while rows.size() > MAX_ROWS:
		rows.pop_front()
		strength.remove_at(0)
	_rebuild()


func _rebuild() -> void:
	strips.clear_surfaces()
	if rows.size() < 2:
		return
	var started := false
	for i in range(1, rows.size()):
		if rows[i].is_empty() or rows[i - 1].is_empty():
			continue
		if not started:
			strips.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			started = true
		for track in [0, 2]:
			for corner in [0, 1, 2, 2, 1, 3]:
				var index := i if corner >= 2 else i - 1
				var alpha := strength[index] * 0.76
				if rows.size() == MAX_ROWS:
					alpha *= smoothstep(0, 12, index)
				strips.surface_set_uv(Vector2(corner % 2, 0))
				strips.surface_set_color(Color(1, 1, 1, alpha))
				strips.surface_add_vertex(rows[index][track + corner % 2])
	if started:
		strips.surface_end()
