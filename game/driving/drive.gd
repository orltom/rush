class_name RaceScreen
extends Node3D

var race: RaceDirector
var sound: RaceAudio
## The cars on offer, and the one the player has picked.
var cars: Array[VehicleDefinition] = VehicleCatalog.new().all()
var selected := 0
var rivals: Array[CarView] = []
var civilians: Array[CarView] = []
var _chase := ChaseMotion.new()

@onready var _base_fov: float = $ChaseCamera.fov

@onready var _car: CarView = $Car
@onready var _camera: Camera3D = $ChaseCamera
@onready var _readout: Label = $HUD/Readout
@onready var _overlay: PanelContainer = $HUD/Overlay
@onready var _headline: Label = $HUD/Overlay/Content/Headline
@onready var _action: Button = $HUD/Overlay/Content/Action


func _ready() -> void:
	KeyboardInput.bind_keys()
	_action.pressed.connect(_start_race)
	_camera.make_current()
	_camera.doppler_tracking = Camera3D.DOPPLER_TRACKING_PHYSICS_STEP
	_action.grab_focus()
	sound = RaceAudio.new()
	add_child(sound)
	sound.play_music($ShortCoast.track.definition.music)
	_show_sound()
	_choose(0)


func _unhandled_key_input(event: InputEvent) -> void:
	if sound.mix.handle(event):
		_show_sound()
	elif _overlay.visible and event.is_action_pressed("left"):
		_choose(-1)
	elif _overlay.visible and event.is_action_pressed("right"):
		_choose(1)


func _show_sound() -> void:
	$HUD/Sound.text = sound.mix.summary()


## Pick another car while the menu is open. It is shown on the road at once.
func _choose(step: int) -> void:
	selected = posmod(selected + step, cars.size())
	var car := cars[selected]
	$HUD/Overlay/Content/Preview.texture = car.preview
	$HUD/Overlay/Content/CarName.text = "<  %s  >" % car.display_name
	$HUD/Overlay/Content/Facts.text = (
		"Power %d kW   Mass %d kg   Grip %.2f"
		% [roundi(car.power_w / 1000.0), roundi(car.mass_kg), car.grip]
	)
	_car.wear(car)


func _physics_process(delta: float) -> void:
	if race == null:
		return
	if Input.is_action_just_pressed("restart"):
		_start_race()
	var command := KeyboardInput.read()
	sound.before_step(race)
	race.advance(delta, command)
	sound.after_step(delta, race, command)
	_present(delta)
	if race.phase == RaceDirector.Phase.FINISHED and not _overlay.visible:
		_headline.text = (
			"Race result\nRank %d / %d\nTime %.2f s"
			% [
				race.result_rank,
				race.entrants.size(),
				race.player.finish_s,
			]
		)
		_action.text = "Race again"
		_overlay.show()
		_action.grab_focus()


func _start_race() -> void:
	# The rivals take turns through the cars, starting with the one after the player's.
	var offer: Array[VehicleDefinition] = []
	for step in range(1, cars.size() + 1):
		offer.append(cars[(selected + step) % cars.size()])
	race = RaceDirector.new($ShortCoast.track, cars[selected], offer)
	_chase = ChaseMotion.new()
	sound.start(race)
	_line_up()
	_overlay.hide()
	_present(get_physics_process_delta_time())


func _present(delta: float) -> void:
	var player := race.player.vehicle
	$ShortCoast.look.update_view(race.time_s)
	var lighting: Dictionary = $ShortCoast.look.car_lighting()
	_show_car(_car, player, lighting, delta)
	for index in range(rivals.size()):
		var car := race.entrants[index].vehicle
		_show_car(rivals[index], car, lighting, delta)
		if race.phase == RaceDirector.Phase.RACING:
			rivals[index].engine.follow(delta, car)
		else:
			rivals[index].engine.rest(delta)
	for index in range(civilians.size()):
		_show_car(civilians[index], race.traffic.cars[index], lighting, delta)
	_chase.advance(delta, player, race.phase == RaceDirector.Phase.FINISHED)
	_chase.apply(_camera, race.road.pose(player.distance_m, player.offset_m), _base_fov)
	if race.phase == RaceDirector.Phase.COUNTDOWN:
		_readout.text = "Starting in %d" % ceili(race.countdown_s)
		return
	var status := "Recovering…" if player.reset_s > 0.0 else "R: restart"
	_readout.text = (
		"%d / %d   %.2f s   %d km/h   Nitro %d%%\n%s"
		% [
			race.rank(race.player),
			race.entrants.size(),
			race.time_s,
			roundi(player.speed_mps * 3.6),
			roundi(player.nitro_s / VehicleController.CAPACITY_S * 100.0),
			status,
		]
	)


func _show_car(view: CarView, car: VehicleController, lighting: Dictionary, delta: float) -> void:
	view.visible = view == _car or car.distance_m < race.road.length_m
	view.follow(delta, car, race.road, lighting)
	if car.hit_mps > 0.0:
		sound.hit(car, race.road, view.position)
		car.hit_mps = 0.0


## The views stay for the next race. A rival only changes its car and paint.
func _line_up() -> void:
	while rivals.size() < RaceDirector.RIVAL_COUNT:
		rivals.append(_add_view())
	var worn: Array[VehicleDefinition] = [cars[selected]]
	for index in range(rivals.size()):
		var definition := race.entrants[index].vehicle.profile
		rivals[index].wear(
			definition, CarBodies.livery(index, definition.paint, worn.has(definition))
		)
		rivals[index].give_engine(definition)
		worn.append(definition)
	while civilians.size() < race.traffic.cars.size():
		var view := _add_view()
		view.wear_everyday(civilians.size())
		civilians.append(view)


func _add_view() -> CarView:
	var view := CarView.new()
	add_child(view)
	return view
