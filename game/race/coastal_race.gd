extends "res://race/driving.gd"
## Presents one race on the coast. RaceDirector owns the rules, this scene only shows them.

## The player wants to leave the race for the menu around it.
signal menu_requested

const PAPER := Color("f1f3f6")
const SIGNAL := Color("ffc21a")
const STEEL := Color("9aa3ad")
const INK := Color("0a0c10")
const LOSS := Color("ff3b1f")
# After the line time runs at this share of its pace and keeps slowing, so the car glides
# on through the result and never reaches the end of the road.
# Letters count for the name only this long after the finish.
const CALM_S := 0.6
const SLOW_PACE := 0.28
const SLOW_FADE_S := 1.9
# How long the start signal shakes up the picture.
const WAVE_S := 0.75
# So many everyday cars stand ready when the race starts. Building one takes longer than a
# frame, and there are hardly ever more on the road at once.
const TRAFFIC_READY := 6
const ORDINALS: Array[String] = ["1st", "2nd", "3rd", "4th", "5th", "6th"]

var profile: LocalProfile
var race: RaceDirector
var race_seed := 123
## Size of the field besides the player, and how many civilian cars share the road.
## Set both before the scene enters the tree.
var rival_count := 5
var traffic_count := 3
## Set by the selection screen: M leaves a paused or finished race for the menu.
var menu_key := false
var traffic_cars: Array[Node3D] = []
var traffic_wheels: Array[ShaderMaterial] = []
## Which of these nodes shows which civilian car right now.
var traffic_slots: Dictionary[VehicleController, int] = {}
## One per rival, in the order of the race entrants.
var rival_views: Array[RivalPresentation] = []
var calls: RaceCalls
var rock_view: RockView
## Notes hitches when it is asked for, otherwise null.
var ride_log: RideLog
## Null when the player wants the full resolution at any cost.
var picture_scale: PictureScale
## Typing a name for a time that made it into the list, and its place there.
var name_entry := NameEntry.new()
var board_place := -1
var board: BestBoard
## Tells how long the current drift is, or that a car ahead pulls the own one along.
var trick: Label
var trick_glow := 0.0
## The development panel with profile and distance. F1 or --details shows it.
var details := false
## Last place shown, and how much of the change effect is left: above zero after a
## place gained, below zero after a place lost.
var shown_place := 0
var place_kick := 0.0
## Seconds since the player crossed the line, in real time.
var rolled_s := 0.0
var _rules_us := 0


func _ready() -> void:
	has_contact_car = false
	dynamic_camera = true
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="):
			race_seed = argument.trim_prefix("--seed=").to_int()
		details = details or argument == "--details"
	_style_hud()
	$Car/Camera.doppler_tracking = Camera3D.DOPPLER_TRACKING_PHYSICS_STEP
	calls = RaceCalls.new()
	add_child(calls)
	rock_view = RockView.new()
	add_child(rock_view)
	rock_view.landed.connect(_show_rock_landing)
	for index in range(rival_count):
		rival_views.append(RivalPresentation.new(self))
	super()
	$HUD/Map.show_road(road)
	while traffic_cars.size() < TRAFFIC_READY:
		_add_traffic_car()
		traffic_cars[-1].visible = false
	if profile:
		profile.apply_quality(get_window())
		if profile.auto_scale:
			picture_scale = PictureScale.new()
			add_child(picture_scale)
	if RideLog.is_wanted():
		ride_log = RideLog.new(self)
	if FirstLook.is_useful():
		_look_first()
	elif ride_log:
		add_child(ride_log)


## Have everything drawn once before the count starts.
func _look_first() -> void:
	set_physics_process(false)
	var first := FirstLook.new()
	add_child(first)
	await first.prepare(self)
	first.queue_free()
	set_physics_process(true)
	if ride_log:
		add_child(ride_log)


