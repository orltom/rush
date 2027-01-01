class_name RaceScreen
extends Node3D

const RIVAL_COLOURS := [
	Color("#2468d1"), Color("#d39f38"), Color("#d9dedc"), Color("#519779"), Color("#7251a6")
]

var race: RaceDirector
var _road_models: Dictionary[VehicleController, Node3D] = {}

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
	_car_template.hide()
	_camera.make_current()
	_action.grab_focus()


func _physics_process(delta: float) -> void:
	if race == null:
		return
	if Input.is_action_just_pressed("restart"):
		_start_race()
	race.advance(delta, KeyboardInput.read())
	_present()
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
	_build_road_models()
	_overlay.hide()
	_present()


func _present() -> void:
	var player := race.player.vehicle
	_car.transform = race.road.pose(player.distance_m, player.offset_m)
	var road_pose := _car.transform
	_car.rotate_object_local(Vector3.UP, -player.yaw)
	for car in _road_models:
		var model := _road_models[car]
		model.visible = car.distance_m < race.road.length_m
		model.transform = race.road.pose(car.distance_m, car.offset_m)
		model.rotate_object_local(Vector3.UP, -car.yaw)
	var camera_position := road_pose * Vector3(0, 4.8, 9.5)
	_camera.look_at_from_position(camera_position, road_pose * Vector3(0, 0.9, -9.0))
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
