extends SceneTree
## What keeps the picture smooth: everything is prepared before the start, and the log
## tells what happened when it is not.

const SCENE := preload("res://race/coastal_race.tscn")
const LOG := "user://test_ride.log"

var failed := false


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Given a race that is logged
	var scene := SCENE.instantiate()
	root.add_child(scene)
	var log := RideLog.new(scene, LOG)
	scene.ride_log = log
	scene.add_child(log)
	_materials(scene)
	_scale()
	# When it is driven, restarted and left
	for tick in range(30):
		await physics_frame
	scene._restart()
	scene.driver.distance_m = 300.0
	for tick in range(3):
		await process_frame
	var nodes := scene.find_children("*", "Node3D", true, false).size()
	scene.race.traffic.cars.clear()
	scene._refresh()
	_check(scene.find_children("*", "Node3D", true, false).size() == nodes, "Nodes are reused")
	scene.queue_free()
	for tick in range(3):
		await process_frame
	# Then the log tells the story
	var text := FileAccess.get_file_as_string(LOG)
	for part: String in ["track ", "screen ", "RESTART", "JUMP from", " fps, median"]:
		_check(text.contains(part), "The log lacks '%s'" % part)
	DirAccess.remove_absolute(LOG)
	await QuietExit.settle(self)
	if not failed:
		print("EVENT PICTURE_OK")
	quit(1 if failed else 0)


func _scale() -> void:
	# Given the screen and the times of the owner's laptop
	var size := Vector2i(3072, 1728)
	var lowest := PictureScale.floor_for(size)
	_check(is_equal_approx(size.x * lowest, 1920.0), "Never below the native minimum")
	_check(PictureScale.floor_for(Vector2i(1920, 1080)) == 1.0, "1080p is never reduced")
	_check(PictureScale.floor_for(Vector2i(1920, 1200)) == 1.0, "Neither is 1200p")
	# When the card needs almost the whole frame, the scale goes down and then holds
	var limit := 1000.0 / 60.0
	var scale := 1.0
	for turn in range(6):
		scale = PictureScale.next(scale, 16.0 * scale * scale, limit, lowest)
	_check(scale < 0.95 and scale > lowest, "Down to %.2f and no further" % scale)
	_check(PictureScale.next(scale, 16.0 * scale * scale, limit, lowest) == scale, "It holds")
	_check(PictureScale.next(1.0, 9.0, limit, lowest) == 1.0, "A fast card draws every pixel")
	_check(PictureScale.next(0.7, 60.0, limit, lowest) == lowest, "It stops at the minimum")
	# When it runs in a race, the window follows and gets its full resolution back
	var guard := PictureScale.new()
	root.add_child(guard)
	guard.judge(40.0)
	_check(root.scaling_3d_scale == PictureScale.floor_for(root.size), "The window follows")
	guard.free()
	_check(root.scaling_3d_scale == 1.0, "The menu is sharp again")
	PictureScale.kept = 1.0


## Everything that shows up later in a race is among the things that are drawn beforehand.
func _materials(scene: Node3D) -> void:
	var looks := FirstLook.looks_of(scene)
	var shaders := {}
	for look in looks:
		if look is ShaderMaterial:
			shaders[(look as ShaderMaterial).shader.resource_path.get_file()] = looks[look]
	for late: String in [
		"flash.gdshader",
		"sparks.gdshader",
		"debris.gdshader",
		"tyre_smoke.gdshader",
		"everyday.gdshader",
	]:
		_check(shaders.has(late), "%s is drawn for the first time in the race" % late)
	_check(shaders["sparks.gdshader"].y > 0, "Sparks are drawn as a crowd")
	_check(scene.traffic_cars.size() == scene.TRAFFIC_READY, "Everyday cars stand ready")