## Choose the track and the cars before the scene enters the tree. Without this call
## the race runs on the coast with the cars of the catalog and the first one for the
## player. A track other than the coast gets a plain view of its road. The id of the
## coast belongs to the built-in definition: other data under that id is refused, as
## the coastal world is built for exactly that road. A refused call changes nothing.
func configure(track: TrackDefinition, field: Array[VehicleDefinition], pick := 0) -> bool:
	if track == null or not track.validation_error().is_empty():
		return false
	if field.is_empty() or pick < 0 or pick >= field.size():
		return false
	for vehicle in field:
		if vehicle == null or not vehicle.validation_error().is_empty():
			return false
	var built_in: CourseView = $Course
	var own_track := built_in.road.definition
	if track.id == own_track.id and track != own_track:
		return false
	vehicles = field
	selected = pick
	if track != own_track:
		var view := CourseView.new()
		if track.landscape:
			view.free()
			view = load(track.landscape).instantiate() as CourseView
		view.name = built_in.name
		view.road = TrackQuery.new(track)
		var place := built_in.get_index()
		remove_child(built_in)
		built_in.free()
		add_child(view)
		move_child(view, place)
	return true


## The cars the player races against. They take turns through the cars on offer,
## starting after the player's, so a field larger than the offer repeats cars in a
## fixed order. The seed decides only how each of them drives.
func _rivals() -> Array[VehicleDefinition]:
	var rivals: Array[VehicleDefinition] = []
	for index in range(rival_count):
		rivals.append(vehicles[(selected + 1 + index) % vehicles.size()])
	return rivals


## One node per civilian car that is on the road at the same time. A long road carries many
## more, so a car that comes on takes over a node that is free. The nodes stay for the next
## race. Returns the nodes that just took over a car.
func _show_traffic() -> Array[int]:
	var fresh: Array[int] = []
	for car: VehicleController in traffic_slots.keys():
		if not race.traffic.cars.has(car):
			traffic_cars[traffic_slots[car]].visible = false
			traffic_slots.erase(car)
	for car in race.traffic.cars:
		if traffic_slots.has(car):
			continue
		var slot := 0
		while traffic_slots.values().has(slot):
			slot += 1
		if slot == traffic_cars.size():
			_add_traffic_car()
		traffic_slots[car] = slot
		traffic_cars[slot].visible = true
		fresh.append(slot)
	return fresh


func _add_traffic_car() -> void:
	var car := Node3D.new()
	add_child(car)
	traffic_cars.append(car)
	# Everyday cars differ in the picture only. They all drive alike.
	# Six racers already light the road. More cones would pass the eight lights
	# an object can take in the Compatibility renderer.
	traffic_wheels.append(EverydayCar.build(car, traffic_cars.size() - 1))


