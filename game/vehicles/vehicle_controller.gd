class_name VehicleController
extends RefCounted

const BOOST_MPS2 := 8.0
const GRAVITY := 9.81
const DRAG := 0.50
const CAPACITY_S := 4.0
const REFILL_S := 20.0
# Sideways speed into a rail that wrecks the car. Anything below glances off.
const IMPACT_MPS := 10.2
# Closing speed between two cars that wrecks both. Anything below is a shunt.
const WRECK_MPS := 25.0
const BOUNCE := 0.3
# The pumps of a rest stop fill the tank this many times per second.
const PUMP_RATE := 1.6
# Hitting the end of an island faster than this wrecks the car.
const ISLAND_CRASH_MPS := 12.0
# Behind another car the air is thinner. Within this distance it pulls along by up to
# DRAFT_MPS2, the closer the more. It works for every car alike.
const DRAFT_M := 42.0
const DRAFT_WIDE_M := 1.7
const DRAFT_MPS2 := 2.0
const DRAFT_FROM_MPS := 25.0
# A drift starts with the handbrake and lasts as long as the driver steers into a bend at
# least this tight and stays on the throttle. It scrubs off speed and fills the tank.
const DRIFT_BEND := 0.003
const DRIFT_FROM := 0.3
const DRIFT_SCRUB := 2.0
const DRIFT_FILL := 1.3
const DRIFT_REST_S := 0.5
const RESET_S := 1.0
# A wreck keeps this share of its momentum and loses it at this rate while it tumbles.
const WRECK_CARRY := 0.7
const WRECK_DRAG := 2.0
# An open edge: a sideways hit this hard carries the wreck over at any speed. From
# OVER_SPEED_MPS on, a hit at OVER_ANGLE_MPS is enough. The wreck leaves at OVER_CARRY_MPS.
const OVER_MPS := 20.0
const OVER_SPEED_MPS := 38.0
const OVER_ANGLE_MPS := 8.0
const OVER_CARRY_MPS := 14.0
# Below this sideways speed the car leans on the rail and scrapes along it.
const SCRAPE_MPS := 1.2
const SCRAPE_DRAG := 9.0
# A nose that points at the rail touches it this much earlier at most.
const NOSE_REACH_M := 0.5
const CAR_WIDTH := 2.1
# In a hole the car is lost once it has fallen this far below the road, and it hits the
# far edge if it arrives lower than this.
const LOST_M := 2.5
const EDGE_M := 0.45
# Shorter hops than this do not count as a flight.
const FLIGHT_S := 0.12
const CAR_LENGTH := 4.4

var profile: VehicleDefinition
## What others have to keep clear of: width and length.
var body_m := Vector2(CAR_WIDTH, CAR_LENGTH)
var distance_m := 0.0
var offset_m := 0.0
var speed_mps := 0.0
var lateral_mps := 0.0
var steer := 0.0
var steering_hold := 0.0
var drift_amount := 0.0
## Metres slid in the current drift. They stay for a moment after it ends.
var drift_m := 0.0
## True while the tail is out in a bend, with or without the handbrake.
var drifting := false
## How strongly the car ahead pulls this one along, from 0 to 1.
var draft := 0.0
var yaw := 0.0
## Heading knocked off line by a contact. It fades while the car settles.
var shunt := 0.0
## Strength and place of the latest hit, for effects. The scene clears it once shown.
var hit_mps := 0.0
## Contact point relative to the car: x to the right, y ahead.
var hit_at := Vector2.ZERO
var nitro_s := CAPACITY_S
var boost := false
var reset_s := 0.0
var crashes := 0
## How hard the last wreck was, from 0 to 1, and the side it rolls to. For the view.
var wreck_force := 0.0
var wreck_side := 1.0
## The wreck went over the edge of the road and falls until its reset.
var wreck_over := false
## Where the wreck is seen and touched, relative to the station and lane the car keeps
## for the race, and how fast it still slides. All zero outside a reset.
var wreck_ahead_m := 0.0
var wreck_aside_m := 0.0
var wreck_mps := 0.0
var wreck_lateral_mps := 0.0
var time_s := 0.0
## Height above the road and climbing speed. On the ground the car follows the road.
var lift_m := 0.0
var climb_mps := 0.0
## How long the wheels have been off the road.
var air_s := 0.0
## How hard the car just came down, for effects. The scene clears it once shown.
var landing_mps := 0.0
var _drift_rest_s := 0.0


