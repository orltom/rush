class_name VehicleController
extends RefCounted

const CAPACITY_S := 4.0
const REFILL_S := 20.0
const BOOST_MPS2 := 8.0
const GRAVITY := 9.81
const DRAG := 0.50
const DRIFT_BEND := 0.003
const DRIFT_FROM := 0.3
const DRIFT_FILL := 1.3
const DRIFT_SCRUB := 2.0
const IMPACT_MPS := 10.2
const RESET_S := 1.0
const HALF_WIDTH_M := 1.05
const LENGTH_M := 4.4
const WRECK_MPS := 25.0
const BOUNCE := 0.3

var profile: VehicleDefinition
var track: TrackQuery
var distance_m := 0.0
var offset_m := 0.0
var speed_mps := 0.0
var lateral_mps := 0.0
var steer := 0.0
var steering_hold := 0.0
var drift_amount := 0.0
var yaw := 0.0
var nitro_s := CAPACITY_S
var boost := false
var reset_s := 0.0
var hit_mps := 0.0
var hit_at := Vector2.ZERO


func _init(vehicle: VehicleDefinition, course: TrackQuery) -> void:
	profile = vehicle
	track = course
	restart()


func restart() -> void:
	distance_m = 4.0
	offset_m = track.lanes[0]
	nitro_s = CAPACITY_S
	reset_s = 0.0
	_stop()


func step(command: DrivingCommand, delta: float) -> void:
	if reset_s > 0.0:
		reset_s = maxf(0.0, reset_s - delta)
		if is_zero_approx(reset_s):
			reset_s = 0.0
			offset_m = track.lanes[track.lanes.size() >> 1]
		return
	if distance_m >= track.length_m:
		_stop()
		return
	_update_steering(command.steer, delta)
	var traction := GRAVITY * profile.grip
	var forward := _engine(delta, command, traction)
	var thrust := BOOST_MPS2 * clampf(command.throttle, 0.0, 1.0) if boost else 0.0
	var pull := GRAVITY * track.grade(distance_m)
	speed_mps = maxf(0.0, speed_mps + delta * (forward + thrust - pull))
	var bend := track.curvature(distance_m)
	_turn(delta, bend, traction, forward, command)
	_update_drift(delta, bend, command.handbrake)
	_check_road_edge(delta)
	if reset_s == 0.0 and not command.nitro:
		nitro_s = minf(CAPACITY_S, nitro_s + delta * CAPACITY_S / REFILL_S)
	distance_m = minf(track.length_m, distance_m + speed_mps * delta)
	if distance_m == track.length_m:
		_stop()


## Resolve an overlap without advancing either car along the road.
func contact(other: VehicleController) -> void:
	if reset_s > 0.0 and other.reset_s > 0.0:
		return
	var x := other.offset_m - offset_m
	var z := other.distance_m - distance_m
	var width := HALF_WIDTH_M * 2.0
	if absf(x) >= width or absf(z) >= LENGTH_M:
		return
	var side := width - absf(x) <= LENGTH_M - absf(z)
	var direction := 1.0 if (x if side else z) >= 0.0 else -1.0
	var relative := lateral_mps - other.lateral_mps if side else speed_mps - other.speed_mps
	var closing := maxf(0.0, relative * direction)
	var point := Vector2(direction * HALF_WIDTH_M, z * 0.5)
	if not side:
		point = Vector2(x * 0.5, direction * LENGTH_M * 0.5)
	_report_hit(closing, point)
	other._report_hit(closing, -point)
	var share := other.profile.mass_kg / (profile.mass_kg + other.profile.mass_kg)
	if side:
		var depth := direction * (width - absf(x))
		offset_m -= depth * share
		other.offset_m += depth * (1.0 - share)
	elif z >= 0.0:
		distance_m = maxf(0.0, other.distance_m - LENGTH_M)
	else:
		other.distance_m = maxf(0.0, distance_m - LENGTH_M)
	if closing >= WRECK_MPS and reset_s == 0.0 and other.reset_s == 0.0:
		reset_s = RESET_S
		other.reset_s = RESET_S
		_stop()
		other._stop()
		return
	var impact := closing * (1.0 + BOUNCE) * direction
	if side:
		lateral_mps -= impact * share
		other.lateral_mps += impact * (1.0 - share)
		speed_mps = maxf(0.0, speed_mps - closing * 0.25 * share)
		other.speed_mps = maxf(0.0, other.speed_mps - closing * 0.25 * (1.0 - share))
	else:
		speed_mps = maxf(0.0, speed_mps - impact * share)
		other.speed_mps = maxf(0.0, other.speed_mps + impact * (1.0 - share))
	if reset_s > 0.0:
		_stop()
	if other.reset_s > 0.0:
		other._stop()