## Flat, slanted lettering in white on dark angled plates, without outline or shadow.
## Hazard yellow marks the position and the start signal.
func _style_hud() -> void:
	$HUD/Pause.offer(menu_key, profile != null)
	$HUD/Pause.chosen.connect(_act_on_pause)
	var lettering := FontVariation.new()
	lettering.base_font = ThemeDB.fallback_font
	lettering.variation_embolden = 0.35
	lettering.variation_transform = Transform2D(Vector2(0.78, 0.24), Vector2(0, 1), Vector2.ZERO)
	lettering.spacing_glyph = 1
	var labels: Array[Node] = [$HUD/Clock, $HUD/Count, $HUD/Banner, $HUD/Gauge/Boost/Caption]
	labels.append_array($HUD/Place.get_children())
	labels.append_array($HUD/Gauge/Pace.get_children())
	labels.append_array($HUD/Result.get_children())
	trick = Label.new()
	trick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	trick.add_theme_font_override("font", lettering)
	trick.add_theme_font_size_override("font_size", 52)
	trick.set_anchors_preset(Control.PRESET_TOP_WIDE)
	trick.offset_top = 170.0
	$HUD.add_child(trick)
	board = BestBoard.new(lettering, 34)
	board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	$HUD/Result.add_child(board)
	$HUD/Result.move_child(board, $HUD/Result/Keys.get_index())
	labels.append_array($HUD/Pause.get_children())
	for label: Label in labels:
		label.add_theme_font_override("font", lettering)
		label.add_theme_color_override("font_color", PAPER)
		label.add_theme_constant_override("outline_size", 0)
		label.add_theme_constant_override("shadow_outline_size", 0)
		label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	$HUD/Place/Rank.add_theme_color_override("font_color", SIGNAL)
	$HUD/Result/Place.add_theme_color_override("font_color", SIGNAL)
	$HUD/Result/Keys.add_theme_color_override("font_color", STEEL)
	for label: Label in [$HUD/Place/Field, $HUD/Gauge/Pace/Unit, $HUD/Gauge/Boost/Caption]:
		label.add_theme_color_override("font_color", STEEL)
	var plates: Array[Panel] = [$HUD/PlacePlate, $HUD/GaugePlate, $HUD/ClockPlate]
	for plate in plates:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(INK, 0.72)
		box.skew = Vector2(0.24, 0.0)
		box.border_color = SIGNAL
		# Yellow marks what the player fights for: the place and the pace.
		box.border_width_left = 0 if plate == $HUD/ClockPlate else 7
		plate.add_theme_stylebox_override("panel", box)
	var backdrop := StyleBoxFlat.new()
	backdrop.bg_color = Color(INK, 0.62)
	$HUD/Map.plate = backdrop
	# The bar keeps the value and the layout. The flame drawn over it shows both.
	for part in ["fill", "background"]:
		$HUD/Gauge/Boost/Nitro.add_theme_stylebox_override(part, StyleBoxEmpty.new())


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		super(event)
	elif name_entry.open:
		_type_name(key)
	elif paused and $HUD/Pause.take(key.keycode):
		_refresh()
	elif key.keycode == KEY_F1:
		details = not details
		_refresh()
	elif key.keycode == KEY_V:
		dynamic_camera = not dynamic_camera
		_refresh()
	elif not _restarts(key.keycode) or finished or race.phase == RaceDirector.Phase.COUNTDOWN:
		super(event)


## Enter and the numbers start over. They lie next to the keys for driving, so on the road
## they do nothing. The pause menu offers the restart.
func _restarts(key: Key) -> bool:
	return key == KEY_ENTER or (key >= KEY_1 and key <= KEY_9)


## Until the name stands, every key belongs to it. The time itself is already saved.
func _type_name(key: InputEventKey) -> void:
	# Whoever still steers across the line does not write into the name.
	var steers := rolled_s < CALM_S and key.unicode > 0
	if not steers or key.keycode == KEY_ENTER:
		name_entry.take(key)
	if not name_entry.open:
		profile.sign_entry(road.definition.id, board_place, name_entry.result())
	if is_inside_tree():
		get_viewport().set_input_as_handled()
	_refresh()


func _restart() -> void:
	name_entry.open = false
	board_place = -1
	var rivals := _rivals()
	var worn: Array[VehicleDefinition] = [vehicles[selected]]
	for index in range(rivals.size()):
		var rival := rivals[index]
		var look := CarBodies.livery(index, rival.paint, worn.has(rival))
		worn.append(rival)
		rival_views[index].fit(rival, look)
	race = RaceDirector.new(road, vehicles[selected], rivals, race_seed, traffic_count)
	calls.reset()
	rock_view.show_race(race.rock_fall, course.rock_kind(), course.rock_paint())
	shown_place = 0
	place_kick = 0.0
	rolled_s = 0.0
	super()
	driver = race.player.vehicle
	_refresh()
	for view in rival_views:
		view.car.reset_physics_interpolation()
	if picture_scale:
		picture_scale.start_race()
	if ride_log:
		ride_log.note("RESTART")


