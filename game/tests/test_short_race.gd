extends SceneTree

const GAME := preload("res://main.tscn")
const MAX_RACE_TICKS := 3600

var _failed := false
var _keys: Dictionary[Key, bool] = {}


func _initialize() -> void:
	_play.call_deferred()


func _play() -> void:
	# Given the game is at its first menu.
	change_scene_to_packed(GAME)
	await scene_changed
	var screen := current_scene as RaceScreen
	var overlay := screen.get_node("HUD/Overlay") as Control
	var headline := overlay.get_node("Content/Headline") as Label
	_expect(overlay.visible and screen.race == null, "The start menu opens first")

	# When the player starts by pressing Enter.
	await _tap_enter()
	if screen.race == null:
		_expect(false, "Enter starts a race from the menu")
		quit(1)
		return
	var race := screen.race
	var player := race.player.vehicle
	var grid := player.distance_m
	_expect(not overlay.visible, "The menu closes when the race starts")
	_expect(race.rank(race.player) == 6, "The player starts behind the rival")
	_key(KEY_W, true)
	for tick in range(30):
		await physics_frame

	# Then throttle does not move the car or start the race clock during countdown.
	_expect(race.phase == RaceDirector.Phase.COUNTDOWN, "The countdown is still active")
	_expect(player.distance_m == grid and race.time_s == 0.0, "The grid waits for GO")

	# When the player drives the whole short route through keyboard input.
	var lane := player.offset_m
	for tick in range(MAX_RACE_TICKS):
		if race.phase == RaceDirector.Phase.FINISHED:
			break
		var correction := (lane - player.offset_m) * 0.50 - player.lateral_mps * 0.10
		_key(KEY_A, correction < -0.30)
		_key(KEY_D, correction > 0.30)
		await physics_frame
	_key(KEY_W, false)
	_key(KEY_A, false)
	_key(KEY_D, false)

	# Then crossing the line presents a result immediately and freezes the clock.
	var time := race.player.finish_s
	var rank := race.result_rank
	var expected_rank := 1
	for entrant in race.entrants:
		if entrant != race.player and entrant.finished() and entrant.finish_s <= time:
			expected_rank += 1
	_expect(race.phase == RaceDirector.Phase.FINISHED and overlay.visible, "Result at the finish")
	_expect(player.distance_m == race.road.length_m and time > 0.0, "The player finished")
	_expect(rank == expected_rank, "The result reflects who reached the line first")
	_expect("Rank %d / 6" % rank in headline.text, "The player can read their rank")
	_expect("Time %.2f s" % time in headline.text, "The player can read their time")
	await physics_frame
	await physics_frame
	_expect(race.time_s == time, "The finish time stays fixed")

	# When the player chooses Race again, a fresh countdown starts at the grid.
	await _tap_enter()
	var retry := screen.race
	_expect(retry != race and not overlay.visible, "Retry starts a fresh race")
	_expect(retry.phase == RaceDirector.Phase.COUNTDOWN and retry.time_s == 0.0, "Clock resets")
	_expect(retry.player.vehicle.distance_m == grid and retry.result_rank == 0, "Grid resets")
	if not _failed:
		print("Short race replay passed")
	await preload("res://shared/quiet_exit.gd").settle(self)
	quit(1 if _failed else 0)


func _tap_enter() -> void:
	_key(KEY_ENTER, true)
	await process_frame
	_key(KEY_ENTER, false)
	await process_frame
	await physics_frame


func _key(code: Key, pressed: bool) -> void:
	if _keys.get(code, false) == pressed:
		return
	_keys[code] = pressed
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)
