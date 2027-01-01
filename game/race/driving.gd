extends Node3D

const Rush := preload("res://vehicles/effects/nitro_trails.gd")
const Ink := preload("res://vehicles/effects/nitro_ink.gd")
const Preview := preload("res://vehicles/models/preview_car.gd")
const Skids := preload("res://vehicles/effects/skid_marks.gd")
const Marks := preload("res://camera/speed_marks.gd")
const Sparks := preload("res://vehicles/effects/impact_sparks.gd")
# A wreck of the player turns to slow motion and dark at once, within this share of the
# reset, until the car stands on the road again. The rules count race time, so the reset
# still costs exactly one second, and the rivals slow down just the same.
const SLOW_WITHIN := 0.08
const SLOW_PACE_CRASH := 0.3
# The wreck is seen through this much darkness. It closes from the second share on.
const WRECK_DARK := 0.42
const CLOSE_FROM := 0.62
const RAIL_GIVE_M := 0.16
const TUMBLE_PIVOT_M := 0.6
# From the middle of the car to an axle.
const AXLE_REACH_M := 1.33
# The tumble ends after this share of the reset, then the wreck lies still and slides.
const TUMBLE_S := 0.8
# Where a wreck comes to rest, as extra roll and turn: on its roof, on its side, on its wheels.
const TUMBLE_REST: Array[Vector2] = [Vector2(0.0, 0.6), Vector2(PI, 1.1), Vector2(1.75, -0.7)]
# How far a wreck falls below the road by its reset when it went over the edge.
const FALL_M := 30.0
const CAMERA_SHIFT_M := 1.25
const CAMERA_ROLL := deg_to_rad(3.4)
const CAMERA_DIP_M := 0.17
const CAMERA_TILT := deg_to_rad(0.9)
const CAMERA_FOV_GAIN := 9.0
const CAMERA_PULL_M := 0.25
# The contact car is a test partner, not one of the cars on offer.
const CONTACT_PAINT := Color("1d3a6b")

# Created in _ready: a scene that inherits this one replaces the script instance.
var skids: Skids
var trails: Rush
var ink: Ink
var marks: Marks
var sparks: Sparks
var sounds: CarSounds
var impacts: ImpactSounds
## How hard the player was just hit, from 0 to 1. It drives the shake and the flash.
var jolt := 0.0
## How dark the picture is for the player's own wreck, from 0 to 1. It clears after the reset.
var blackout := 0.0
## Pace of time while the player's car is wrecked. 1 is normal.
var crash_pace := 1.0
## The crashes already shown for each car, so each wreck marks the rail once.
var wrecks := {}
## Marks on each car's body from contacts: left, right, front and rear, each from 0 to 1.
var scuffs := {}
## The chase camera can lag behind a lane change, lean into it and widen its view under
## nitro. Its mount stays behind the car and these limits keep the road in the picture.
var dynamic_camera := false
## x: how far the camera hangs back sideways, y: how wide it has opened, both -1 to 1.
var camera_sway := Vector2.ZERO
## How far the camera has sunk into a bend, from 0 to 1.
var camera_dip := 0.0
## How far the camera hangs below its mount after a landing, and how fast it moves.
var camera_sag := 0.0
var camera_fall_mps := 0.0
var dust: LandingDust
## The springs of each car. They move the body in the picture and nothing else.
var springs: Dictionary[VehicleController, Suspension] = {}
## The cars on offer. The player drives the selected one.
var vehicles: Array[VehicleDefinition] = VehicleCatalog.new().all()
var player_wheels: ShaderMaterial
var partner_wheels: ShaderMaterial
var selected := 0
var driver: VehicleController
var partner: VehicleController
## Where the player's commands come from: a function that returns a DrivingCommand. Set
## it before the scene enters the tree to drive with something else than the keyboard.
var read_controls: Callable = KeyboardInput.read
var has_contact_car := true
var contact_test := false
var paused := false
var finished := false
var boost_focus := 0.0
var _camera_mount: Transform3D
var _camera_fov := 0.0
var _camera_moved := false

@onready var course: CourseView = $Course
@onready var road := course.road
@onready var route := course.route


