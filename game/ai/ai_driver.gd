class_name AiDriver
extends RefCounted
## Drives a car through the same DrivingCommand as the keyboard. It reads the road ahead
## and the cars around it. It knows nothing about the player, the ranking or the clock,
## so it cannot speed up or slow down to shape the result. It does defend its place against
## any racer that attacks, see Duel.

const HORIZON_M := 160.0
const SCAN_STEP_M := 8.0
const GRAVITY := 9.81
# Lateral acceleration a car holds per unit of grip before the driver lifts.
const CORNER_LOAD := 2.2
const STEER_GAIN := 0.3
const MIN_GAP_M := 6.0
const LENGTH := VehicleController.CAR_LENGTH
const WIDTH := VehicleController.CAR_WIDTH
# Sideways shift towards the inside of a bend within the lane.
const APEX_M := 0.7
const PASS_S := 3.0
# Walking pace for pulling out from rest behind a standing car.
const CRAWL_MPS := 1.5
# Once the nose is past it, there is nothing left to hit.
const CLEAR_MPS := 9.0
# Whoever has stood this long in front of a rock pushes past it.
const PATIENCE_S := 0.8
# A driver leaves a lane that ends within this distance, and goes no slower to do so.
const MERGE_M := 220.0
const MERGE_MPS := 14.0
# From the first distance on a driver starts to hurry, from the second he risks everything.
const CHASE_M := Vector2(25.0, 220.0)
const CHASE_CORNERING := 1.56
const CHASE_BRAKING := 0.97
const CHASE_RESERVE_S := 0.15
const CHASE_BEND := 0.0125

## Fixed character of this driver. Set once from the seed and never adapted.
var style: DriverStyle
## Lane the driver is heading for.
var lane := -1
## True while the driver is getting past a slower car.
var passing := false
var duel: Duel
## Metres to the racer in front of the field. Whoever is far back takes more risks, up to
## what the car can hold. Nobody gets more power, more grip or more nitro for it.
var behind_m := 0.0

var _from := -1
var _aim_m := 0.0
var _elapsed := 0.0
var _hold_s := 0.0
var _pass_s := 0.0
var _stood_s := 0.0
var _boosting := false
# True while a lane change is held half way because both lanes are taken.
var _boxed := false


func _init(seed_value: int, base: DriverStyle = null) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	duel = Duel.new(seed_value)
	style = (base if base else DriverStyle.named("balanced")).varied(rng)


## `racers` are those among the others that fight for places. Without them nobody defends.
func drive(
	dt: float,
	car: VehicleController,
	road: TrackQuery,
	others: Array[VehicleController],
	racers: Array[VehicleController] = []
) -> DrivingCommand:
	var command := DrivingCommand.new()
	_elapsed += dt
	if lane < 0 or car.reset_s > 0:
		_settle(car, road)
		if car.reset_s > 0:
			return command
	if _elapsed < style.reaction_s:
		return command
	_hold_s = maxf(0.0, _hold_s - dt)
	_pass_s = maxf(0.0, _pass_s - dt)
	_stood_s = _stood_s + dt if car.speed_mps < CRAWL_MPS else 0.0
	passing = _pass_s > 0.0
	_abort_if_unsafe(car, road, others)
	var limit := minf(_bend_speed(car, road), _follow_speed(car, others))
	if _boxed:
		# Hold the line between the lanes and drop back until one of them is free.
		_aim_m = car.offset_m
		limit = minf(limit, _boxed_speed(car, road, others))
	else:
		var cover := duel.think(dt, car, road, racers, style)
		if cover >= 0 and _goes_on(car, road, cover) and not _taken(car, road.lanes[cover], others):
			_from = lane
			lane = cover
			_hold_s = style.hold_s
		_pick_lane(car, road, others)
		limit = minf(limit, _merge(car, road, others))
		var line := road.lanes[lane]
		var haste := style.lane_mps
		if duel.move == Duel.Move.SQUEEZE:
			line = duel.line_m
			haste *= 2.0
			limit = minf(limit, duel.pace(car))
		_aim_m = move_toward(_aim_m, line, haste * dt)
		if limit < 1.0 and (_pulling_out(car, road, others) or _held_up(car, others)):
			limit = CRAWL_MPS
		if limit < CLEAR_MPS and _beside_rock(car, others):
			limit = CLEAR_MPS
	# A car knocked off line is caught first and accelerated afterwards.
	if absf(car.shunt) > 0.05 or absf(car.lateral_mps) > 6.0:
		limit = minf(limit, car.speed_mps)
	if limit < 1.0:
		# Nothing to gain by rolling on: stop and hold the gap.
		command.brake = 1.0
	elif car.speed_mps > limit + 1.0:
		command.brake = clampf((car.speed_mps - limit) / 4.0, 0.0, 1.0)
	else:
		command.throttle = clampf((limit - car.speed_mps) / 1.5, 0.0, 1.0)
	if duel.move == Duel.Move.BRAKE_TEST:
		command.throttle = 0.0
		command.brake = maxf(command.brake, 0.6)
	command.nitro = _wants_nitro(car, road, command.throttle)
	command.steer = _steer(car, road)
	return command


