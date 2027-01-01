extends Node3D

var _controller: VehicleController

@onready var _car: Node3D = $Car
@onready var _camera: Camera3D = $ChaseCamera
@onready var _readout: Label = $HUD/Readout


func _ready() -> void:
	KeyboardInput.bind_keys()
	_controller = VehicleController.new(VehicleDefinition.new(), $ShortCoast.track)
	_camera.make_current()
	_present()


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("restart"):
		_controller.restart()
	_controller.step(KeyboardInput.read(), delta)
	_present()


func _present() -> void:
	var track := _controller.track
	var distance := _controller.distance_m
	var road_pose := track.pose(distance, _controller.offset_m)
	_car.transform = road_pose
	_car.rotate_object_local(Vector3.UP, -_controller.yaw)
	var camera_position := road_pose * Vector3(0, 4.8, 9.5)
	_camera.look_at_from_position(camera_position, road_pose * Vector3(0, 0.9, -9.0))
	var status := "WASD / arrows   Shift: nitro   Space: handbrake   R: restart"
	if _controller.reset_s > 0.0:
		status = "Recovering…"
	elif distance >= track.length_m:
		status = "Finish   R: restart"
	_readout.text = (
		"%d km/h   Nitro %d%%\n%s"
		% [
			roundi(_controller.speed_mps * 3.6),
			roundi(_controller.nitro_s / VehicleController.CAPACITY_S * 100.0),
			status,
		]
	)
