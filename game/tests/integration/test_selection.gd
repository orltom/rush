extends SceneTree
## The car and track selection: what it offers, how the keyboard moves through it, and
## that every option starts the shared race with exactly that car and track.

const HILLS := preload("res://tests/fixtures/hills.tres")
const COUPE := preload("res://tests/fixtures/test_coupe.tres")
const AnalogInput := preload("res://tests/fixtures/analog_input.gd")
const RaceSelect := preload("res://ui/race_select.gd")
const SELECT_SCENE := preload("res://ui/race_select.tscn")

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok and not failed:
		push_error(message)
		failed = true


func _run() -> void:
	await _settings_and_results()
	_damaged_profiles_keep_records()
	_best_times_have_names()
	_launch_flag_is_not_saved()
	_window_mode_belongs_to_the_player()
	_start_hint_and_times()
	await _browse_production_catalogs()
	await _every_option_starts()
	await _fixtures_through_the_same_screen()
	await _analog_race_on_new_content()
	if not failed:
		print("EVENT SELECT_OK")
	await preload("res://tests/fixtures/quiet_exit.gd").settle(self)
	quit(1 if failed else 0)


func _press(scene: Node, keycode: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = keycode
	key.pressed = true
	scene._unhandled_key_input(key)


func _type(scene: Node, letter: String) -> void:
	var key := InputEventKey.new()
	key.keycode = OS.find_keycode_from_string(letter)
	key.unicode = letter.unicode_at(0)
	key.pressed = true
	scene._unhandled_key_input(key)


func _ids(items: Array) -> Array[StringName]:
	var ids: Array[StringName] = []
	for item: Resource in items:
		ids.append(item.id)
	return ids


## The normal selection offers the catalogs and nothing else, and the keyboard reaches
## every option with a visible focus.
func _browse_production_catalogs() -> void:
	# Given the selection screen
	var scene := SELECT_SCENE.instantiate()
	# When open it
	root.add_child(scene)
	# Then show production options and respond to keys
	_check(_ids(scene.vehicles) == _ids(VehicleCatalog.new().all()), "Cars come from the catalog")
	_check(_ids(scene.tracks) == _ids(TrackCatalog.new().offered()), "Tracks come from the catalog")
	_check(_ids(scene.vehicles) == [&"balanced", &"power", &"handling"], "Three cars on offer")
	_check(
		_ids(scene.tracks) == [&"pacific_highway", &"alpine_pass", &"red_canyon"],
		"Three long tracks, without the short course for tests"
	)
	_check(not _ids(scene.vehicles).has(&"test_coupe"), "The fixture car is not on offer")
	_check(not _ids(scene.tracks).has(&"hills"), "The fixture track is not on offer")
	_check(scene.focus == 0 and scene.choice == [0, 0], "Starts on the first car and track")
	_check(scene._names[0].text == "BALANCED", "Car name in English capitals")
	_check(scene._facts[0].text == "POWER  306 KW     MASS  1440 KG     GRIP  1.24", "Car facts")
	_check(scene._names[1].text == "PACIFIC HIGHWAY", "Track name")
	_check(scene._facts[1].text == "LENGTH  22.2 KM     LANES  3", "Track facts in kilometres")
	_check(scene._swatch.color.is_equal_approx(scene.vehicles[0].paint), "Paint of the car")
	_check(
		scene._preview.texture != null and scene._preview.texture == scene.vehicles[0].preview,
		"Balanced preview"
	)
	_check(_edge(scene, 0) > 0 and _edge(scene, 1) == 0, "The focus marks the car row")
	_press(scene, KEY_RIGHT)
	_check(scene.choice[0] == 1 and scene._names[0].text == "POWER", "Right picks the next car")
	_check(scene._swatch.color.is_equal_approx(scene.vehicles[1].paint), "Paint follows the car")
	_check(
		(
			scene._preview.texture == scene.vehicles[1].preview
			and scene._preview.texture != scene.vehicles[0].preview
		),
		"Preview follows the car"
	)
	_press(scene, KEY_D)
	_press(scene, KEY_RIGHT)
	_check(scene.choice[0] == 0, "The cars wrap around")
	_press(scene, KEY_LEFT)
	_check(scene.choice[0] == 2 and scene._names[0].text == "HANDLING", "Left wraps backwards")
	_press(scene, KEY_DOWN)
	_check(scene.focus == 1, "Down moves to the track row")
	_check(_edge(scene, 1) > 0 and _edge(scene, 0) == 0, "The focus marks the track row")
	for name_of: String in ["ALPINE PASS", "RED CANYON"]:
		var before: AudioStream = scene._music.stream
		_press(scene, KEY_RIGHT)
		_check(scene._names[1].text == name_of, name_of + " is on offer")
		_check(scene._music.stream != before, "Each landscape brings its own music")
	_press(scene, KEY_RIGHT)
	_check(scene.choice == [2, 0], "The tracks wrap around")
	for row in [2, 3]:
		_press(scene, KEY_S)
		_check(scene.focus == row and _edge(scene, row) > 0, "The volumes follow")
	_press(scene, KEY_S)
	_check(scene.focus == 0, "The rows wrap around")
	_press(scene, KEY_UP)
	_check(scene.focus == 3, "Up wraps to the last row")
	_check(scene.race == null and scene._screen.visible, "No race before Enter")
	root.remove_child(scene)
	scene.free()
	await process_frame


func _edge(scene: Node, row: int) -> float:
	return scene._bars[row].modulate.a


## Each car on offer, chosen with the keyboard, starts the shared race on the chosen
## track. M leaves a paused race for the selection.
func _every_option_starts() -> void:
	# Given all available combinations
	var scene := SELECT_SCENE.instantiate()
	root.add_child(scene)
	# When confirm each choice
	for track in range(scene.tracks.size()):
		for vehicle in range(scene.vehicles.size()):
			while scene.choice[0] != vehicle:
				_press(scene, KEY_RIGHT)
			_press(scene, KEY_DOWN)
			while scene.choice[1] != track:
				_press(scene, KEY_RIGHT)
			_press(scene, KEY_UP)
			_press(scene, KEY_ENTER)
			var race: Node = scene.race
			# Then start the selected race
			_check(race != null and not scene._screen.visible, "Enter starts the race")
			_check(race.scene_file_path == "res://race/coastal_race.tscn", "The shared race scene")
			_check(race.driver.profile == scene.vehicles[vehicle], "The race has the chosen car")
			_check(race.road.definition == scene.tracks[track], "The race has the chosen track")
			_check(race.race.entrants.size() == 6, "Full field")
			_check(race.race.rank(race.race.player) == 6, "Player starts last")
			await physics_frame
			_press(scene, KEY_M)
			_check(scene.race == race, "M does nothing while the race runs")
			_press(scene, KEY_RIGHT)
			_check(scene.choice[0] == vehicle, "Selection keys rest during the race")
			race._pause()
			race._refresh()
			var pause: PauseMenu = race.get_node("HUD/Pause")
			_check(
				pause.visible and pause.actions.has(PauseMenu.MAIN_MENU),
				"The way back is on screen"
			)
			_press(scene, KEY_M)
			_check(scene.race == null and scene._screen.visible, "M returns to the selection")
			_check(scene.choice == [vehicle, track], "The selection remembers the choice")
			await process_frame
			print(
				(
					"SELECT %s on %s: race started and left"
					% [scene.vehicles[vehicle].id, scene.tracks[track].id]
				)
			)
	root.remove_child(scene)
	scene.free()
	await process_frame


## With fixtures put on offer, the same screen starts a race on the second track with
## the fourth car. Nothing in the screen knows the coast or the three cars.
func _fixtures_through_the_same_screen() -> void:
	# Given extra fixture entries
	var scene := SELECT_SCENE.instantiate()
	scene.vehicles.append(COUPE)
	scene.tracks.append(HILLS)
	root.add_child(scene)
	# When navigate backwards
	_press(scene, KEY_LEFT)
	# Then reach the added choices
	_check(scene.choice[0] == 3 and scene._names[0].text == "TEST COUPE", "Fourth car listed")
	_press(scene, KEY_DOWN)
	_press(scene, KEY_LEFT)
	_check(scene.choice[1] == 3 and scene._names[1].text == "HILLS", "Added track listed")
	_check(scene._facts[1].text == "LENGTH  160 M     LANES  4", "Facts of the second track")
	_press(scene, KEY_ENTER)
	var race: Node = scene.race
	_check(race != null and race.driver.profile == COUPE, "Race with the fourth car")
	_check(race.road.definition == HILLS, "Race on the second track")
	# A car picked with the number keys during the race is the one the selection shows.
	var key := InputEventKey.new()
	key.keycode = KEY_2
	key.pressed = true
	race._unhandled_key_input(key)
	race._pause()
	_press(scene, KEY_M)
	_check(scene.choice == [1, 3], "Back with the car picked in the race")
	root.remove_child(scene)
	scene.free()
	await process_frame


## A second track, a fourth car and an analog input are only set
## on the selection. The race runs to the end with them and keeps a record of its own.
func _analog_race_on_new_content() -> void:
	# Given a stick instead of the keyboard
	var stick := AnalogInput.new()
	var scene := SELECT_SCENE.instantiate()
	scene.profile = LocalProfile.new(_profile_path())
	scene.vehicles = [COUPE] as Array[VehicleDefinition]
	scene.tracks = [HILLS] as Array[TrackDefinition]
	scene.read_controls = stick.read
	root.add_child(scene)
	_press(scene, KEY_ENTER)
	var race: Node = scene.race
	while race.race.phase == RaceDirector.Phase.COUNTDOWN:
		await physics_frame
	# When half the pedal is pressed, then the car pulls less than with all of it
	var half := await _pull(race, stick, 0.5, 0.0)
	var full := await _pull(race, stick, 1.0, 0.0)
	_check(half.x > 1.0 and half.x < full.x * 0.7, "Half a pedal pulls less than all of it")
	# And half the stick turns less than all of it, to the same side
	var gentle := await _pull(race, stick, 0.4, 0.3)
	var sharp := await _pull(race, stick, 0.4, 0.9)
	_check(gentle.y > 0.1 and gentle.y < sharp.y * 0.6, "A third of the stick turns less")
	# The keyboard has no say while another adapter drives
	stick.throttle = 0.0
	stick.steer = 0.0
	race.driver.speed_mps = 0.0
	Input.action_press("throttle")
	for tick in range(30):
		await physics_frame
	Input.action_release("throttle")
	_check(race.driver.speed_mps < 0.5 and stick.reads > 100, "Only the chosen input drives")
	# Then the race ends with a result and a best time for exactly this track and car
	race.driver.distance_m = 60.0
	race.driver.offset_m = race.road.lanes[1]
	race.driver.lateral_mps = 0.0
	stick.throttle = 0.8
	var ticks := 0
	while not race.finished and ticks < 1200:
		stick.steer = clampf((race.road.lanes[1] - race.driver.offset_m) * 0.2, -0.7, 0.7)
		await physics_frame
		ticks += 1
	_check(race.finished and race.race.entrants.size() == 6, "The full field races to the end")
	var kept := LocalProfile.new(_profile_path())
	_check(
		is_equal_approx(kept.best(HILLS.id, COUPE.id), race.race.player.finish_s),
		"Best time under the ids of the track and the car"
	)
	_check(kept.records.size() == 1, "No other record is touched")
	_press(scene, KEY_M)
	_check(scene.race == null, "Back in the selection")
	_remove_profile(_profile_path())
	root.remove_child(scene)
	scene.free()
	await process_frame


## Hold the pedals and the stick for half a second from a fixed state, alone on the road.
## x: speed gained, y: sideways speed.
func _pull(race: Node, stick: RefCounted, throttle: float, steer: float) -> Vector2:
	var car: VehicleController = race.driver
	car.distance_m = 60.0
	car.offset_m = 0.0
	car.speed_mps = 30.0 if steer > 0.0 else 5.0
	car.lateral_mps = 0.0
	car.steer = 0.0
	car.yaw = 0.0
	# Keep the rivals out of the way.
	for entrant: RaceEntrant in race.race.entrants:
		if entrant.vehicle != car:
			entrant.vehicle.distance_m = 5.0
			entrant.vehicle.speed_mps = 0.0
	var from := car.speed_mps
	stick.throttle = throttle
	stick.steer = steer
	for tick in range(30):
		await physics_frame
	return Vector2(car.speed_mps - from, car.lateral_mps)


func _settings_and_results() -> void:
	# Given a private profile and a short fixture course
	var path := "user://test-profile-%d.json" % OS.get_process_id()
	var scene := SELECT_SCENE.instantiate()
	scene.profile = LocalProfile.new(path)
	scene.tracks = [HILLS] as Array[TrackDefinition]
	root.add_child(scene)
	# When cycling quality and switching display mode
	for quality in range(3):
		_press(scene, KEY_G)
		_check(root.msaa_3d == LocalProfile.SAMPLES[quality], "Preset changes MSAA")
		_check(root.scaling_3d_scale == 1.0, "Native 3D scale")
	_press(scene, KEY_G)
	_press(scene, KEY_R)
	_press(scene, KEY_F11)
	# Then a fresh profile sees the same settings
	var loaded := LocalProfile.new(path)
	_check(loaded.fullscreen and loaded.preset == 0, "Settings survive reload")
	_check(not loaded.auto_scale, "The full resolution is remembered")
	_check(DisplayRules.minimum(Vector2i(2560, 1600)) == Vector2i(1920, 1200), "16:10 minimum")
	_check(DisplayRules.minimum(Vector2i(1920, 1080)) == Vector2i(1920, 1080), "16:9 minimum")
	_press(scene, KEY_F11)
	_press(scene, KEY_ENTER)
	var race: Node = scene.race
	_check(root.msaa_3d == Viewport.MSAA_DISABLED, "Race respects low preset")
	# Given the selected race, when paused, even the countdown must stop
	_press(race, KEY_ESCAPE)
	var clock: float = race.race.countdown_s
	await physics_frame
	await physics_frame
	_check(race.paused and race.race.countdown_s == clock, "Paused countdown")
	# Then the arrows walk through the pause menu, and the main menu is one of its lines
	_press(race, KEY_DOWN)
	_press(race, KEY_DOWN)
	var menu: PauseMenu = race.get_node("HUD/Pause")
	_check(menu.visible and menu.actions[menu.focus] == PauseMenu.MAIN_MENU, "Way to the menu")
	_press(race, KEY_ENTER)
	await process_frame
	await process_frame
	_check(scene.race == null, "The pause menu leads back to the selection")
	_press(scene, KEY_ENTER)
	race = scene.race
	# When the player resumes with the first line of the menu
	_press(race, KEY_ESCAPE)
	_press(race, KEY_ENTER)
	_check(not race.paused, "Resume is picked first")
	# When the player crosses the line ahead of the field
	race.race.phase = RaceDirector.Phase.RACING
	race.race.time_s = 10.0
	# A slip onto Enter or a number next to the driving keys does not start over
	for slip: Key in [KEY_ENTER, KEY_1, KEY_2, KEY_3]:
		_press(race, slip)
	_check(race.race.time_s == 10.0, "Nothing on the road restarts the race")
	race.driver.distance_m = HILLS.length_m - 0.01
	race.driver.speed_mps = 10.0
	await physics_frame
	await physics_frame
	# Then results, progress and the best time are available immediately
	_check(race.finished and race.get_node("HUD/Result/Time").text != "", "Result shown")
	_check(not race.get_node("HUD/Map").visible, "The map makes room for the result")
	var time: float = race.race.time_s
	# And the time asks for a name. Letters go there and not to the shortcuts of the race.
	_check(race.name_entry.open and race.board_place == 0, "A first time is a best time")
	_type(race, "w")
	_check(race.name_entry.text == NameEntry.NOBODY, "Steering across the line types nothing")
	race.rolled_s = 1.0
	for letter: String in ["m", "i", "a", "1"]:
		_type(race, letter)
	_check(race.finished and race.name_entry.text == "MIA1", "The name is typed")
	_press(race, KEY_BACKSPACE)
	_press(race, KEY_ENTER)
	_check(race.finished and not race.name_entry.open, "Enter keeps the name first")
	_press(race, KEY_ENTER)
	_check(not race.finished and race.race.time_s == 0, "Retry clears the clock")
	loaded = LocalProfile.new(path)
	_check(loaded.board(HILLS.id)[0].name == "MIA" and loaded.player_name == "MIA", "Name kept")
	loaded.finish(HILLS.id, &"balanced", time + 1)
	loaded.finish(HILLS.id, COUPE.id, 9.0)
	loaded = LocalProfile.new(path)
	_check(is_equal_approx(loaded.best(HILLS.id, &"balanced"), time), "Slower time ignored")
	_check(loaded.best(HILLS.id, COUPE.id) == 9.0, "Independent car record")
	_check(is_inf(loaded.best(&"pacific_coast", COUPE.id)), "Independent course record")
	# When the file is truncated, then recover without applying partial settings
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{")
	file.close()
	loaded = LocalProfile.new(path)
	_check(
		not loaded.fullscreen and loaded.preset == 2 and loaded.records.is_empty(), "Safe defaults"
	)
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"version":"bad","preset":"LOW","fullscreen":true,"records":{}}')
	file.close()
	loaded = LocalProfile.new(path)
	_check(not loaded.fullscreen and loaded.preset == 2, "Reject wrong version type")
	_remove_profile(path)
	root.remove_child(scene)
	scene.free()
	await process_frame


func _profile_path() -> String:
	return "user://test-profile-%d.json" % OS.get_process_id()


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _remove_profile(path: String) -> void:
	for suffix: String in ["", ".tmp", ".bak", ".bak2"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)


func _damaged_profiles_keep_records() -> void:
	var path := _profile_path()
	# Given a valid record next to an unknown preset
	_write(path, '{"version":1,"preset":"ULTRA","fullscreen":true,"records":{"a/b":14.3}}')
	# When the profile is loaded and saved
	LocalProfile.new(path).save()
	# Then only the bad setting falls back
	var loaded := LocalProfile.new(path)
	_check(loaded.best(&"a", &"b") == 14.3, "Record survives an unknown preset")
	_check(loaded.fullscreen and loaded.preset == 2, "Only the unknown preset falls back")
	_remove_profile(path)
	# Given files this build cannot use, one after the other
	var foreign: Array[String] = ['{"version":2,"records":{"a/b":14.3}}', '{"version":1,"rec']
	for index in range(foreign.size()):
		_write(path, foreign[index])
		# When a new best time is saved
		loaded = LocalProfile.new(path)
		_check(loaded.records.is_empty(), "Unusable file gives defaults")
		loaded.finish(&"a", &"b", 20.0)
		# Then the old file is kept beside the new one
		var backup := path + (".bak" if index == 0 else ".bak2")
		_check(FileAccess.get_file_as_string(backup) == foreign[index], "Unusable file is kept")
		_check(LocalProfile.new(path).best(&"a", &"b") == 20.0, "New profile is saved")
	_remove_profile(path)


func _best_times_have_names() -> void:
	var path := _profile_path()
	# Given a profile from before the lists existed
	_write(path, '{"version":1,"records":{"a/slow":90.0,"a/fast":80.0,"b/fast":70.0}}')
	var profile := LocalProfile.new(path)
	# Then its times start the lists
	_check(profile.board(&"a").size() == 2 and profile.board(&"a")[0].car == "fast", "Old times")
	# When twelve people drive, the ten fastest stay in order
	for index in range(12):
		var place := profile.finish(&"a", &"fast", 100.0 - index * 5.0)
		if place >= 0:
			profile.sign_entry(&"a", place, NameEntry.clean("Zoë %d" % index))
	profile = LocalProfile.new(path)
	var board := profile.board(&"a")
	_check(board.size() == LocalProfile.BOARD_SIZE, "Ten times per track")
	for index in range(1, board.size()):
		_check(board[index - 1].seconds <= board[index].seconds, "Fastest first")
	_check(board[0].name == "ZOË 11" and board[0].seconds == 45.0, "Name and time survive")
	_check(profile.finish(&"a", &"fast", 200.0) == -1, "A slow time stays out")
	_check(profile.board(&"b").size() == 1 and profile.board(&"c").is_empty(), "Per track")
	# And a damaged list costs only its bad lines
	_write(
		path,
		(
			'{"version":1,"records":{"a/b":14.3},"name":7,"boards":{"a":[{"name":"X","car":"b",'
			+ '"seconds":14.3},{"seconds":-1},5],"b":3}}'
		)
	)
	profile = LocalProfile.new(path)
	_check(profile.board(&"a").size() == 1 and profile.best(&"a", &"b") == 14.3, "Good lines stay")
	_check(profile.player_name == NameEntry.NOBODY, "A bad name falls back")
	_remove_profile(path)
	# And names are short, in capitals and never empty
	_check(NameEntry.clean("  tim<b>-the_very long ") == "TIMB-THE_VER", "Clean name")
	var entry := NameEntry.new()
	entry.start("ANNA")
	var key := InputEventKey.new()
	key.keycode = KEY_BACKSPACE
	_check(entry.take(key) and entry.text == "" and entry.result() == "PLAYER", "Empty name")


## The headless display forgets the window mode, so these rules use a window of their own.
func _launch_flag_is_not_saved() -> void:
	# Given a windowed profile and a launch in fullscreen
	var path := _profile_path()
	var profile := LocalProfile.new(path)
	var window := Window.new()
	window.mode = Window.MODE_FULLSCREEN
	# When another setting is applied and saved
	profile.apply_quality(window)
	profile.save()
	# Then fullscreen holds for this session only
	_check(DisplayRules.is_fullscreen(window), "Launch stays in fullscreen")
	_check(not LocalProfile.new(path).fullscreen, "Launch flag is not stored")
	# When F11 is pressed, then the first press leaves fullscreen and the second returns
	profile.toggle_fullscreen(window)
	_check(window.mode == Window.MODE_WINDOWED, "F11 leaves a fullscreen launch")
	_check(not profile.fullscreen, "Windowed is the new choice")
	profile.toggle_fullscreen(window)
	_check(DisplayRules.is_fullscreen(window) and profile.fullscreen, "F11 returns to fullscreen")
	window.free()
	_remove_profile(path)


func _window_mode_belongs_to_the_player() -> void:
	# Given a maximised window
	var window := Window.new()
	window.mode = Window.MODE_MAXIMIZED
	# When a preset is applied, as on G and at the race start
	var profile := LocalProfile.new(_profile_path())
	profile.preset = 0
	profile.apply_quality(window)
	# Then only the quality changes
	_check(window.msaa_3d == Viewport.MSAA_DISABLED, "Preset applied")
	_check(window.mode == Window.MODE_MAXIMIZED, "The window stays maximised")
	window.free()


func _start_hint_and_times() -> void:
	var screen := Vector2i(2560, 1440)
	_check(RaceSelect.start_hint(Vector2i(1920, 1080), screen) == "", "Large window can start")
	_check(RaceSelect.start_hint(Vector2i(1600, 900), screen).begins_with("F11"), "F11 is offered")
	var small := Vector2i(1366, 768)
	_check(RaceSelect.start_hint(small, small).begins_with("NEED"), "Small screen is explained")
	_check(RaceTime.text(75.0) == "1:15.00", "Minutes and seconds")
	_check(RaceTime.text(14.3) == "0:14.30", "Short time")
	_check(RaceTime.text(59.996) == "1:00.00", "Rounded up to a full minute")