## Take the nearest lane as given: at the start and after a reset.
func _settle(car: VehicleController, road: TrackQuery) -> void:
	lane = 0
	for index in range(road.lanes.size()):
		if not road.lane_open(index, car.distance_m):
			continue
		if absf(road.lanes[index] - car.offset_m) < absf(road.lanes[lane] - car.offset_m):
			lane = index
	_from = lane
	_aim_m = car.offset_m
	_hold_s = style.hold_s
	_pass_s = 0.0
	_boosting = false
	_boxed = false


## Highest speed now that still allows braking for every bend within the horizon.
func _bend_speed(car: VehicleController, road: TrackQuery) -> float:
	var pace := lerpf(style.cornering, maxf(style.cornering, CHASE_CORNERING), _hurry())
	var hold := CORNER_LOAD * pace * car.profile.grip * GRAVITY
	var limit := INF
	var ahead := 0.0
	while ahead <= HORIZON_M:
		var bend := maxf(absf(road.curvature(car.distance_m + ahead)), 0.00001)
		# On ice the driver goes by the grip he will have there.
		var grip := road.grip(car.distance_m + ahead)
		limit = minf(limit, sqrt(hold * grip / bend + 2.0 * _braking(car) * grip * ahead))
		ahead += SCAN_STEP_M
	return limit


## Deceleration the driver plans with.
func _braking(car: VehicleController) -> float:
	var available := minf(car.profile.brake_n / car.profile.mass_kg, car.profile.grip * GRAVITY)
	return lerpf(style.braking, CHASE_BRAKING, _hurry()) * available


## From 0 at the front of the field to 1 far behind it.
func _hurry() -> float:
	return smoothstep(CHASE_M.x, CHASE_M.y, behind_m)


## Nearest cars around a lateral position: gap and speed ahead (x, y) and behind (z, w).
## A negative gap means the cars overlap along the road. Where a car is heading counts
## as much as where it is, so a car that swerves in is seen before it arrives.
func _view(car: VehicleController, offset_m: float, others: Array[VehicleController]) -> Vector4:
	var view := Vector4(INF, 0.0, INF, 0.0)
	for other in others:
		if other == car:
			continue
		var heading := other.offset_m + other.lateral_mps * 0.6
		var aside := minf(absf(other.offset_m - offset_m), absf(heading - offset_m))
		if aside >= (WIDTH + other.body_m.x) * 0.5 + 0.4:
			continue
		var gap := other.distance_m - car.distance_m
		var length := (LENGTH + other.body_m.y) * 0.5
		if gap > -LENGTH * 0.5:
			if gap - length < view.x:
				view.x = gap - length
				view.y = other.speed_mps
		if gap < LENGTH * 0.5:
			if -gap - length < view.z:
				view.z = -gap - length
				view.w = other.speed_mps
	return view


## Free road in a lane a few seconds from now. A slower car ahead shortens it.
func _reach(car: VehicleController, view: Vector4) -> float:
	if view.x > HORIZON_M:
		return HORIZON_M
	return minf(HORIZON_M, view.x + (view.y - car.speed_mps) * style.plan_s)


## A lane can be entered when nobody is alongside, the car ahead is not too close and
## a faster car from behind still needs time to arrive.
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
		if index < 0 or index >= road.lanes.size() or not _goes_on(car, road, index):
			continue
		var view := _view(car, road.lanes[index], others)
		var reach := _reach(car, view)
		if reach > best_reach and _can_enter(car, view):
			best = index
			best_reach = reach
	if best != lane:
		_from = lane
		lane = best
		_hold_s = style.hold_s
		_pass_s = PASS_S


func _goes_on(car: VehicleController, road: TrackQuery, index: int) -> bool:
	return road.lane_left(index, car.distance_m, MERGE_M) == INF


## Leave a lane that ends ahead. While the next one is taken, let the car there go first.
func _merge(car: VehicleController, road: TrackQuery, others: Array[VehicleController]) -> float:
	var left := road.lane_left(lane, car.distance_m, MERGE_M)
	if left == INF or lane == 0:
		return INF
	if not _taken(car, road.lanes[lane - 1], others):
		_from = lane
		lane -= 1
		_hold_s = style.hold_s
		return INF
	var view := _view(car, road.lanes[lane - 1], others)
	var pace := minf(view.y if view.x < 1.0 else view.w, car.speed_mps) - 3.0
	return maxf(MERGE_MPS, minf(pace, sqrt(2.0 * _braking(car) * left)))


