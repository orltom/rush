class_name AiDriver
extends RefCounted
## Reads the road and nearby cars. It has no access to the standings.

const HORIZON_M := 160.0
const SCAN_STEP_M := 8.0
const GRAVITY := 9.81
const CORNER_LOAD := 2.2
const STEER_GAIN := 0.3
const MIN_GAP_M := 6.0
const LENGTH := 4.4
const WIDTH := VehicleController.HALF_WIDTH_M * 2.0
const APEX_M := 0.7

var style: DriverStyle
var lane: int

var _aim_m := 0.0
var _elapsed := 0.0
var _hold_s := 0.0


func _init(seed_value: int, base: DriverStyle, grid_lane: int, road: TrackQuery) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	style = base.varied(rng)
	lane = grid_lane
	_aim_m = road.lanes[lane]


func drive(
	delta: float, car: VehicleController, road: TrackQuery, others: Array[VehicleController]
) -> DrivingCommand:
	var command := DrivingCommand.new()
	_elapsed += delta
	if _elapsed < style.reaction_s or car.reset_s > 0.0:
		return command
	_hold_s = maxf(0.0, _hold_s - delta)
	if absf(car.offset_m - road.lanes[lane]) < 1.4:
		_pick_lane(car, road, others)
	_aim_m = move_toward(_aim_m, road.lanes[lane], style.lane_mps * delta)
	var limit := minf(_bend_speed(car, road), _follow_speed(car, others))
	if limit < 1.0:
		command.brake = 1.0
	elif car.speed_mps > limit + 1.0:
		command.brake = clampf((car.speed_mps - limit) / 4.0, 0.0, 1.0)
	else:
		command.throttle = clampf((limit - car.speed_mps) / 1.5, 0.0, 1.0)
	command.steer = _steer(car, road)
	return command


func _bend_speed(car: VehicleController, road: TrackQuery) -> float:
	var pace := style.cornering
	var hold := CORNER_LOAD * pace * car.profile.grip * GRAVITY
	var limit := INF
	var ahead := 0.0
	while ahead <= HORIZON_M:
		var bend := maxf(absf(road.curvature(car.distance_m + ahead)), 0.00001)
		limit = minf(limit, sqrt(hold / bend + 2.0 * _braking(car) * ahead))
		ahead += SCAN_STEP_M
	return limit


func _braking(car: VehicleController) -> float:
	var available := minf(car.profile.brake_n / car.profile.mass_kg, car.profile.grip * GRAVITY)
	return style.braking * available


func _view(car: VehicleController, offset_m: float, others: Array[VehicleController]) -> Vector4:
	var view := Vector4(INF, 0.0, INF, 0.0)
	for other in others:
		if other == car:
			continue
		var heading := other.offset_m + other.lateral_mps * 0.6
		var aside := minf(absf(other.offset_m - offset_m), absf(heading - offset_m))
		if aside >= WIDTH + 0.4:
			continue
		var gap := other.distance_m - car.distance_m
		var length := LENGTH
		if gap > -LENGTH * 0.5:
			if gap - length < view.x:
				view.x = gap - length
				view.y = other.speed_mps
		if gap < LENGTH * 0.5:
			if -gap - length < view.z:
				view.z = -gap - length
				view.w = other.speed_mps
	return view


func _reach(car: VehicleController, view: Vector4) -> float:
	if view.x > HORIZON_M:
		return HORIZON_M
	return minf(HORIZON_M, view.x + (view.y - car.speed_mps) * style.plan_s)


func _can_enter(car: VehicleController, view: Vector4) -> bool:
	var front := 3.0 + maxf(0.0, car.speed_mps - view.y) * 0.5
	var rear := 2.0 + maxf(0.0, view.w - car.speed_mps) * style.rear_margin_s
	return view.x >= front and view.z >= rear


func _pick_lane(car: VehicleController, road: TrackQuery, others: Array[VehicleController]) -> void:
	if _hold_s > 0.0:
		return
	var here := _reach(car, _view(car, road.lanes[lane], others))
	# Staying is right unless a slower car will be in the way within the planning time.
	if here >= MIN_GAP_M + car.speed_mps * style.headway_s:
		return
	var best := lane
	var best_reach := here + style.pass_gain_mps * style.plan_s
	for index: int in [lane - 1, lane + 1]:
		if index < 0 or index >= road.lanes.size():
			continue
		var view := _view(car, road.lanes[index], others)
		var reach := _reach(car, view)
		if reach > best_reach and _can_enter(car, view):
			best = index
			best_reach = reach
	if best != lane:
		lane = best
		_hold_s = style.hold_s


func _follow_speed(car: VehicleController, others: Array[VehicleController]) -> float:
	var view := _view(car, car.offset_m, others)
	if view.x > HORIZON_M:
		return INF
	var room := maxf(0.0, view.x - MIN_GAP_M - car.speed_mps * style.headway_s * 0.25)
	return sqrt(view.y * view.y + 2.0 * _braking(car) * room)


func _steer(car: VehicleController, road: TrackQuery) -> float:
	var bend := road.curvature(car.distance_m + car.speed_mps * 0.6)
	# Hold the inside of the lane through a bend. It leaves room for the drift outwards.
	var target := _aim_m + APEX_M * clampf(bend / 0.004, -1.0, 1.0)
	var soon := car.offset_m + car.lateral_mps * 0.25
	# A bend pushes the car outwards. Lean against it before the error builds up.
	var lean := road.curvature(car.distance_m) * car.speed_mps * car.profile.response_s
	return clampf(STEER_GAIN * (target - soon) + 0.6 * lean / car.profile.steer_limit, -1.0, 1.0)