func _ready() -> void:
	KeyboardInput.bind_keys()
	_camera_mount = $Car/Camera.transform
	_camera_fov = $Car/Camera.fov
	skids = Skids.new()
	trails = Rush.new()
	marks = Marks.new()
	sparks = Sparks.new()
	add_child(sparks)
	sounds = CarSounds.new()
	add_child(sounds)
	impacts = ImpactSounds.new()
	add_child(impacts)
	var window := get_window()
	var screen := DisplayServer.screen_get_size(window.current_screen)
	window.min_size = DisplayRules.minimum(screen)
	window.size_changed.connect(_size_view, CONNECT_DEFERRED)
	_size_view()
	window.msaa_3d = Viewport.MSAA_4X
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("47cee6")
	$HUD/Panel/Nitro.add_theme_stylebox_override("fill", fill)
	window.focus_exited.connect(_pause)
	# The picture is drawn between two steps of the simulation. The world stands still and
	# the effects jump from place to place, so they stay out of that.
	course.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for effect: Node in [sparks, marks, skids]:
		effect.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	course.build()
	dust = LandingDust.new()
	dust.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(dust)
	$Car/Shell.add_child(trails)
	ink = Ink.new()
	$Car/Shell.add_child(ink)
	add_child(marks)
	add_child(skids)
	partner_wheels = Preview.build($Partner, CONTACT_PAINT, true)
	_restart()


func _size_view() -> void:
	var window := get_window()
	window.min_size = DisplayRules.required(
		window.size, DisplayServer.screen_get_size(window.current_screen)
	)
	window.scaling_3d_scale = 1.0
	window.content_scale_size = window.size.max(window.min_size)
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT


func _pause() -> void:
	for action in ["throttle", "brake", "left", "right", "nitro", "handbrake"]:
		Input.action_release(action)
	paused = true


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var pick: int = event.keycode - KEY_1
	if pick >= 0 and pick < mini(vehicles.size(), 9):
		selected = pick
		_restart()
		return
	match event.keycode:
		KEY_C:
			if has_contact_car:
				contact_test = not contact_test
				_restart()
		KEY_ENTER:
			_restart()
		KEY_ESCAPE:
			paused = not paused
		KEY_Q:
			if paused or finished:
				QuietExit.leave(get_tree())


func _restart() -> void:
	boost_focus = 0.0
	jolt = 0.0
	blackout = 0.0
	crash_pace = 1.0
	wrecks.clear()
	scuffs.clear()
	course.mend_rails()
	# Nothing of the last run may linger in the picture: sway, lean, zoom or shake.
	camera_sway = Vector2.ZERO
	camera_dip = 0.0
	camera_sag = 0.0
	camera_fall_mps = 0.0
	if dust:
		dust.clear()
	$Car/Camera.transform = _camera_mount
	$Car/Camera.fov = _camera_fov
	$Car/Camera.h_offset = 0.0
	$Car/Camera.v_offset = 0.0
	springs.clear()
	sparks.clear()
	skids.clear()
	driver = VehicleController.new(vehicles[selected])
	sounds.fit(vehicles[selected])
	impacts.clear()
	player_wheels = Preview.racer($Car/Shell, vehicles[selected])
	ink.fit(vehicles[selected].body)
	driver.offset_m = road.lanes[1]
	partner = VehicleController.new(vehicles[0])
	partner.offset_m = road.lanes[mini(2, road.lanes.size() - 1)]
	partner.distance_m = 12.0
	paused = false
	finished = false
	_refresh()
	$Car.reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if not paused and not finished:
		var controls: DrivingCommand = read_controls.call()
		_set_crash_pace(delta)
		_step(delta * crash_pace, controls)
		_show_hits(delta * crash_pace)
		sounds.drive(delta, driver, controls)
		_echo()
		var target := smoothstep(8, 36, driver.speed_mps) if driver.boost else 0.0
		boost_focus = move_toward(boost_focus, target, delta * (6.0 if driver.boost else 3.5))
		finished = _is_finished()
		_refresh()
		skids.record(
			route.pose, driver, $Car/Shell.rotation.y, controls.handbrake or driver.drifting
		)
	else:
		_rest_sounds(delta)
		if finished and not paused:
			_roll_out(delta)
		_refresh()


## Slow motion for the end of the player's own wreck, and a quick return to full pace.
func _set_crash_pace(delta: float) -> void:
	if driver.reset_s > 0.0:
		var done := 1.0 - driver.reset_s / VehicleController.RESET_S
		crash_pace = lerpf(1.0, SLOW_PACE_CRASH, smoothstep(0.0, SLOW_WITHIN, done))
	else:
		crash_pace = move_toward(crash_pace, 1.0, delta * 2.8)


