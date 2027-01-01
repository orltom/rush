class_name SliceReplay
extends Node
## Plays the whole game from the first screen to the exit, with nothing but key presses:
## every car against the full field, a light touch, a wreck, the result, a retry and the
## way back. It ships with the game, so a package proves itself with `-- --slice`.

const LIMIT_S := 70.0
const RECORDS := "user://slice-profile-%d.json"

var _menu: Node
var _held: Array[Key] = []
var _failed := false
## Steering and throttle of the pilot are shares. Keys are on or off, so the rest of a
## share is carried over to the next tick.
var _carry := {}
var _path: String


func _ready() -> void:
	_path = RECORDS % OS.get_process_id()
	_play.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok and not _failed:
		_failed = true
		push_error("Slice: " + message)


func _play() -> void:
	while _menu == null or not _menu.has_method("start_race"):
		await get_tree().process_frame
		_menu = get_tree().current_scene
	# The replay never touches the settings and best times of the person at the keyboard.
	_menu.profile = LocalProfile.new(_path)
	# The short course makes a quick check. Players do not get to see it.
	_menu.tracks = [TrackCatalog.new().find(&"pacific_coast")] as Array[TrackDefinition]
	print("EVENT MENU")
	await _tap(KEY_G)
	_check(LocalProfile.new(_path).preset == _menu.profile.preset, "Settings are kept")
	for index in range(_menu.vehicles.size()):
		if not _failed:
			await _race(index)
	for file: String in [_path, _path + ".tmp"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	if _failed:
		get_tree().quit(1)
		return
	print("EVENT EXIT")
	# The game leaves by itself now. If it does not, the check runs into its time limit.
	_send(KEY_ESCAPE, true)


## Choose the car, race it to the line and come back to the selection.
func _race(index: int) -> void:
	while _menu.focus != 0:
		await _tap(KEY_UP)
	while _menu.choice[0] != index:
		await _tap(KEY_RIGHT)
	var car: VehicleDefinition = _menu.vehicles[index]
	await _tap(KEY_ENTER)
	var scene: Node = _menu.race
	_check(scene != null and scene.driver.profile == car, "The chosen car is on the grid")
	if _failed:
		return
	print("EVENT RACE_", String(car.id).to_upper())
	_check_grid(scene)
	var pilot := AiDriver.new(7, DriverStyle.named("aggressive"))
	if index == 0:
		await _until(scene, pilot, func() -> bool: return scene.driver.distance_m > 60.0)
		await _light_contact(scene, pilot)
		await _wreck(scene, pilot)
	await _until(scene, pilot, func() -> bool: return scene.finished)
	_release()
	_check_result(scene)
	print(
		(
			"SLICE %s: place %d of %d in %.2f s, %d crashes"
			% [
				car.id,
				scene.race.result_rank,
				scene.race.entrants.size(),
				scene.race.player.finish_s,
				scene.driver.crashes
			]
		)
	)
	print("EVENT FINISH")
	if index == 0:
		await _wait(1.0)
		_check(scene.name_entry.open, "The first time asks for a name")
		await _tap(KEY_ENTER)
		_check(scene.finished and not scene.name_entry.open, "Enter keeps the name")
		await _tap(KEY_ENTER)
		_check(not scene.finished and scene.driver.crashes == 0, "A retry starts afresh")
		_check(not scene.get_node("HUD/Result").visible, "The old result is gone")
		_check_grid(scene)
		print("EVENT RETRY")
		await _tap(KEY_ESCAPE)
		_check(scene.paused, "Escape pauses")
	if scene.name_entry.open:
		await _tap(KEY_ENTER)
	await _tap(KEY_M)
	_check(_menu.race == null and _menu.choice[0] == index, "Back in the selection")
	print("EVENT MENU")


func _check_grid(scene: Node) -> void:
	var race: RaceDirector = scene.race
	_check(
		race.phase == RaceDirector.Phase.COUNTDOWN and race.time_s == 0.0, "The clock waits for GO"
	)
	_check(race.entrants.size() == 6 and race.rank(race.player) == 6, "Sixth of six")
	_check(not race.traffic.fleet.is_empty(), "Traffic is on the road")


## A touch along the rail is heard, and the car drives on.
func _light_contact(scene: Node, pilot: AiDriver) -> void:
	if _failed:
		return
	_release()
	scene.impacts.played.clear()
	var ticks := 0
	var touched := false
	while not touched and ticks < 240:
		_hold(KEY_D, scene.driver.lateral_mps < 4.0)
		await get_tree().physics_frame
		ticks += 1
		var heard: Array[StringName] = scene.impacts.played
		touched = heard.has(&"graze") or heard.has(&"rail")
	_release()
	_check(touched, "The rail is within reach and is heard")
	_check(scene.driver.crashes == 0 and scene.driver.reset_s == 0.0, "A touch is no wreck")
	var from: float = scene.driver.distance_m
	await _until(scene, pilot, func() -> bool: return scene.driver.distance_m > from + 25.0)
	_check(scene.driver.crashes == 0, "The car drives on after a touch")
	print("EVENT CONTACT")


## Straight through the rail at full pace: one wreck, one sound, one reset after a second.
func _wreck(scene: Node, pilot: AiDriver) -> void:
	if _failed:
		return
	var own: VehicleController = scene.driver
	scene.impacts.played.clear()
	var ticks := 0
	while own.reset_s == 0.0 and ticks < 900:
		if own.speed_mps < 42.0:
			_drive(scene, pilot)
		else:
			_hold(KEY_W, true)
			_hold(KEY_D, false)
			_hold(KEY_A, true)
		await get_tree().physics_frame
		ticks += 1
	_release()
	_check(own.reset_s > 0.0 and own.crashes == 1, "A hard hit wrecks the car once")
	print("EVENT CRASH")
	var began: float = scene.race.time_s
	var place := own.distance_m
	var rolled := false
	var upright := 1.0
	var shell: Node3D = scene.get_node("Car/Shell")
	var camera: Camera3D = scene.get_node("Car/Camera")
	ticks = 0
	while own.reset_s > 0.0 and ticks < 600:
		await get_tree().physics_frame
		ticks += 1
		rolled = rolled or shell.global_basis.y.y < 0.0
		upright = minf(upright, camera.global_basis.y.y)
	_check(absf(scene.race.time_s - began - 1.0) < 0.05, "Reset after 1 s")
	_check(rolled and upright > 0.9, "The car rolls over and the camera does not")
	_check(own.speed_mps < 1.0 and own.distance_m <= place + 0.1, "No ground is won by a wreck")
	var wrecks := 0
	for kind: StringName in scene.impacts.played:
		wrecks += int(kind == &"wreck_edge" or kind == &"wreck_rail")
	_check(wrecks == 1, "The wreck is heard once")
	var from := own.distance_m
	await _until(scene, pilot, func() -> bool: return own.distance_m > from + 20.0)
	_check(own.crashes == 1, "One reset for one wreck")
	print("EVENT RESET")


func _check_result(scene: Node) -> void:
	var race: RaceDirector = scene.race
	var own := race.player
	_check(scene.finished and own.finished(), "The player reaches the line")
	if _failed:
		return
	_check(race.result_rank == race.rank(own), "The place is final at the line")
	_check(scene.get_node("HUD/Result").visible, "The result is on screen at once")
	var time: String = scene.get_node("HUD/Result/Time").text
	_check(time == RaceTime.text(own.finish_s), "The result shows the own time")
	var kept := LocalProfile.new(_path).best(scene.road.definition.id, own.vehicle.profile.id)
	_check(is_equal_approx(kept, own.finish_s), "The best time is on disk")


## Let the pilot drive until the condition holds.
func _until(scene: Node, pilot: AiDriver, done: Callable) -> void:
	var ticks := 0
	while not _failed and not done.call():
		_drive(scene, pilot)
		await get_tree().physics_frame
		ticks += 1
		_check(ticks < LIMIT_S * Engine.physics_ticks_per_second, "The race gets on in time")


## The pilot decides like a rival. Only the keys reach the game.
func _drive(scene: Node, pilot: AiDriver) -> void:
	if scene.race.phase != RaceDirector.Phase.RACING:
		return
	var others: Array[VehicleController] = []
	for entrant: RaceEntrant in scene.race.entrants:
		others.append(entrant.vehicle)
	others.append_array(scene.race.traffic.cars)
	var step := 1.0 / Engine.physics_ticks_per_second
	var command := pilot.drive(step, scene.driver, scene.road, others)
	_hold(KEY_W, _share(&"throttle", command.throttle))
	_hold(KEY_S, _share(&"brake", command.brake))
	_hold(KEY_D, _share(&"right", maxf(command.steer, 0.0)))
	_hold(KEY_A, _share(&"left", maxf(-command.steer, 0.0)))
	_hold(KEY_SHIFT, command.nitro)


func _share(name_of: StringName, value: float) -> bool:
	var sum: float = _carry.get(name_of, 0.0) + clampf(value, 0.0, 1.0)
	_carry[name_of] = sum - float(sum >= 1.0)
	return sum >= 1.0


func _hold(key: Key, down: bool) -> void:
	if down == _held.has(key):
		return
	if down:
		_held.append(key)
	else:
		_held.erase(key)
	_send(key, down)


func _release() -> void:
	for key: Key in _held.duplicate():
		_hold(key, false)
	_carry.clear()


func _tap(key: Key) -> void:
	_send(key, true)
	await _wait(0.05)
	_send(key, false)
	await _wait(0.05)


func _send(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)


func _wait(seconds: float) -> void:
	for tick in range(ceili(seconds * Engine.physics_ticks_per_second)):
		await get_tree().physics_frame
