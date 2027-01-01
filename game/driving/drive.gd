class_name RaceScreen
extends Node3D

var race: RaceDirector

@onready var _car: Node3D = $Car
@onready var _rival: Node3D = $Rival
@onready var _camera: Camera3D = $ChaseCamera
@onready var _readout: Label = $HUD/Readout
@onready var _overlay: PanelContainer = $HUD/Overlay
@onready var _headline: Label = $HUD/Overlay/Content/Headline
@onready var _action: Button = $HUD/Overlay/Content/Action


func _ready() -> void:
	KeyboardInput.bind_keys()
	_action.pressed.connect(_start_race)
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
	_overlay.hide()
	_present()


func _present() -> void:
	var player := race.player.vehicle
	_car.transform = race.road.pose(player.distance_m, player.offset_m)
	_rival.transform = race.road.pose(race.rival.vehicle.distance_m, race.rival.vehicle.offset_m)
	var road_pose := _car.transform
	_car.rotate_object_local(Vector3.UP, -player.yaw)
	_rival.rotate_object_local(Vector3.UP, -race.rival.vehicle.yaw)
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