## Advance the simulation by one tick. A race replaces the free drive here.
func _step(delta: float, controls: DrivingCommand) -> void:
	if contact_test and partner.distance_m < road.length_m:
		var command := DrivingCommand.new()
		command.throttle = clampf((22.0 - partner.speed_mps) * 0.4, 0, 1)
		command.steer = clampf((road.lanes[2] - partner.offset_m) * 0.22, -1, 1)
		partner.advance(delta, command, road, [driver])
		driver.advance(delta, controls, road, [partner])
		driver.contact(partner)
	else:
		driver.advance(delta, controls, road)


## What the picture does after the finish. The free drive just stops.
func _roll_out(_delta: float) -> void:
	pass


## Pause and finish leave only the music.
func _rest_sounds(delta: float) -> void:
	sounds.rest(delta)


## The tunnel answers. The echo swells at the portals instead of switching on.
func _echo() -> void:
	var tunnel := road.nearest_tunnel(driver.distance_m)
	var into := smoothstep(tunnel.x - 6.0, tunnel.x + 14.0, driver.distance_m)
	var depth := into * (1.0 - smoothstep(tunnel.y - 14.0, tunnel.y + 6.0, driver.distance_m))
	if tunnel.y <= tunnel.x:
		depth = 0.0
	var bus := AudioServer.get_bus_index(CarSounds.BUS)
	var reverb := AudioServer.get_bus_effect(bus, 0) as AudioEffectReverb
	reverb.wet = 0.32 * depth
	AudioServer.set_bus_effect_enabled(bus, 0, depth > 0.0)


## Every car whose hits are shown.
func _cars() -> Array[VehicleController]:
	var cars: Array[VehicleController] = [driver]
	if contact_test:
		cars.append(partner)
	return cars


func _show_hits(delta: float) -> void:
	jolt = move_toward(jolt, 0.0, delta * 2.5)
	if driver.reset_s > 0.0:
		var done := 1.0 - driver.reset_s / VehicleController.RESET_S
		# Dark from the hit on, but the tumbling car stays visible until the end.
		blackout = WRECK_DARK * smoothstep(0.0, SLOW_WITHIN, done)
		blackout = lerpf(blackout, 0.93, smoothstep(CLOSE_FROM, 0.98, done))
	else:
		blackout = move_toward(blackout, 0.0, delta * 2.0)
	impacts.advance(delta)
	sparks.advance(delta)
	dust.advance(delta)
	# The camera hangs on a soft spring. A landing pushes it down, then it comes back up.
	camera_fall_mps += (-camera_sag * 90.0 - camera_fall_mps * 11.0) * delta
	camera_sag = clampf(camera_sag + camera_fall_mps * delta, -0.38, 0.2)
	for car in _cars():
		var spring := _spring(car)
		if car.landing_mps > 0.0:
			_show_landing(car)
		spring.advance(delta, car, road.curvature(car.distance_m))
		if car.hit_mps > 0.0:
			var place := route.pose(car.distance_m + car.hit_at.y, car.offset_m + car.hit_at.x)
			var wrecked := car.crashes > int(wrecks.get(car, 0))
			sparks.show_hit(car, place, wrecked, car == driver)
			impacts.hit(car, road, place.origin, wrecked)
			# Scraping along a rail reports a faint hit every tick. It must not pump the springs.
			if car.hit_mps >= 1.0:
				spring.hit(car.hit_mps, car.hit_at, car.yaw)
			if car == driver and car.hit_mps >= 1.0:
				jolt = maxf(jolt, clampf(car.hit_mps / VehicleController.WRECK_MPS, 0.15, 1.0))
			_scuff(car)
			car.hit_mps = 0.0
		if car.crashes > int(wrecks.get(car, 0)):
			wrecks[car] = car.crashes
			# A wreck at the rail leaves it bent, or torn open where the car went over.
			if (
				absf(car.offset_m)
				>= road.rail_at(car.distance_m, car.offset_m) - VehicleController.NOSE_REACH_M - 0.1
			):
				course.break_rail(car.distance_m, car.offset_m, car.wreck_over)


## Leave a mark on the side of the body that was hit. Marks are cosmetic and stay until
## the next race.
func _scuff(car: VehicleController) -> void:
	var marks: Vector4 = scuffs.get(car, Vector4.ZERO)
	var gain := clampf(car.hit_mps / VehicleController.WRECK_MPS, 0.1, 1.0) * 0.5
	if absf(car.hit_at.x) >= VehicleController.CAR_WIDTH * 0.5 - 0.01:
		marks += Vector4(gain, 0, 0, 0) if car.hit_at.x < 0.0 else Vector4(0, gain, 0, 0)
	else:
		marks += Vector4(0, 0, gain, 0) if car.hit_at.y > 0.0 else Vector4(0, 0, 0, gain)
	scuffs[car] = marks.clampf(0.0, 1.0)


