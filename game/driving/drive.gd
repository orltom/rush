class_name RaceScreen
extends Node3D

const RIVAL_COLOURS := [
	Color("#2468d1"), Color("#d39f38"), Color("#d9dedc"), Color("#519779"), Color("#7251a6")
]

var race: RaceDirector
var sound: RaceAudio
var _road_models: Dictionary[VehicleController, Node3D] = {}
var _springs: Dictionary[VehicleController, Suspension] = {}
var _chase := ChaseMotion.new()

@onready var _base_fov: float = $ChaseCamera.fov

@onready var _car: Node3D = $Car
@onready var _car_template: Node3D = $Rival
@onready var _camera: Camera3D = $ChaseCamera
@onready var _readout: Label = $HUD/Readout
@onready var _overlay: PanelContainer = $HUD/Overlay
@onready var _headline: Label = $HUD/Overlay/Content/Headline
@onready var _action: Button = $HUD/Overlay/Content/Action


func _ready() -> void:
	KeyboardInput.bind_keys()
	_action.pressed.connect(_start_race)
	_add_wheels(_car)
	_add_wheels(_car_template)
	_car_template.hide()
	_camera.make_current()
	_action.grab_focus()
	sound = RaceAudio.new()
	add_child(sound)
	sound.play_music($ShortCoast.track.definition.music)
	_show_sound()


func _unhandled_key_input(event: InputEvent) -> void:
	if sound.mix.handle(event):
		_show_sound()


func _show_sound() -> void:
	$HUD/Sound.text = sound.mix.summary()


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
	race = RaceDirector.new($ShortCoast.track, VehicleDefinition.new())
	_chase = ChaseMotion.new()
	sound.start(race)
	_build_road_models()
	_overlay.hide()
	_present(get_physics_process_delta_time())


func _present(delta: float) -> void:
	var player := race.player.vehicle
	var road_pose := race.road.pose(player.distance_m, player.offset_m)
	_pose_car(_car, player, road_pose, delta)
	for car in _road_models:
		var model := _road_models[car]
		model.visible = car.distance_m < race.road.length_m
		_pose_car(model, car, race.road.pose(car.distance_m, car.offset_m), delta)
	$ShortCoast.look.update_view(race.time_s)
	_chase.advance(delta, player, race.phase == RaceDirector.Phase.FINISHED)
	_chase.apply(_camera, road_pose, _base_fov)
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


func _build_road_models() -> void:
	for model in _road_models.values():
		model.queue_free()
	_road_models.clear()
	_springs.clear()
	_springs[race.player.vehicle] = Suspension.new()
	for index in range(RaceDirector.RIVAL_COUNT):
		_add_road_model(race.entrants[index].vehicle, RIVAL_COLOURS[index])
	for car in race.traffic.cars:
		_add_road_model(car, Color("#565f64"))


func _add_road_model(car: VehicleController, paint: Color) -> void:
	var model := _car_template.duplicate() as Node3D
	var material := StandardMaterial3D.new()
	material.albedo_color = paint
	var body := model.get_node("Body") as MeshInstance3D
	body.material_override = material
	add_child(model)
	model.show()
	_road_models[car] = model
	_springs[car] = Suspension.new()


func _pose_car(model: Node3D, car: VehicleController, road_pose: Transform3D, delta: float) -> void:
	var spring := _springs[car]
	spring.advance(delta, car, race.road.curvature(car.distance_m))
	if car.hit_mps > 0.0:
		sound.hit(car, race.road, road_pose.origin)
		spring.hit(car.hit_mps, car.hit_at, car.yaw)
		car.hit_mps = 0.0
	model.transform = road_pose.rotated_local(Vector3.UP, -car.yaw) * spring.body()
	spring.set_wheels(model, -car.steer * car.profile.steer_limit)


func _add_wheels(model: Node3D) -> void:
	var tyre := CylinderMesh.new()
	tyre.top_radius = Suspension.RADIUS
	tyre.bottom_radius = Suspension.RADIUS
	tyre.height = 0.22
	tyre.radial_segments = 16
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("#20242b")
	tyre.material = rubber
	for wheel_name in Suspension.NAMES:
		var hub := Node3D.new()
		hub.name = wheel_name
		var wheel := MeshInstance3D.new()
		wheel.mesh = tyre
		wheel.rotation_degrees.z = 90.0
		hub.add_child(wheel)
		model.add_child(hub)
	Suspension.new().set_wheels(model, 0.0)