func _init(data: VehicleDefinition) -> void:
	profile = data


func advance(
	dt: float, command: DrivingCommand, road: TrackQuery, others: Array[VehicleController] = []
) -> void:
	time_s += dt
	if reset_s > 0:
		_slide(dt, road)
		reset_s = maxf(0.0, reset_s - dt)
		if reset_s < 0.000001:
			_respawn(others, road)
		return
	if absf(offset_m) > road.edge_at(distance_m, offset_m):
		_crash(speed_mps, lateral_mps)
		wreck_over = road.open_edge(distance_m, offset_m)
		return
	shunt *= exp(-dt * 3.0)
	var target := clampf(command.steer, -1, 1)
	# Holding a key before launch must not preload a full turn.
	if target * steer < 0 or speed_mps < 0.5:
		steering_hold = 0.0
	else:
		steering_hold = move_toward(steering_hold, absf(target), dt * (3.0 if target == 0 else 1.0))
	# Reversing the wheel answers first, then releasing it. Turning in stays progressive.
	var share := 0.26 if target * steer < 0 else 0.34 if target == 0 else 0.52
	var response := profile.response_s * share
	steer = lerpf(steer, target, 1.0 - exp(-dt / response))
	var flying := air_s > 0.0
	var traction := GRAVITY * profile.grip * road.grip(distance_m)
	var forward := _engine(dt, command, traction)
	# Boost adds thrust independently so a full tank never removes steering grip.
	var thrust := BOOST_MPS2 * clampf(command.throttle, 0, 1) if boost else 0.0
	if flying:
		# Wheels in the air neither push nor steer. The road still bends away below.
		lateral_mps -= road.curvature(distance_m) * speed_mps * speed_mps * dt
	else:
		var pull := GRAVITY * road.grade(distance_m)
		draft = _draft_behind(others)
		var tow := DRAFT_MPS2 * draft * clampf(command.throttle, 0, 1)
		speed_mps = maxf(0, speed_mps + dt * (forward + thrust + tow - pull))
		_turn(dt, road.curvature(distance_m), traction, forward, command)
		_drift(dt, road.curvature(distance_m), command)
		lateral_mps += dt * road.weather.wind(distance_m, time_s) * smoothstep(8.0, 30.0, speed_mps)
	offset_m += lateral_mps * dt
	distance_m += speed_mps * dt
	_rise_and_fall(dt, road)
	if reset_s > 0:
		return
	if road.at_pumps(distance_m, offset_m):
		nitro_s = minf(CAPACITY_S, nitro_s + dt * CAPACITY_S * PUMP_RATE)
	_island(dt, road, command.steer)
	var limit := road.rail_at(distance_m, offset_m)
	var side := signf(offset_m)
	if reset_s == 0.0 and absf(offset_m) + _nose_reach(side) > limit:
		# Where the road gets narrower the rail comes towards the car.
		var closing := speed_mps * (limit - road.rail_at(distance_m + 1.0, offset_m)) > 0.4
		_rail(dt, road, command.steer * side > 0.3, side, limit, closing)
	if reset_s == 0 and not command.nitro:
		nitro_s = minf(CAPACITY_S, nitro_s + dt * CAPACITY_S / REFILL_S)


## Follow the road up and down. Where it falls away faster than the car can, or where it
## is missing, the car flies.
func _rise_and_fall(dt: float, road: TrackQuery) -> void:
	var slope := road.grade(distance_m) * speed_mps
	var hole := road.over_gap(distance_m)
	climb_mps -= GRAVITY * dt
	lift_m += (climb_mps - slope) * dt
	if hole:
		air_s += dt
		if lift_m < -LOST_M:
			_fall()
		return
	if lift_m < -EDGE_M and air_s > 0.0:
		_fall()
		return
	if lift_m > 0.0:
		air_s += dt
		return
	if air_s > FLIGHT_S:
		landing_mps = maxf(landing_mps, slope - climb_mps)
	lift_m = 0.0
	climb_mps = slope
	air_s = 0.0


func _fall() -> void:
	_crash(speed_mps, 0.0)
	wreck_over = true