func _physics_process(delta: float) -> void:
	var began := Time.get_ticks_usec()
	super(delta)
	if ride_log:
		ride_log.measure(Time.get_ticks_usec() - began, _rules_us)


func _step(delta: float, controls: DrivingCommand) -> void:
	var began := Time.get_ticks_usec()
	var before := race.phase
	if before == RaceDirector.Phase.COUNTDOWN:
		calls.count(ceili(race.countdown_s))
	race.advance(delta, controls)
	_rules_us = Time.get_ticks_usec() - began
	if race.phase != before:
		if race.phase == RaceDirector.Phase.RACING:
			calls.go()
		else:
			calls.finish()
	for index in range(rival_views.size()):
		rival_views[index].engine.follow(delta, race.entrants[index].vehicle)
	if profile and race.phase == RaceDirector.Phase.FINISHED:
		var time := race.player.finish_s
		board_place = profile.finish(road.definition.id, driver.profile.id, time)
		if board_place >= 0:
			name_entry.start(profile.player_name)


## The car drives on in slow motion while the result is on screen.
func _roll_out(delta: float) -> void:
	rolled_s += delta
	var step := delta * SLOW_PACE * exp(-rolled_s / SLOW_FADE_S)
	race.roll_out(step)
	_show_hits(step)


func _rest_sounds(delta: float) -> void:
	super(delta)
	for view in rival_views:
		view.engine.rest(delta)


func _cars() -> Array[VehicleController]:
	var cars: Array[VehicleController] = []
	for entrant in race.entrants:
		cars.append(entrant.vehicle)
	cars.append_array(race.traffic.cars)
	return cars


func _is_finished() -> bool:
	return race.phase == RaceDirector.Phase.FINISHED


func _refresh_hud() -> void:
	for index in range(rival_views.size()):
		var view := rival_views[index]
		var vehicle := race.entrants[index].vehicle
		_place(view.car, vehicle)
		_roll(view.wheels, vehicle)
		view.show_nitro(vehicle, _spring(vehicle).body())
		_heat(view.car, view.flames.glow(vehicle.time_s))
	rock_view.update_view(road)
	var fresh := _show_traffic()
	for car: VehicleController in traffic_slots:
		var slot := traffic_slots[car]
		_place(traffic_cars[slot], car)
		if fresh.has(slot):
			# It appears here and does not glide over from its last place.
			traffic_cars[slot].reset_physics_interpolation()
		_roll(traffic_wheels[slot], car)
	$HUD/Panel.visible = details
	$HUD/Panel/Info.text = (
		"%s     %d FPS     3D %d%%\n%s     seed %d\n%d m left     nitro %.1f s"
		% [
			_offer(),
			Engine.get_frames_per_second(),
			roundi(get_window().scaling_3d_scale * 100.0),
			driver.profile.display_name.to_upper(),
			race_seed,
			maxi(0, ceili(road.length_m - driver.distance_m)),
			driver.nitro_s
		]
	)
	$HUD/Panel/Nitro.value = driver.nitro_s
	var place := race.rank(race.player)
	_kick_place(place)
	$HUD/Place/Rank.text = str(place)
	$HUD/Place/Suffix.text = ORDINALS[place - 1].right(2).to_upper()
	$HUD/Place/Field.text = "/ %d" % race.entrants.size()
	$HUD/Gauge/Pace/Speed.text = str(roundi(driver.speed_mps * 3.6))
	$HUD/Gauge/Boost/Nitro.value = driver.nitro_s
	var flame: ShaderMaterial = $HUD/Gauge/Boost/Nitro/Flame.material
	flame.set_shader_parameter("level", driver.nitro_s / VehicleController.CAPACITY_S)
	flame.set_shader_parameter("burning", 0.0 if finished else trails.power)
	flame.set_shader_parameter("clock", driver.time_s)
	flame.set_shader_parameter("flare", trails.flare)
	# The whole instrument answers: its edge turns from yellow to the blue of the flame.
	var heat := 0.0 if finished else trails.power
	var rim: StyleBoxFlat = $HUD/GaugePlate.get_theme_stylebox("panel")
	rim.border_color = SIGNAL.lerp(Color("4fb4ff"), heat)
	rim.border_width_left = 7 + roundi(5.0 * heat + 6.0 * trails.flare)
	$HUD/Gauge/Pace/Speed.modulate = Color.WHITE.lerp(Color("a9dcff"), heat)
	var rivals := PackedVector2Array()
	for entrant in race.entrants:
		if entrant != race.player:
			rivals.append(Vector2(entrant.vehicle.distance_m, entrant.vehicle.offset_m))
	$HUD/Map.follow(driver.distance_m, rivals)
	$HUD/Clock.text = RaceTime.text(race.time_s)
	$HUD/Banner.text = _banner()
	_show_trick()
	$HUD/Pause.refresh(paused, profile != null and profile.muted)
	_show_signal()
	# The keys are listed while there is time to read them, not during the race.
	$HUD/Help.visible = paused or race.phase == RaceDirector.Phase.COUNTDOWN
	for part: Control in [$HUD/Gauge, $HUD/GaugePlate, $HUD/Map]:
		part.visible = not finished
	_show_result()


