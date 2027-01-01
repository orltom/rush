extends SceneTree
## Every sound is there, follows what the car does and never changes the drive.
## This proves the logic only. How it sounds needs ears.

const DT := 1.0 / 60
const RACE_SCENE := preload("res://race/coastal_race.tscn")
const SELECT_SCENE := preload("res://ui/race_select.tscn")

var failed := false
## One pair of ears for all states. Each state gets a frame of its own: thousands of volume
## changes within a single frame stall the audio server of Godot 4.5.1.
var sounds := CarSounds.new()
var road := TrackQuery.new(TrackCatalog.new().find(&"pacific_coast"))
var cars := VehicleCatalog.new().all()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok and not failed:
		push_error(message)
		failed = true


func _run() -> void:
	root.add_child(sounds)
	_buses_and_loops()
	_each_car_has_its_own_voice()
	_broken_voices_are_refused()
	_gears_follow_the_speed()
	await _levels_follow_the_intensity()
	await _exhaust_follows_the_pull()
	await _style_and_balance_differ()
	_contacts_sound_like_what_happened()
	_repeats_and_pairs_are_heard_once()
	_volumes_are_kept()
	_another_landscape_brings_its_music()
	await _race_makes_the_calls()
	await _music_never_restarts()
	if not failed:
		print("EVENT AUDIO_OK")
	await preload("res://tests/fixtures/quiet_exit.gd").settle(self)
	quit(1 if failed else 0)