## The pull of the closest car straight ahead.
func _draft_behind(others: Array[VehicleController]) -> float:
	if speed_mps < DRAFT_FROM_MPS:
		return 0.0
	var best := 0.0
	for other in others:
		var gap := other.distance_m - distance_m - CAR_LENGTH
		if gap < -CAR_LENGTH * 0.5 or gap > DRAFT_M or other.speed_mps < DRAFT_FROM_MPS:
			continue
		var aside := absf(other.offset_m - offset_m)
		var strength := (1.0 - maxf(gap, 0.0) / DRAFT_M) * (1.0 - aside / DRAFT_WIDE_M)
		if other != self:
			best = maxf(best, strength)
	return sqrt(best)


## What a drift is worth: the longer the tail is out in a bend, the more nitro.
func _drift(dt: float, curvature: float, command: DrivingCommand) -> void:
	var into_bend := steer * curvature > 0.0 and absf(curvature) > DRIFT_BEND
	drifting = drift_amount > DRIFT_FROM and into_bend and speed_mps > 12.0
	if drifting:
		_drift_rest_s = DRIFT_REST_S
		drift_m += speed_mps * dt
		if not boost:
			nitro_s = minf(CAPACITY_S, nitro_s + dt * DRIFT_FILL * drift_amount)
	else:
		_drift_rest_s = maxf(0.0, _drift_rest_s - dt)
		if _drift_rest_s == 0.0:
			drift_m = 0.0
	if not command.handbrake:
		speed_mps = maxf(0.0, speed_mps - dt * DRIFT_SCRUB * drift_amount)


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
	heading += steer * drift_amount * 0.28 * profile.tail_slide + shunt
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


## How much further out the front corner is than the flank while the nose points at the rail.
func _nose_reach(side: float) -> float:
	return clampf(sin(yaw * side) * CAR_LENGTH * 0.5, 0.0, NOSE_REACH_M)


## The metal meets the rail. `pressed` is true while the driver steers into it.
## `side` is where the rail is seen from the car, `limit` how far the car can go that way.
func _rail(
	dt: float, road: TrackQuery, pressed: bool, side: float, limit: float, closing := false
) -> void:
	offset_m = side * (limit - _nose_reach(side))
	var hit := maxf(0.0, lateral_mps * side)
	var fast := speed_mps >= OVER_SPEED_MPS and hit >= OVER_ANGLE_MPS
	if hit < SCRAPE_MPS:
		# Held against the rail the car stays there, throws sparks and loses speed. The
		# rail does not steer it away.
		if (hit > 0.0 or closing) and speed_mps > 3.0:
			_report(0.8, Vector2(side * CAR_WIDTH * 0.5, 0))
			speed_mps = maxf(0.0, speed_mps - SCRAPE_DRAG * dt)
			lateral_mps = 0.0
		return
	_report(hit, Vector2(side * CAR_WIDTH * 0.5, 0))
	if (fast or hit >= OVER_MPS) and road.open_edge(distance_m, offset_m):
		# At speed and at an angle the car breaks through the rail and goes down the drop.
		_crash(speed_mps, side * maxf(hit * 0.6, OVER_CARRY_MPS))
		wreck_over = true
	elif hit >= IMPACT_MPS:
		# The rail throws the wreck back towards the road.
		_crash(speed_mps, -lateral_mps * 0.5)
	else:
		# The rail throws the car back, scrubs speed and turns the nose to the road. A
		# driver who keeps steering into it is thrown back much less.
		speed_mps = maxf(0, speed_mps - hit * 0.9)
		_knock(-side * hit * (0.2 if pressed else 0.6))
		lateral_mps *= -0.12 if pressed else -0.35


## The island between the road and a rest stop. Along its sides it is a rail, its ends stop
## a car that hits them head on.
func _island(dt: float, road: TrackQuery, turning: float) -> void:
	const DEEP_M := 0.9
	var island := road.island_at(distance_m + CAR_LENGTH * 0.5)
	if island == Vector2.ZERO or lift_m > 1.0:
		return
	var near := offset_m + CAR_WIDTH * 0.5 - island.x
	var far := island.y - (offset_m - CAR_WIDTH * 0.5)
	if near <= 0.0 or far <= 0.0:
		return
	var side := 1.0 if near < far else -1.0
	var limit := island.x - CAR_WIDTH * 0.5 if side > 0.0 else -(island.y + CAR_WIDTH * 0.5)
	if minf(near, far) < DEEP_M:
		_rail(dt, road, turning * side > 0.3, side, limit)
	elif speed_mps > ISLAND_CRASH_MPS:
		_crash(2.0, -side * 3.0)
	else:
		_report(speed_mps, Vector2(0, CAR_LENGTH * 0.5))
		offset_m = side * limit
		speed_mps = 0.0
		lateral_mps = 0.0