## Drift and slipstream in one line. It fades in and out, so it never flickers.
func _show_trick() -> void:
	const SHORTEST_M := 12.0
	const PULL := 0.45
	var slides := driver.drift_m > SHORTEST_M
	var pulled := driver.draft > PULL and race.phase == RaceDirector.Phase.RACING
	var is_on := (slides or pulled) and not finished and not paused and driver.reset_s == 0.0
	if slides:
		trick.text = "DRIFT  %d M   + NITRO" % roundi(driver.drift_m)
		trick.add_theme_color_override("font_color", SIGNAL)
	elif pulled:
		trick.text = "SLIPSTREAM"
		trick.add_theme_color_override("font_color", PAPER)
	var step := get_physics_process_delta_time() * (6.0 if is_on else 3.0)
	trick_glow = move_toward(trick_glow, 1.0 if is_on else 0.0, step)
	trick.modulate.a = 0.0 if finished or paused else trick_glow


## The picture goes dark while the car rolls on, and three lines say it all: the place,
## the own time and how far away the winner was.
func _show_result() -> void:
	for part: Control in [$HUD/Place, $HUD/PlacePlate, $HUD/Clock, $HUD/ClockPlate]:
		part.visible = not finished
	$HUD/Dim.visible = finished or paused
	$HUD/Result.visible = finished
	if not finished:
		$HUD/Dim.color.a = 0.5
		return
	$HUD/Dim.color.a = 0.68 * smoothstep(0.0, 1.4, rolled_s)
	var place := race.result_rank
	$HUD/Result/Place.text = "WINNER" if place == 1 else ORDINALS[place - 1].to_upper()
	$HUD/Result/Time.text = RaceTime.text(race.player.finish_s)
	$HUD/Result/Gap.text = _gap()
	$HUD/Result/Keys.text = "ENTER  RETRY     %sQ  QUIT" % _menu_hint()
	if name_entry.open:
		$HUD/Result/Keys.text = "TYPE YOUR NAME     ENTER  SAVE"
	_show_board()
	# One line after the other.
	var parts := $HUD/Result.get_children()
	for index in range(parts.size()):
		var shown := smoothstep(0.0, 0.35, rolled_s - 0.25 - 0.18 * index)
		(parts[index] as Control).modulate.a = shown


## The best times of this track. The own one is marked, and its name is open at first.
func _show_board() -> void:
	board.visible = profile != null
	if profile == null:
		return
	var times := profile.board(road.definition.id)
	if name_entry.open:
		times = times.duplicate(true)
		times[board_place].name = name_entry.text
	board.show_times(times, 5, board_place, name_entry.open)


