class_name ChaseMotion
extends RefCounted
## Follow the road pose, with a small damped offset from steering and nitro.

const CAMERA_SHIFT_M := 1.25
const CAMERA_ROLL := deg_to_rad(3.4)
const CAMERA_DIP_M := 0.17
const CAMERA_TILT := deg_to_rad(0.9)
const CAMERA_FOV_GAIN := 9.0
const CAMERA_PULL_M := 0.25

var camera_sway := Vector2.ZERO
var camera_dip := 0.0
var _boost_focus := 0.0


func advance(step: float, driver: VehicleController, finished: bool) -> void:
	var steady := finished or driver.reset_s > 0.0
	_boost_focus = lerpf(_boost_focus, float(driver.boost and not steady), 1.0 - exp(-step * 4.0))
	var side := 0.0 if steady else clampf(driver.lateral_mps / 9.0, -1.0, 1.0)
	var open := 0.0 if steady else _boost_focus
	camera_sway = camera_sway.lerp(Vector2(side, open), 1.0 - exp(-step * 5.0))
	# It sinks into a bend a little later than it swings out, and rises again on the exit.
	camera_dip = lerpf(camera_dip, absf(camera_sway.x), 1.0 - exp(-step * 3.0))


func apply(camera: Camera3D, road_pose: Transform3D, base_fov: float) -> void:
	# The camera hangs back, so the car moves towards the side it steers to.
	var mount := Vector3(
		-camera_sway.x * CAMERA_SHIFT_M,
		4.8 - camera_dip * CAMERA_DIP_M,
		9.5 + camera_sway.y * CAMERA_PULL_M,
	)
	camera.look_at_from_position(road_pose * mount, road_pose * Vector3(0, 0.9, -9.0), Vector3.UP)
	camera.rotate_object_local(Vector3.RIGHT, camera_dip * CAMERA_TILT)
	camera.rotate_object_local(Vector3.BACK, -camera_sway.x * CAMERA_ROLL)
	camera.fov = base_fov + CAMERA_FOV_GAIN * camera_sway.y