## Wreck the car. It stands still for the race: its station and lane do not change until
## the reset. What is seen of it keeps part of the given motion and slides on.
func _crash(forward: float, sideways: float) -> void:
	crashes += 1
	hit_mps = maxf(hit_mps, WRECK_MPS)
	steering_hold = 0
	drift_amount = 0
	drift_m = 0.0
	drifting = false
	draft = 0.0
	shunt = 0
	reset_s = RESET_S
	wreck_over = false
	wreck_force = clampf((absf(forward) + absf(sideways)) / 45.0, 0.4, 1.0)
	if absf(sideways) > 0.5:
		wreck_side = signf(sideways)
	else:
		wreck_side = 1.0 if crashes % 2 == 1 else -1.0
	wreck_mps = maxf(0, forward) * WRECK_CARRY
	wreck_lateral_mps = sideways * WRECK_CARRY
	wreck_ahead_m = 0
	wreck_aside_m = 0
	speed_mps = 0
	lateral_mps = 0
	boost = false
	lift_m = 0.0
	climb_mps = 0.0
	air_s = 0.0


## The wreck slides away from where the car crashed and loses its speed. The rails keep it
## on the road unless it went over the edge.
func _slide(dt: float, road: TrackQuery) -> void:
	var fade := exp(-dt * WRECK_DRAG)
	wreck_mps *= fade
	wreck_lateral_mps *= fade
	wreck_ahead_m += wreck_mps * dt
	var before := offset_m + wreck_aside_m
	wreck_aside_m += wreck_lateral_mps * dt
	var place := offset_m + wreck_aside_m
	if wreck_over:
		return
	var limit := road.rail_at(distance_m + wreck_ahead_m, place)
	if absf(place) > limit and wreck_lateral_mps * place > 0:
		wreck_lateral_mps *= -0.4
		if absf(before) <= limit:
			wreck_aside_m = signf(place) * limit - offset_m


func _respawn(others: Array[VehicleController], road: TrackQuery) -> void:
	speed_mps = 0
	lateral_mps = 0
	wreck_over = false
	# Nobody can start inside a hole or right in front of it.
	var gap := road.gap_near(distance_m)
	if gap != Vector2i.ZERO and distance_m > gap.x - 90.0 and distance_m < gap.y + 4.0:
		distance_m = gap.y + 4.0
	wreck_ahead_m = 0
	wreck_aside_m = 0
	wreck_mps = 0
	wreck_lateral_mps = 0
	var lanes: Array[float] = []
	for index in range(road.lanes.size()):
		if road.lane_left(index, distance_m, CAR_LENGTH) == INF:
			lanes.append(road.lanes[index])
	lanes.sort_custom(
		func(a: float, b: float) -> bool: return absf(a - offset_m) < absf(b - offset_m)
	)
	for candidate: float in lanes:
		var free := true
		for other in others:
			if (
				other != self
				and absf(other.distance_m - distance_m) < CAR_LENGTH
				and absf(other.offset_m - candidate) < CAR_WIDTH
			):
				free = false
				break
		if free:
			offset_m = candidate
			yaw = 0
			steer = 0
			reset_s = 0
			return
	if distance_m >= CAR_LENGTH:
		distance_m -= CAR_LENGTH
		_respawn(others, road)
	else:
		reset_s = 0.001