func _update_steering(input_steer: float, delta: float) -> void:
	var target := clampf(input_steer, -1.0, 1.0)
	if target * steer < 0.0 or speed_mps < 0.5:
		steering_hold = 0.0
	else:
		steering_hold = move_toward(
			steering_hold, absf(target), delta * (3.0 if target == 0.0 else 1.0)
		)
	var share := 0.26 if target * steer < 0.0 else 0.34 if target == 0.0 else 0.52
	var response := profile.response_s * share
	steer = lerpf(steer, target, 1.0 - exp(-delta / response))


func _update_drift(delta: float, curvature: float, handbrake: bool) -> void:
	var into_bend := steer * curvature > 0.0 and absf(curvature) > DRIFT_BEND
	if drift_amount > DRIFT_FROM and into_bend and speed_mps > 12.0 and not boost:
		nitro_s = minf(CAPACITY_S, nitro_s + delta * DRIFT_FILL * drift_amount)
	if not handbrake:
		speed_mps = maxf(0.0, speed_mps - delta * DRIFT_SCRUB * drift_amount)


func _check_road_edge(delta: float) -> void:
	var edge := track.half_width_m - HALF_WIDTH_M
	var next_offset := offset_m + lateral_mps * delta
	offset_m = clampf(next_offset, -edge, edge)
	if absf(next_offset) <= edge:
		return
	var hit := absf(lateral_mps)
	_report_hit(hit, Vector2(signf(offset_m) * HALF_WIDTH_M, 0.0))
	if hit >= IMPACT_MPS:
		reset_s = RESET_S
		_stop()
	else:
		speed_mps = maxf(0.0, speed_mps - hit * 0.9)
		lateral_mps *= -0.35


func _turn(
	dt: float, curvature: float, grip: float, forward: float, command: DrivingCommand
) -> void:
	var handbrake := command.handbrake
	# With the throttle and the wheel the driver keeps the tail out after the handbrake.
	var holds := drift_amount > DRIFT_FROM and command.throttle > 0.3
	holds = holds and steer * curvature > 0.0 and absf(curvature) > DRIFT_BEND
	var pushed := handbrake or holds
	# Only the unassisted part of the curve pushes the car outwards.
	# Reserve steering authority even when braking consumes all tyre grip.
	var load := sqrt(maxf(0.0, 1.0 - pow(forward / grip, 2)))
	var pace := smoothstep(8, 55, speed_mps)
	var lateral_limit := grip * (1.8 + 1.25 * pace + 0.55 * load)
	var max_angle := profile.steer_limit / (1.0 + speed_mps * 0.007)
	var gain := lerpf(0.82, 1.0, steering_hold)
	var desired := steer * max_angle * speed_mps * 1.18 * gain
	var slide := absf(steer) * smoothstep(5, 24, speed_mps) if pushed else 0.0
	drift_amount = move_toward(
		drift_amount, slide, dt * (2.8 if pushed else 3.8 / profile.tail_slide)
	)
	var drift_limit := grip * lerpf(2.4, 1.0, smoothstep(0.0, 0.4, absf(steer)))
	var drift := clampf(curvature * speed_mps * speed_mps, -drift_limit, drift_limit)
	var response := profile.response_s * lerpf(0.62, 1.55 * profile.tail_slide, drift_amount)
	var correction := (desired - lateral_mps) / response
	var limit := lateral_limit * lerpf(1.0, 0.56, drift_amount)
	lateral_mps += (clampf(correction, -limit, limit) - drift) * dt
	lateral_mps = clampf(lateral_mps, -speed_mps * 0.55, speed_mps * 0.55)
	var heading := atan2(lateral_mps, maxf(1.0, speed_mps))
	heading += steer * drift_amount * 0.28 * profile.tail_slide
	yaw = lerp_angle(yaw, heading, 1 - exp(-dt * 14.0))


func _engine(dt: float, command: DrivingCommand, grip: float) -> float:
	var gas := clampf(command.throttle, 0, 1)
	var braking := clampf(command.brake, 0, 1)
	boost = command.nitro and nitro_s > 0 and gas > 0 and braking == 0 and not command.handbrake
	if boost:
		nitro_s = maxf(0, nitro_s - dt)
		if nitro_s < 0.000001:
			nitro_s = 0
	var force := minf(profile.launch_n, profile.power_w / maxf(speed_mps, 1.0))
	force *= gas
	if braking > 0 or command.handbrake:
		force = (
			-profile.brake_n
			* maxf(braking, lerpf(0.58, 0.18, drift_amount) if command.handbrake else 0.0)
		)
	force -= DRAG * speed_mps * speed_mps + 0.016 * profile.mass_kg * GRAVITY
	return clampf(force / profile.mass_kg, -grip, grip)


func _stop() -> void:
	speed_mps = 0.0
	lateral_mps = 0.0
	steer = 0.0
	steering_hold = 0.0
	drift_amount = 0.0
	yaw = 0.0
	boost = false


func _report_hit(strength_mps: float, point: Vector2) -> void:
	if strength_mps > hit_mps:
		hit_mps = strength_mps
		hit_at = point