## Give up a lane change when the gap closes while the car is still moving over. When
## the lane it came from is taken as well, it holds its line instead of swapping targets.
func _abort_if_unsafe(
	car: VehicleController, road: TrackQuery, others: Array[VehicleController]
) -> void:
	_boxed = false
	if lane == _from or absf(car.offset_m - road.lanes[lane]) < WIDTH * 0.5:
		return
	if not _taken(car, road.lanes[lane], others):
		return
	if _taken(car, road.lanes[_from], others):
		_boxed = true
		_hold_s = style.hold_s
		_pass_s = 0.0
		return
	var back := lane
	lane = _from
	_from = back
	_hold_s = style.hold_s
	_pass_s = 0.0


## A lane is taken when a car is alongside in it or arrives from behind in a moment.
func _taken(car: VehicleController, offset_m: float, others: Array[VehicleController]) -> bool:
	var view := _view(car, offset_m, others)
	return view.x < 1.0 or view.z < 1.0 or view.z < (view.w - car.speed_mps) * 0.6


## Speed that lets the cars on both sides pull ahead. Standing cars cannot be waited
## out, so past them the way on is forwards.
func _boxed_speed(
	car: VehicleController, road: TrackQuery, others: Array[VehicleController]
) -> float:
	var pace := INF
	for index: int in [lane, _from]:
		var view := _view(car, road.lanes[index], others)
		pace = minf(pace, view.y if view.x < 1.0 else view.w)
	return pace - 3.0 if pace > 4.0 else INF


## At rest behind a standing car there is no room to steer clear, and there is no
## reverse gear. With a free lane chosen, the driver creeps out at walking pace. It may
## brush the car in front but cannot ram it.
func _pulling_out(
	car: VehicleController, road: TrackQuery, others: Array[VehicleController]
) -> bool:
	if car.speed_mps > CRAWL_MPS + 1.0 or absf(car.offset_m - road.lanes[lane]) < 0.3:
		return false
	var ahead := _view(car, car.offset_m, others)
	return ahead.y < 1.0 and not _taken(car, road.lanes[lane], others)


func _held_up(car: VehicleController, others: Array[VehicleController]) -> bool:
	return _stood_s > PATIENCE_S and _rock_ahead(car, others) < INF


## The nose is past a rock, so the way on is forwards.
func _beside_rock(car: VehicleController, others: Array[VehicleController]) -> bool:
	return _rock_ahead(car, others) < 0.0


## Gap to a rock that blocks the way and comes before any car. Unlike a car it cannot be
## pushed away or waited out.
func _rock_ahead(car: VehicleController, others: Array[VehicleController]) -> float:
	var rocks: Array[VehicleController] = []
	for other in others:
		if other is FallingRock:
			rocks.append(other)
	var gap := _view(car, car.offset_m, rocks).x
	return gap if gap <= _view(car, car.offset_m, others).x else INF


## Speed that still stops short of the car ahead, should that car keep its pace.
func _follow_speed(car: VehicleController, others: Array[VehicleController]) -> float:
	var view := _view(car, car.offset_m, others)
	if view.x > HORIZON_M:
		return INF
	var room := maxf(0.0, view.x - MIN_GAP_M - car.speed_mps * style.headway_s * 0.25)
	return sqrt(view.y * view.y + 2.0 * _braking(car) * room)


func _gentle(car: VehicleController, road: TrackQuery) -> bool:
	for ahead: float in [0.0, 30.0, 60.0]:
		if (
			absf(road.curvature(car.distance_m + ahead))
			> lerpf(style.boost_bend, CHASE_BEND, _hurry())
		):
			return false
	return true


## Nitro follows the rules of the tank every car has. The driver spends it on the run
## to the line, on a pass and on gentle road, and keeps a reserve otherwise.
func _wants_nitro(car: VehicleController, road: TrackQuery, throttle: float) -> bool:
	if throttle < 1.0 or car.nitro_s <= 0.0:
		_boosting = false
		return false
	var reserve := lerpf(style.nitro_reserve_s, CHASE_RESERVE_S, _hurry())
	var left := road.length_m - car.distance_m
	var sprint := left > 0.0 and left <= (car.speed_mps + 8.0) * car.nitro_s
	if sprint or (passing and _gentle(car, road)):
		_boosting = true
	elif not _gentle(car, road) or car.nitro_s <= reserve:
		_boosting = false
	elif car.nitro_s >= reserve + 1.0:
		# Start only with a useful amount, so the boost does not flicker.
		_boosting = true
	return _boosting


func _steer(car: VehicleController, road: TrackQuery) -> float:
	var bend := road.curvature(car.distance_m + car.speed_mps * 0.6)
	# Hold the inside of the lane through a bend. It leaves room for the drift outwards.
	var target := _aim_m + APEX_M * clampf(bend / 0.004, -1.0, 1.0)
	var soon := car.offset_m + car.lateral_mps * 0.25
	# A bend pushes the car outwards. Lean against it before the error builds up.
	var lean := road.curvature(car.distance_m) * car.speed_mps * car.profile.response_s
	return clampf(STEER_GAIN * (target - soon) + 0.6 * lean / car.profile.steer_limit, -1.0, 1.0)