func _spring(vehicle: VehicleController) -> Suspension:
	if not springs.has(vehicle):
		springs[vehicle] = Suspension.new()
	return springs[vehicle]


## The soft shadow lies on the road. A tumbling car must not carry it through the air.
func _ground_shadow(node: Node3D, vehicle: VehicleController) -> void:
	var shadow := node.get_node_or_null("Contact") as Node3D
	if shadow:
		shadow.visible = vehicle.reset_s <= 0.0 and vehicle.lift_m < 0.25


func _roll(wheels: ShaderMaterial, vehicle: VehicleController) -> void:
	wheels.set_shader_parameter("travel", vehicle.distance_m)
	wheels.set_shader_parameter("pace", vehicle.speed_mps)


func _wheel_angle(vehicle: VehicleController) -> float:
	var turn := vehicle.steer if vehicle.reset_s == 0 else 0.0
	return -turn * deg_to_rad(lerpf(29, 9, smoothstep(0, 55, vehicle.speed_mps)))


## A wrecked car is thrown up and tumbles about all three axes while it slides on. It comes
## to rest on its roof, on its side or on its wheels, and the reset puts it upright.
func _tumble(vehicle: VehicleController) -> Transform3D:
	if vehicle.reset_s <= 0.0:
		return Transform3D.IDENTITY
	var done := 1.0 - vehicle.reset_s / VehicleController.RESET_S
	var flight := minf(done / TUMBLE_S, 1.0)
	var eased := 1.0 - pow(1.0 - flight, 2.0)
	var force := vehicle.wreck_force
	var rest: Vector2 = TUMBLE_REST[vehicle.crashes % TUMBLE_REST.size()]
	var roll := (TAU * (2.0 if force > 0.7 else 1.0) + rest.x) * eased * vehicle.wreck_side
	# The body turns about its middle, is thrown clear of the road and rests on its side.
	var lift := sin(flight * PI) * (0.9 + 1.5 * force) + 0.45 * absf(sin(roll))
	var spring := _spring(vehicle)
	var pitch := sin(flight * PI) * 1.2 * force * spring.lead
	if spring.from_side:
		# The struck axle leaves the road first. The other one stays down until the body
		# has risen far enough to carry it along.
		var rise := sin(pow(flight, 0.72) * PI) * 1.2 * force
		pitch = minf(rise, asin(minf(lift / AXLE_REACH_M, 1.0))) * spring.lead
	var turned := Basis(Vector3.UP, (TAU + rest.y) * eased * -vehicle.wreck_side)
	turned = turned * Basis(Vector3.RIGHT, pitch)
	turned = turned * Basis(Vector3.BACK, roll)
	if vehicle.wreck_over:
		# Over the edge it keeps falling instead of coming back down on the road.
		lift = sin(minf(done, 0.5) * PI) * (0.9 + 1.5 * force)
		lift -= FALL_M * pow(maxf(0.0, done - 0.3), 2.0)
	var middle := Vector3(0, TUMBLE_PIVOT_M, 0)
	return Transform3D(turned, middle + Vector3(0, lift, 0)) * Transform3D(Basis(), -middle)


func _is_finished() -> bool:
	return driver.distance_m >= road.length_m and driver.reset_s == 0


## The turn a body may show without a corner reaching into the car beside it. The contact
## shape does not turn, so the picture gives way while the cars are close.
func _clear_turn(vehicle: VehicleController, angle: float) -> float:
	var room := INF
	for other in _cars():
		if other == vehicle or other.wreck_over:
			continue
		# A wreck counts where it is seen.
		var ahead := other.distance_m + other.wreck_ahead_m - vehicle.distance_m
		if absf(ahead) < VehicleController.CAR_LENGTH:
			room = minf(room, absf(other.offset_m + other.wreck_aside_m - vehicle.offset_m))
	# The rail gives a little where a corner digs in, but the car does not reach through it.
	var spare := room - VehicleController.CAR_WIDTH
	var rail := road.rail_at(vehicle.distance_m, vehicle.offset_m)
	if absf(vehicle.offset_m) <= rail:
		spare = minf(spare, rail - absf(vehicle.offset_m) + RAIL_GIVE_M)
	spare /= VehicleController.CAR_LENGTH * 0.5
	var limit := asin(clampf(spare, 0.0, 1.0))
	return clampf(angle, -limit, limit)