func _buses_and_loops() -> void:
	# Given the bus layout of the project, then each kind of sound has a place
	for bus: StringName in [&"Music", &"Effects", &"Impacts"]:
		_check(AudioServer.get_bus_index(bus) > 0, "Bus %s" % bus)
	_check(AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter, "Limiter on the output")
	var duck := AudioServer.get_bus_effect(1, 0) as AudioEffectCompressor
	_check(duck.sidechain == &"Impacts", "Music gives way to impacts")
	# And everything that has to go on is imported as a loop
	for key: String in ["tyres", "brakes", "nitro", "wind"]:
		var loop: AudioStreamWAV = load("res://vehicles/sounds/driving/%s.wav" % key)
		_check(loop.loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s loops" % key)
	# Each landscape brings a piece that never ends before the race does
	for track in TrackCatalog.new().all():
		var music := track.music as AudioStreamOggVorbis
		_check(music != null and music.loop, "%s has music that loops" % track.id)


func _each_car_has_its_own_voice() -> void:
	# Given the three cars on offer, then no two of them share an engine
	var engines := {}
	for car in cars:
		_check(car.sound != null, "%s has a voice" % car.id)
		_check(car.sound.validation_error().is_empty(), "%s voice is valid" % car.id)
		for stream: AudioStreamWAV in car.sound.on_load + car.sound.off_load:
			_check(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Engine loops")
			engines[stream.resource_path] = true
		engines[car.sound.shift_up.resource_path] = true
		engines[car.sound.exhaust.resource_path] = true
	_check(engines.size() == 34, "Own engine and gearbox sounds for each car")
	# And a car without a voice still drives with one
	sounds.fit(preload("res://tests/fixtures/test_coupe.tres"))
	_check(sounds.gearbox.voice == CarSounds.FALLBACK, "Fourth car borrows a voice")


func _broken_voices_are_refused() -> void:
	var broken: VehicleSound = cars[0].sound.duplicate()
	broken.loop_rpm = PackedFloat32Array([1600, 3600])
	_check(not broken.validation_error().is_empty(), "Loop count checked")
	broken = cars[0].sound.duplicate()
	broken.gear_tops_mps = PackedFloat32Array([20, 15])
	_check(not broken.validation_error().is_empty(), "Gear order checked")
	broken = cars[0].sound.duplicate()
	broken.shift_up = null
	_check(broken.validation_error() == "Missing sound", "Missing sound found")
	var car: VehicleDefinition = cars[0].duplicate()
	car.sound = broken
	_check(car.validation_error() == "Missing sound", "The car reports its voice")


func _gears_follow_the_speed() -> void:
	for car in cars:
		# Given a car at full throttle
		var box := Gearbox.new(car.sound)
		var top := 0.0
		var ups := 0
		# When it accelerates and then brakes to a stop
		for tick in range(1500):
			box.advance(DT, tick * 0.05, 1.0)
			top = maxf(top, box.rpm)
			ups += int(box.shifted > 0)
			_check(box.shifted >= 0, "No gear is lost on the way up")
		# Then it shifts up gear by gear within its engine range
		_check(ups >= 3 and box.gear == ups, "%s shifts up" % car.id)
		_check(top <= car.sound.redline_rpm * 1.02, "%s stays below the limiter" % car.id)
		var downs := 0
		for tick in range(400):
			box.advance(DT, maxf(0.0, 75.0 - tick * 0.25), 0.0)
			downs += int(box.shifted < 0)
		_check(downs == ups and box.gear == 0, "%s shifts down again" % car.id)
		_check(is_equal_approx(roundf(box.rpm), car.sound.idle_rpm), "%s idles" % car.id)
	# A steady speed at the edge of a gear must not flutter
	var steady := Gearbox.new(cars[0].sound)
	var changes := 0
	for tick in range(600):
		steady.advance(DT, 16.6 + 0.4 * sin(tick * 0.2), 1.0)
		changes += absi(steady.shifted)
	_check(changes == 1, "One change at the edge of a gear")


## Hold one driving state for a while and return the levels.
func _heard(speed: float, command: DrivingCommand, steer := 0.0, boost := false) -> Dictionary:
	sounds.fit(cars[0])
	var car := VehicleController.new(cars[0])
	car.speed_mps = speed
	car.steer = steer
	car.steering_hold = steer
	car.boost = boost
	for tick in range(240):
		sounds.drive(DT, car, command)
	var levels := sounds.levels.duplicate()
	for tick in range(180):
		sounds.rest(DT)
	_check(sounds.levels.values().max() == 0.0, "Pause is silent")
	await process_frame
	return levels


func _pedals(throttle := 0.0, brake := 0.0) -> DrivingCommand:
	var command := DrivingCommand.new()
	command.throttle = throttle
	command.brake = brake
	return command


func _levels_follow_the_intensity() -> void:
	# Given a car at rest, then only the engine idles
	var idle := await _heard(0.0, _pedals())
	_check(idle.engine > 0.2 and idle.tyres + idle.brakes + idle.nitro == 0.0, "Idle")
	# When the throttle opens, then the engine comes forward
	var pulling := await _heard(0.0, _pedals(1.0))
	_check(pulling.engine > idle.engine * 1.5, "Throttle is louder than idle")
	# When braking harder or from more speed, then the brakes are louder
	var firm: float = (await _heard(50.0, _pedals(0.0, 1.0))).brakes
	_check(firm > (await _heard(50.0, _pedals(0.0, 0.4))).brakes + 0.2, "Harder braking is louder")
	_check(firm > (await _heard(10.0, _pedals(0.0, 1.0))).brakes + 0.2, "Faster braking is louder")
	_check((await _heard(0.0, _pedals(0.0, 1.0))).brakes == 0.0, "No brake noise at rest")
	# When turning harder, then the tyres speak up
	var hard: float = (await _heard(45.0, _pedals(), 1.0)).tyres
	_check(hard > (await _heard(45.0, _pedals(), 0.6)).tyres + 0.1, "Harder turning is louder")
	_check((await _heard(45.0, _pedals(), 0.1)).tyres == 0.0, "A light touch of the wheel is quiet")
	# When nitro fires, then the jet follows, faster is stronger
	var jet: float = (await _heard(60.0, _pedals(1.0), 0.0, true)).nitro
	_check(
		jet > (await _heard(10.0, _pedals(1.0), 0.0, true)).nitro + 0.1, "Nitro grows with speed"
	)
	# At a steady high speed the engine steps back and the wind takes over
	var cruise := await _heard(70.0, _pedals(1.0))
	_check(cruise.engine < pulling.engine * 0.75 and cruise.wind > 0.5, "Cruising rests the ear")


func _exhaust_follows_the_pull() -> void:
	# Given a car that accelerates gently or hard
	var peaks: Array[float] = []
	for pull: float in [2.0, 9.0]:
		sounds.fit(cars[0])
		var car := VehicleController.new(cars[0])
		var loudest := 0.0
		for tick in range(120):
			car.speed_mps += pull * DT
			sounds.drive(DT, car, _pedals(1.0))
			loudest = maxf(loudest, sounds.levels.exhaust)
		peaks.append(loudest)
		await process_frame
		if pull == 9.0:
			# When the throttle closes at high engine speed, then the pipe bangs
			_check(sounds.pops.is_empty() or sounds.gearbox.shift_s > 0.0, "Quiet under power")
			while sounds.gearbox.rpm < sounds.gearbox.voice.redline_rpm * 0.8:
				car.speed_mps += pull * DT
				sounds.drive(DT, car, _pedals(1.0))
			sounds.drive(DT, car, _pedals())
			_check(sounds.pops.size() >= 2, "Bangs on the overrun")
	# Then the harder pull brings out more of the exhaust
	_check(peaks[1] > peaks[0] + 0.3, "Exhaust grows with acceleration")


func _style_and_balance_differ() -> void:
	# Given the same car at the same speed, driven calmly or hard before
	var loud: Array[float] = []
	var temper: Array[float] = []
	for gas: float in [0.25, 1.0]:
		sounds.fit(cars[0])
		var car := VehicleController.new(cars[0])
		car.speed_mps = 25.0
		for tick in range(240):
			sounds.drive(DT, car, _pedals(gas))
		temper.append(sounds.temper)
		for tick in range(40):
			sounds.drive(DT, car, _pedals(1.0))
		var sum := 0.0
		for loop in sounds._on:
			sum += loop.volume_linear
		loud.append(sum)
		await process_frame
	# Then the style is told apart and the hard drive sounds stronger
	_check(temper[1] > temper[0] + 0.4, "Driving style is read")
	_check(loud[1] > loud[0], "A hard drive sounds stronger")
	# And the cars bring their own balance
	_check(cars[1].sound.exhaust_gain > cars[2].sound.exhaust_gain, "The V8 has the loud pipe")
	_check(cars[2].sound.tyre_gain > cars[1].sound.tyre_gain, "The light car talks with tyres")
	var broken: VehicleSound = cars[0].sound.duplicate()
	broken.pop_gain = 9.0
	_check(broken.validation_error() == "Gain out of range", "Gains checked")


func _contact(gap: Vector2, own: Vector2, other: Vector2) -> StringName:
	var car := VehicleController.new(cars[0])
	var second := VehicleController.new(cars[1])
	car.distance_m = 200.0
	second.distance_m = 200.0 + gap.y
	second.offset_m = gap.x
	car.lateral_mps = own.x
	car.speed_mps = own.y
	second.lateral_mps = other.x
	second.speed_mps = other.y
	car.contact(second)
	return ImpactSounds.kind_of(car, road, car.crashes > 0)


func _rail(sideways: float, side: float, speed := 30.0) -> StringName:
	var car := VehicleController.new(cars[0])
	car.distance_m = 150.0
	car.offset_m = side * (road.rail_limit_m - 0.01)
	car.speed_mps = speed
	car.lateral_mps = side * sideways
	car.advance(DT, DrivingCommand.new(), road)
	return ImpactSounds.kind_of(car, road, car.crashes > 0)


func _contacts_sound_like_what_happened() -> void:
	var beside := Vector2(2.0, 0.0)
	var ahead := Vector2(0.0, 4.3)
	_check(_contact(beside, Vector2(1.5, 30), Vector2(0, 30)) == &"touch", "Light touch")
	_check(_contact(beside, Vector2(8, 30), Vector2(0, 30)) == &"swipe", "Side against side")
	_check(_contact(ahead, Vector2(0, 40), Vector2(0, 30)) == &"ram", "Nose into tail")
	_check(_contact(ahead, Vector2(0, 60), Vector2(0, 20)) == &"wreck_car", "Heavy car crash")
	_check(_rail(3.0, 1.0) == &"graze", "Along the rail")
	_check(_rail(10.0, 1.0) == &"rail", "Against the rail")
	_check(_rail(18.0, 1.0) == &"wreck_rail", "Crash at the rail")
	_check(_rail(24.0, -1.0, 50.0) == &"wreck_edge", "Over the edge")
	# Harder and heavier is louder
	var light := VehicleController.new(cars[2])
	var heavy := VehicleController.new(cars[1])
	light.hit_mps = 10.0
	heavy.hit_mps = 10.0
	var base := ImpactSounds.strength_of(light)
	_check(ImpactSounds.strength_of(heavy) > base, "The heavier car hits harder")
	light.hit_mps = 20.0
	_check(ImpactSounds.strength_of(light) > base, "The faster hit is louder")


func _repeats_and_pairs_are_heard_once() -> void:
	# Given two cars that rub along each other
	var impacts := ImpactSounds.new()
	root.add_child(impacts)
	var car := VehicleController.new(cars[0])
	var other := VehicleController.new(cars[1])
	for each: VehicleController in [car, other]:
		each.hit_mps = 6.0
		each.hit_at = Vector2(VehicleController.CAR_WIDTH * 0.5, 0.5)
	# When both report the contact for ten ticks
	for tick in range(10):
		impacts.advance(DT)
		impacts.hit(car, road, Vector3.ZERO, false)
		impacts.hit(other, road, Vector3(1, 0, 0), false)
	# Then it is one sound, and a much harder blow still breaks through
	_check(impacts.played == [&"swipe"], "One contact, one sound")
	car.hit_mps = 20.0
	impacts.advance(DT)
	impacts.hit(car, road, Vector3.ZERO, false)
	_check(impacts.played.size() == 2, "A harder blow is heard at once")
	# And no take is played twice in a row
	var last := -1
	for turn in range(20):
		impacts._play(&"ram", Vector3.ZERO, 0.5, 1440.0)
		_check(impacts._last_take[&"ram"] != last, "Takes alternate")
		last = impacts._last_take[&"ram"]
	impacts.clear()
	impacts.free()


func _volumes_are_kept() -> void:
	# Given a private profile
	var path := "user://test-audio-%d.json" % OS.get_process_id()
	var scene := SELECT_SCENE.instantiate()
	scene.profile = LocalProfile.new(path)
	root.add_child(scene)
	# When the music goes down two steps, the effects up one and the sound off
	_press(scene, KEY_UP)
	_check(scene.focus == 3, "Effects row")
	_press(scene, KEY_RIGHT)
	_press(scene, KEY_UP)
	_press(scene, KEY_LEFT)
	_press(scene, KEY_LEFT)
	_press(scene, KEY_N)
	# Then the buses follow separately and a new start finds the same values
	var loaded := LocalProfile.new(path)
	_check(loaded.music == 5 and loaded.effects == 8 and loaded.muted, "Volumes survive")
	var music := AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(&"Music"))
	var effects := AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(&"Effects"))
	_check(is_equal_approx(music, 0.25) and is_equal_approx(effects, 0.64), "Separate buses")
	_check(AudioServer.is_bus_mute(0), "N mutes everything")
	_press(scene, KEY_N)
	_check(not AudioServer.is_bus_mute(0), "N brings the sound back")
	for step in range(12):
		_press(scene, KEY_LEFT)
	_check(scene.profile.music == 0 and AudioServer.is_bus_mute(1), "Zero is silent")
	# And a damaged volume falls back alone
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"version":1,"music":99,"effects":3,"records":{"a/b":9.5}}')
	file.close()
	loaded = LocalProfile.new(path)
	_check(loaded.music == 7 and loaded.effects == 3, "Only the bad volume falls back")
	_check(loaded.best(&"a", &"b") == 9.5, "Records stay")
	DirAccess.remove_absolute(path)
	root.remove_child(scene)
	scene.free()