func contact(other: VehicleController) -> void:
	if other == self or (reset_s > 0 and other.reset_s > 0):
		return
	if reset_s > 0:
		other._meet_wreck(self)
		return
	if other.reset_s > 0:
		_meet_wreck(other)
		return
	var x := other.offset_m - offset_m
	var z := other.distance_m - distance_m
	if absf(x) >= CAR_WIDTH or absf(z) >= CAR_LENGTH:
		return
	var side := CAR_WIDTH - absf(x) <= CAR_LENGTH - absf(z)
	var direction := 1.0 if (x if side else z) >= 0 else -1.0
	var relative := lateral_mps - other.lateral_mps if side else speed_mps - other.speed_mps
	var closing := relative * direction
	var point := Vector2(direction * CAR_WIDTH * 0.5, z * 0.5)
	if not side:
		point = Vector2(x * 0.5, direction * CAR_LENGTH * 0.5)
	_report(closing, point)
	other._report(closing, -point)
	var share := other.profile.mass_kg / (profile.mass_kg + other.profile.mass_kg)
	# Push the cars apart first. A wreck freezes both, and they must not stay overlapped.
	if side:
		var depth := direction * (CAR_WIDTH - absf(x))
		offset_m -= depth * share
		other.offset_m += depth * (1.0 - share)
	elif z >= 0:
		# Only the trailing vehicle moves, so a contact never awards progress.
		distance_m = maxf(0, other.distance_m - CAR_LENGTH)
	else:
		other.distance_m = maxf(0, distance_m - CAR_LENGTH)
	if closing >= WRECK_MPS:
		# Both wrecks leave with their common motion, so they slide on together.
		var mass := profile.mass_kg + other.profile.mass_kg
		var forward := (
			(speed_mps * profile.mass_kg + other.speed_mps * other.profile.mass_kg) / mass
		)
		var sideways := (
			(lateral_mps * profile.mass_kg + other.lateral_mps * other.profile.mass_kg) / mass
		)
		_crash(forward, sideways)
		other._crash(forward, sideways)
		return
	var hit := maxf(closing, 0)
	var impact := hit * (1.0 + BOUNCE) * direction
	if side:
		lateral_mps -= impact * share
		other.lateral_mps += impact * (1.0 - share)
		# A sideswipe scrubs speed and turns both noses away from the contact.
		speed_mps = maxf(0, speed_mps - hit * 0.25 * share)
		other.speed_mps = maxf(0, other.speed_mps - hit * 0.25 * (1.0 - share))
		_knock(-direction * hit * share)
		other._knock(direction * hit * (1.0 - share))
	else:
		# The car behind loses what the car ahead gains.
		speed_mps = maxf(0, speed_mps - impact * share)
		other.speed_mps = maxf(0, other.speed_mps + impact * (1.0 - share))
		# An off-centre hit throws the cars apart and swings both tails out.
		var apart := clampf(x / CAR_WIDTH, -1, 1) * hit
		lateral_mps -= apart * 0.45 * share
		other.lateral_mps += apart * 0.45 * (1.0 - share)
		var swing := -apart * direction
		_knock(swing * share * (1.0 if direction < 0 else 0.5))
		other._knock(swing * (1.0 - share) * (1.0 if direction > 0 else 0.5))


## Run into a wreck that still slides on the road. The wreck is solid where it is seen,
## but it never wrecks another car: this car is held back or pushed aside and drives on.
func _meet_wreck(wreck: VehicleController) -> void:
	if wreck.wreck_over:
		return
	var x := wreck.offset_m + wreck.wreck_aside_m - offset_m
	var z := wreck.distance_m + wreck.wreck_ahead_m - distance_m
	if absf(x) >= CAR_WIDTH or absf(z) >= CAR_LENGTH:
		return
	var away := -1.0 if x >= 0 else 1.0
	if CAR_WIDTH - absf(x) <= CAR_LENGTH - absf(z):
		# Alongside: this car is pushed clear and loses a little speed.
		var closing := maxf(0, (lateral_mps - wreck.wreck_lateral_mps) * -away)
		_report(minf(closing, IMPACT_MPS), Vector2(-away * CAR_WIDTH * 0.5, z * 0.5))
		offset_m += away * (CAR_WIDTH - absf(x))
		lateral_mps = wreck.wreck_lateral_mps + away * maxf(1.0, closing * BOUNCE)
		speed_mps = maxf(0, speed_mps - closing * 0.25)
		_knock(away * closing * 0.5)
	elif z >= 0:
		# From behind: this car is held back to the pace of the wreck and nudged aside.
		var closing := maxf(0, speed_mps - wreck.wreck_mps)
		_report(minf(closing, IMPACT_MPS), Vector2(x * 0.5, CAR_LENGTH * 0.5))
		distance_m = maxf(0, distance_m + z - CAR_LENGTH)
		speed_mps = minf(speed_mps, wreck.wreck_mps)
		lateral_mps += away * minf(closing, 12.0) * 0.25


func _report(strength: float, point: Vector2) -> void:
	if strength > hit_mps:
		hit_mps = strength
		hit_at = point


func _knock(strength: float) -> void:
	shunt = clampf(shunt + strength * 0.09, -0.6, 0.6)