func _place(node: Node3D, vehicle: VehicleController) -> void:
	var spring := _spring(vehicle)
	# A wreck is shown where it slid to. For the race it stays where it crashed.
	var pose := route.pose(
		vehicle.distance_m + vehicle.wreck_ahead_m, vehicle.offset_m + vehicle.wreck_aside_m
	)
	pose *= _flight(vehicle)
	pose = pose.rotated_local(Vector3.UP, _clear_turn(vehicle, -vehicle.yaw)) * _tumble(vehicle)
	node.transform = pose * spring.body()
	spring.set_wheels(node, _wheel_angle(vehicle))
	_ground_shadow(node, vehicle)
	_light_car(node, vehicle)


## How a car in the air stands to the road below: lifted, with the nose along its flight.
func _flight(vehicle: VehicleController) -> Transform3D:
	if vehicle.air_s <= 0.0:
		return Transform3D.IDENTITY
	var climb := atan2(vehicle.climb_mps, maxf(vehicle.speed_mps, 10.0))
	var pitch := climb - asin(road.grade(vehicle.distance_m))
	var share := smoothstep(0.0, 0.2, vehicle.air_s) * 0.7
	var up := Vector3.UP * maxf(vehicle.lift_m, -3.0)
	return Transform3D(Basis(Vector3.RIGHT, pitch * share), up)


## The springs take the blow, dust flies, and the camera sinks with the player's car.
func _show_landing(car: VehicleController) -> void:
	var strength := clampf(car.landing_mps / 8.0, 0.0, 1.0)
	_spring(car).land(car.landing_mps)
	if car.landing_mps > 1.2:
		var place := route.pose(car.distance_m, car.offset_m)
		dust.burst(place, car.speed_mps, strength)
		impacts.land(car, place.origin)
		if car == driver:
			camera_fall_mps -= car.landing_mps * 0.42
			jolt = maxf(jolt, 0.2 + 0.35 * strength)
	car.landing_mps = 0.0


func _aim_camera() -> void:
	var camera: Camera3D = $Car/Camera
	if not dynamic_camera:
		# The fixed camera is never touched, so its mount stays exact.
		if _camera_moved:
			_camera_moved = false
			camera_sway = Vector2.ZERO
			camera_dip = 0.0
			camera.transform = _camera_mount
			camera.fov = _camera_fov
		return
	_camera_moved = true
	var steady := finished or driver.reset_s > 0.0
	var side := 0.0 if steady else clampf(driver.lateral_mps / 9.0, -1.0, 1.0)
	var open := 0.0 if steady else boost_focus
	var step := 0.0 if paused else get_physics_process_delta_time()
	camera_sway = camera_sway.lerp(Vector2(side, open), 1.0 - exp(-step * 5.0))
	# It sinks into a bend a little later than it swings out, and rises again on the exit.
	camera_dip = lerpf(camera_dip, absf(camera_sway.x), 1.0 - exp(-step * 3.0))
	# The camera hangs back, so the car moves towards the side it steers to.
	var mount := _camera_mount
	mount.origin += Vector3(
		-camera_sway.x * CAMERA_SHIFT_M,
		-camera_dip * CAMERA_DIP_M + camera_sag + 0.72 * maxf(driver.lift_m, 0.0),
		camera_sway.y * CAMERA_PULL_M
	)
	camera.transform = mount
	camera.rotation.y = atan(mount.origin.x / mount.origin.z) * 0.5
	camera.rotation.x += camera_dip * CAMERA_TILT
	camera.rotation.z = -camera_sway.x * CAMERA_ROLL
	camera.fov = _camera_fov + CAMERA_FOV_GAIN * camera_sway.y


## Tell a car's paint where it is, so it mirrors the sun, street lamps and tunnel lamps.
func _light_car(node: Node3D, vehicle: VehicleController) -> void:
	var body := node.get_node_or_null("Body") as MeshInstance3D
	if body == null:
		return
	var paint := body.material_override as ShaderMaterial
	var lighting := course.car_lighting()
	for key: String in lighting:
		paint.set_shader_parameter(key, lighting[key])
	paint.set_shader_parameter("scuffs", scuffs.get(vehicle, Vector4.ZERO))
	paint.set_shader_parameter("station", vehicle.distance_m)
	paint.set_shader_parameter("lateral", vehicle.offset_m)