## Distance to the winner in time. The winner has nobody ahead.
func _gap() -> String:
	if profile and not profile.saved:
		return "SAVE FAILED"
	var first: RaceEntrant = race.standings()[0]
	if first == race.player:
		return ""
	return "+%.2f s  BEHIND 1ST" % (race.player.finish_s - first.finish_s)


## The count fills the picture. Every number lands large and settles, and GO bursts
## outwards while a wave runs through the whole view.
func _show_signal() -> void:
	var count: Label = $HUD/Count
	count.text = _count()
	var go := race.phase != RaceDirector.Phase.COUNTDOWN
	count.add_theme_color_override("font_color", SIGNAL if go else PAPER)
	count.pivot_offset = count.size * 0.5
	# GO is drawn as a sign of its own. The label keeps the word for everything else.
	var sign_board: ColorRect = $HUD/Go
	sign_board.visible = go and count.text != ""
	(sign_board.material as ShaderMaterial).set_shader_parameter("age", race.time_s)
	if go:
		count.modulate.a = 0.0
	else:
		# From 1 when a number appears to 0 when the next one takes over.
		var left := race.countdown_s - ceilf(race.countdown_s) + 1.0
		count.scale = Vector2.ONE * (1.0 + 0.7 * smoothstep(0.78, 1.0, left))
		count.modulate.a = smoothstep(0.0, 0.25, left)
	var wave: ColorRect = $HUD/Wave
	wave.visible = race.phase == RaceDirector.Phase.RACING and race.time_s < WAVE_S and not paused
	(wave.material as ShaderMaterial).set_shader_parameter("age", race.time_s / WAVE_S)


## A change of place punches the number up and flashes it: white for a place gained,
## red for a place lost.
func _kick_place(place: int) -> void:
	if shown_place != 0 and place != shown_place:
		place_kick = 1.0 if place < shown_place else -1.0
	shown_place = place
	if not paused:
		place_kick = move_toward(place_kick, 0.0, get_physics_process_delta_time() * 2.2)
	var strength := absf(place_kick)
	var flash := Color.WHITE if place_kick > 0.0 else LOSS
	var tone := SIGNAL.lerp(flash, strength)
	$HUD/Place/Rank.add_theme_color_override("font_color", tone)
	var box: StyleBoxFlat = $HUD/PlacePlate.get_theme_stylebox("panel")
	box.border_color = tone
	box.border_width_left = 7 + roundi(10.0 * strength)
	for part: Control in [$HUD/Place, $HUD/PlacePlate]:
		part.pivot_offset = part.size * 0.5
		part.scale = Vector2.ONE * (1.0 + 0.3 * strength * strength)


## The start signal: 3, 2, 1 and then GO! for the first second of the race.
func _count() -> String:
	if paused or finished:
		return ""
	if race.phase == RaceDirector.Phase.COUNTDOWN:
		return str(ceili(race.countdown_s))
	return "GO" if race.time_s < 1.0 else ""


func _banner() -> String:
	if finished:
		return ""
	if paused:
		return "PAUSED"
	if driver.reset_s > 0:
		return "RESET   %.1f" % driver.reset_s
	return ""


func _show_rock_landing(place: Transform3D, strength: float) -> void:
	dust.burst(place, 0.0, clampf(strength, 0.4, 1.0))
	impacts.thud(place.origin, strength)


func _act_on_pause(action: StringName) -> void:
	match action:
		PauseMenu.RESUME:
			paused = false
		PauseMenu.RESTART:
			_restart()
		PauseMenu.MAIN_MENU:
			menu_requested.emit()
		PauseMenu.SOUND:
			profile.muted = not profile.muted
			profile.apply_sound()
			profile.save()
		PauseMenu.QUIT:
			QuietExit.leave(get_tree())


func _menu_hint() -> String:
	return "M  MAIN MENU     " if menu_key else ""