func _another_landscape_brings_its_music() -> void:
	# Given a second track with a piece of its own and a third without one
	var second: TrackDefinition = preload("res://tests/fixtures/hills.tres").duplicate()
	second.music = tracks_music().duplicate()
	var third: TrackDefinition = second.duplicate()
	third.id = &"silent"
	third.music = null
	var scene := SELECT_SCENE.instantiate()
	scene.profile = LocalProfile.new("user://test-none-%d.json" % OS.get_process_id())
	scene.tracks = (
		[TrackCatalog.new().find(&"pacific_coast"), second, third] as Array[TrackDefinition]
	)
	root.add_child(scene)
	# When the player browses the tracks, then the music follows the landscape
	_press(scene, KEY_DOWN)
	_press(scene, KEY_RIGHT)
	_check(scene._music.stream == second.music and scene._music.playing, "Own music per track")
	_press(scene, KEY_RIGHT)
	_check(scene._music.stream == second.music, "A track without music keeps the last one")
	root.remove_child(scene)
	scene.free()


func tracks_music() -> AudioStream:
	return TrackCatalog.new().find(&"pacific_coast").music


func _press(scene: Node, keycode: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = keycode
	key.pressed = true
	scene._unhandled_key_input(key)


func _race_makes_the_calls() -> void:
	# Given a race on the grid
	var scene := RACE_SCENE.instantiate()
	root.add_child(scene)
	await physics_frame
	await physics_frame
	_check(scene.calls.stream == RaceCalls.COUNT, "Three is counted")
	_check(scene.rival_views.size() == 5, "Rivals can be heard")
	# When the light turns, the player crashes and then finishes
	for tick in range(200):
		await physics_frame
	_check(scene.calls.stream == RaceCalls.GO, "GO is called")
	scene.driver.distance_m = 200.0
	scene.driver.speed_mps = 40.0
	scene.driver.lateral_mps = 18.0
	scene.driver.offset_m = scene.road.rail_limit_m - 0.01
	await physics_frame
	await physics_frame
	_check(scene.impacts.played.has(&"wreck_rail"), "The crash is heard in the race")
	# The end of a wreck runs in slow motion, so wait for the car and not for a time.
	var waited := 0
	while (scene.driver.reset_s > 0.0 or scene.crash_pace < 1.0) and waited < 300:
		await physics_frame
		waited += 1
	_check(waited < 300, "The car is back on the road")
	scene.driver.distance_m = scene.road.length_m - 0.01
	scene.driver.speed_mps = 40.0
	await physics_frame
	await physics_frame
	_check(scene.finished and scene.calls.stream == RaceCalls.FINISH, "The finish is called")
	root.remove_child(scene)
	scene.free()
	await process_frame


func _music_never_restarts() -> void:
	# Given the menu with music
	var path := "user://test-music-%d.json" % OS.get_process_id()
	var scene := SELECT_SCENE.instantiate()
	scene.profile = LocalProfile.new(path)
	root.add_child(scene)
	var music: AudioStreamPlayer = scene._music
	_check(music.playing and music.bus == &"Music", "Music plays in the menu")
	# When a race starts and is left again
	var playback := music.get_stream_playback()
	_press(scene, KEY_ENTER)
	await physics_frame
	_check(music.playing and music.get_stream_playback() == playback, "It goes on in the race")
	# Then it also runs over its own end without a break
	music.seek(music.stream.get_length() - 0.05)
	for wait in range(12):
		OS.delay_msec(25)
		await physics_frame
	_check(music.playing and music.get_playback_position() < 5.0, "The loop closes in the race")
	playback = music.get_stream_playback()
	scene.race._pause()
	_press(scene, KEY_N)
	scene.race._refresh()
	var lines: Array = scene.race.get_node("HUD/Pause").get_children().map(
		func(line: Label) -> String: return line.text
	)
	_check(lines.has("SOUND  OFF"), "Pause shows the mute")
	_press(scene, KEY_N)
	_press(scene, KEY_M)
	_check(music.playing and music.get_stream_playback() == playback, "And back in the menu")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	root.remove_child(scene)
	scene.free()
	await process_frame