## The flames light the tail of the car they push.
func _heat(node: Node3D, glow: float) -> void:
	var body := node.get_node_or_null("Body") as MeshInstance3D
	if body:
		(body.material_override as ShaderMaterial).set_shader_parameter("nitro_glow", glow)


func _refresh() -> void:
	_roll(player_wheels, driver)
	_roll(partner_wheels, partner)
	# The camera rides the road frame while the chassis turns into the lane change.
	$Car.transform = route.pose(driver.distance_m, driver.offset_m)
	_aim_camera()
	course.station_m = driver.distance_m
	course.update_view(driver.time_s, $Car, $Car/Camera)
	_light_car($Car/Shell, driver)
	# The mount stays fixed. A hit only shifts the picture for a moment.
	var shake := 0.2 * jolt * jolt
	# Very high speed and nitro make the picture tremble slightly.
	if not paused and not finished:
		shake += 0.012 * smoothstep(62.0, 88.0, driver.speed_mps) + 0.016 * boost_focus
	$Car/Camera.h_offset = shake * sin(driver.time_s * 71.0)
	$Car/Camera.v_offset = shake * sin(driver.time_s * 53.0 + 1.3)
	$HUD/Flash.color.a = maxf(0.5 * jolt * jolt, blackout)
	_update_steering()
	var boosting := driver.boost and not finished
	trails.level(_spring(driver).body())
	trails.update_effect(boosting, driver.time_s, driver.speed_mps)
	_heat($Car/Shell, trails.glow(driver.time_s))
	ink.draw_ink(trails.power, trails.flare, driver.time_s)
	marks.draw_marks(route.pose, driver, boosting)
	var blur := smoothstep(10, 55, driver.speed_mps) + 0.32 * smoothstep(55, 95, driver.speed_mps)
	$HUD/Edges.material.set_shader_parameter("boost_focus", boost_focus)
	$HUD/Edges.visible = (blur > 0 or boost_focus > 0) and not paused and not finished
	$HUD/Edges.material.set_shader_parameter("intensity", blur)
	$Partner.visible = contact_test and partner.distance_m < road.length_m
	if $Partner.visible:
		_place($Partner, partner)
	_refresh_hud()


func _refresh_hud() -> void:
	var status := "NITRO   %.1f s" % driver.nitro_s
	if paused:
		status = "PAUSED     Esc  Resume     Q  Quit"
	elif finished:
		status = "FINISH     Enter  Retry     Q  Quit"
	elif driver.reset_s > 0:
		status = "RESET   %.1f s" % driver.reset_s
	elif driver.boost:
		status = "BOOST   %.1f s" % driver.nitro_s
	$HUD/Panel/Info.text = (
		"%s\n%s     %d km/h     %d m left     %.2f s\n%s"
		% [
			_offer(),
			driver.profile.display_name.to_upper(),
			roundi(driver.speed_mps * 3.6),
			maxi(0, ceili(road.length_m - driver.distance_m)),
			driver.time_s,
			status
		]
	)
	$HUD/Panel/Nitro.value = driver.nitro_s


## The cars on offer with their number keys, for the development panel.
func _offer() -> String:
	var entries := PackedStringArray()
	for index in range(vehicles.size()):
		entries.append("%02d  %s" % [index + 1, vehicles[index].display_name])
	return "       ".join(entries)


func _update_steering() -> void:
	var pace := smoothstep(0, 55, driver.speed_mps)
	var moving := smoothstep(0, 8, driver.speed_mps)
	var turn := driver.steer if driver.reset_s == 0 else 0.0
	var hold_angle := lerpf(9, 16, pace) * driver.steering_hold
	var drift_angle := 11.0 * driver.drift_amount
	var angle := turn * deg_to_rad(4.5 + hold_angle + drift_angle) + 0.4 * driver.yaw
	var limit := deg_to_rad(lerpf(28, 40, driver.drift_amount))
	var facing := _clear_turn(driver, -moving * clampf(angle, -limit, limit))
	var spring := _spring(driver)
	var turned := Transform3D(Basis(Vector3.UP, facing), Vector3.ZERO)
	# The camera stays upright on the road frame. Only the body tumbles.
	# The wreck slides away from the camera, which waits where the car will restart.
	var slid := Vector3(driver.wreck_aside_m, 0, -driver.wreck_ahead_m)
	$Car/Shell.transform = (
		Transform3D(Basis(), slid) * _flight(driver) * _tumble(driver) * turned * spring.body()
	)
	spring.set_wheels($Car/Shell, _wheel_angle(driver))
	_ground_shadow($Car/Shell, driver)
