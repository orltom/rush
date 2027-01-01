extends SceneTree
## Checks which sounds play and how loud they are set. How it sounds needs the owner's ears.

const DT := 1.0 / 60.0
const GAME := preload("res://main.tscn")
const Quiet := preload("res://shared/quiet_exit.gd")

var _failed := false
var _road: TrackQuery
var _ears: CarSounds


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_road = TrackQuery.new(preload("res://tracks/short_coast.tres"))
	_ears = CarSounds.new()
	root.add_child(_ears)
	_every_sound_has_its_bus_and_loop()
	_broken_voice_is_refused()
	_gears_follow_the_speed()
	await _levels_follow_the_driving()
	await _exhaust_bangs_when_the_throttle_closes()
	_contacts_sound_like_what_happened()
	_one_contact_is_heard_once()
	_ears.queue_free()
	await _keys_set_volume_and_mute()
	await _race_calls_its_events()
	if not _failed:
		print("Race audio scenarios passed")
	await Quiet.settle(self)
	quit(1 if _failed else 0)


func _every_sound_has_its_bus_and_loop() -> void:
	# Given the project's bus layout.
	var music_bus := AudioServer.get_bus_index(&"Music")
	# When the buses are read, then effects and music can be set apart and the output is limited.
	for bus: StringName in [&"Music", &"Effects", &"Impacts"]:
		_expect(AudioServer.get_bus_index(bus) > 0, "Bus %s exists" % bus)
	_expect(AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter, "The output is limited")
	var duck := AudioServer.get_bus_effect(music_bus, 0) as AudioEffectCompressor
	_expect(duck != null and duck.sidechain == &"Impacts", "Impacts lower the music")
	# Then every lasting sound is a loop, and the route brings its music.
	var lasting: Array[AudioStream] = CarSounds.FALLBACK.on_load + CarSounds.FALLBACK.off_load
	lasting.append(CarSounds.FALLBACK.exhaust)
	for key: String in ["tyres", "brakes", "nitro", "wind"]:
		lasting.append(load("res://vehicles/sounds/driving/%s.wav" % key))
	for loop: AudioStreamWAV in lasting:
		_expect(loop.loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s loops" % loop.resource_path)
	var piece := _road.definition.music as AudioStreamOggVorbis
	_expect(piece != null and piece.loop, "The short route has looping music")


func _broken_voice_is_refused() -> void:
	# Given the car's voice.
	var voice := CarSounds.FALLBACK
	_expect(voice.validation_error().is_empty(), "The voice is valid")
	# When a sound is missing or the gears are out of order, then the voice reports it.
	var broken := voice.duplicate() as VehicleSound
	broken.shift_up = null
	_expect(broken.validation_error() == "Missing sound", "A missing sound is found")
	broken = voice.duplicate() as VehicleSound
	broken.gear_tops_mps = PackedFloat32Array([20, 15])
	_expect(not broken.validation_error().is_empty(), "Gear order is checked")


func _gears_follow_the_speed() -> void:
	# Given a gearbox at rest.
	var box := Gearbox.new(CarSounds.FALLBACK)
	var ups := 0
	var downs := 0
	var top := 0.0
	# When the car accelerates to 75 m/s and brakes to a stop.
	for tick in range(1500):
		box.advance(DT, tick * 0.05, 1.0)
		ups += int(box.shifted > 0)
		top = maxf(top, box.rpm)
	for tick in range(400):
		box.advance(DT, maxf(0.0, 75.0 - tick * 0.25), 0.0)
		downs += int(box.shifted < 0)
	# Then it shifts up and down in step and returns to idle.
	_expect(ups >= 3 and downs == ups and box.gear == 0, "Gears follow the speed")
	_expect(top <= box.voice.redline_rpm * 1.02, "The engine stays below its limit")
	_expect(is_equal_approx(roundf(box.rpm), box.voice.idle_rpm), "The engine idles at rest")


func _levels_follow_the_driving() -> void:
	# Given a car at rest, then only the engine is heard.
	var idle := await _heard(0.0, _pedals())
	_expect(idle.engine > 0.2, "The engine idles")
	_expect(idle.tyres + idle.brakes + idle.nitro == 0.0, "Nothing else sounds at rest")
	# When the player accelerates, brakes, turns or fires nitro harder, then it gets louder.
	var pulling := await _heard(0.0, _pedals(1.0))
	_expect(pulling.engine > idle.engine * 1.5, "Throttle is louder than idle")
	var firm := await _heard(50.0, _pedals(0.0, 1.0))
	var soft := await _heard(50.0, _pedals(0.0, 0.4))
	_expect(firm.brakes > soft.brakes + 0.2, "Harder braking is louder")
	var hard := await _heard(45.0, _pedals(), 1.0)
	var light := await _heard(45.0, _pedals(), 0.1)
	_expect(hard.tyres > 0.5 and light.tyres == 0.0, "Tyres speak up in a hard turn")
	var fast := await _heard(60.0, _pedals(1.0), 0.0, true)
	var slow := await _heard(10.0, _pedals(1.0), 0.0, true)
	_expect(fast.nitro > slow.nitro + 0.1 and slow.nitro > 0.3, "Nitro is heard and grows")


func _exhaust_bangs_when_the_throttle_closes() -> void:
	# Given a car pulling at high engine speed.
	var car := VehicleController.new(VehicleDefinition.new(), _road)
	_ears.fit(car.profile)
	while _ears.gearbox.rpm < _ears.gearbox.voice.redline_rpm * 0.8:
		car.speed_mps += 9.0 * DT
		_ears.drive(DT, car, _pedals(1.0))
	# When the player lifts the throttle, then bangs follow.
	_ears.drive(DT, car, _pedals())
	_expect(_ears.pops.size() >= 2, "The exhaust bangs on the overrun")
	await process_frame


func _contacts_sound_like_what_happened() -> void:
	var beside := Vector2(2.0, 0.0)
	var ahead := Vector2(0.0, 4.3)
	# Given two cars next to or behind each other, when they meet at a given speed (sideways,
	# forwards), then the kind of sound fits the contact.
	_expect(_contact(beside, Vector2(1.5, 30)) == &"touch", "A light touch")
	_expect(_contact(beside, Vector2(8, 30)) == &"swipe", "Side against side")
	_expect(_contact(ahead, Vector2(0, 40)) == &"ram", "Nose into tail")
	_expect(_contact(ahead, Vector2(0, 60)) == &"wreck_car", "A heavy car crash")
	# Given a car at the edge, when it slides outwards, then the rail answers.
	_expect(_rail(3.0) == &"graze", "Along the rail")
	_expect(_rail(9.0) == &"rail", "Against the rail")
	_expect(_rail(18.0) == &"wreck_rail", "A crash at the rail")


func _one_contact_is_heard_once() -> void:
	# Given two cars that rub along each other.
	var impacts := ImpactSounds.new()
	root.add_child(impacts)
	var car := VehicleController.new(VehicleDefinition.new(), _road)
	var other := VehicleController.new(VehicleDefinition.new(), _road)
	for each: VehicleController in [car, other]:
		each.hit_mps = 6.0
		each.hit_at = Vector2(VehicleController.HALF_WIDTH_M, 0.5)
	# When both report the contact for ten ticks.
	for tick in range(10):
		impacts.advance(DT)
		impacts.hit(car, _road, Vector3.ZERO, false)
		impacts.hit(other, _road, Vector3.RIGHT, false)
	# Then one sound plays, and a much harder blow is still heard.
	_expect(impacts.played == [&"swipe"], "One contact makes one sound")
	car.hit_mps = 20.0
	impacts.advance(DT)
	impacts.hit(car, _road, Vector3.ZERO, false)
	_expect(impacts.played.size() == 2, "A harder blow is heard at once")
	impacts.queue_free()


func _keys_set_volume_and_mute() -> void:
	# Given the start menu.
	change_scene_to_packed(GAME)
	await scene_changed
	var screen := current_scene as RaceScreen
	var status := screen.get_node("HUD/Sound") as Label
	_expect(_volume(&"Music") == _volume(&"Effects"), "Both volumes start equal")
	_expect(not AudioServer.is_bus_mute(0), "Sound starts switched on")
	# When the player lowers the music twice and raises the effects once while holding Shift.
	await _tap(KEY_1)
	await _tap(KEY_1)
	await _tap(KEY_4, true)
	# Then each bus follows its own keys and the screen shows the values.
	_expect(is_equal_approx(_volume(&"Music"), 0.25), "Music follows its keys")
	_expect(is_equal_approx(_volume(&"Effects"), 0.64), "Effects follow their keys")
	_expect("music 5" in status.text and "effects 8" in status.text, "The values are shown")
	# When N is pressed twice, then all sound goes off and comes back at the same volumes.
	await _tap(KEY_N)
	_expect(AudioServer.is_bus_mute(0) and "sound off" in status.text, "N mutes the game")
	await _tap(KEY_N)
	_expect(not AudioServer.is_bus_mute(0), "N brings the sound back")
	_expect(is_equal_approx(_volume(&"Music"), 0.25), "Mute keeps the volume")
	# When a volume passes either end, then it stops at silent or full.
	for press in range(12):
		await _tap(KEY_1)
		await _tap(KEY_4)
	var music_bus := AudioServer.get_bus_index(&"Music")
	_expect(AudioServer.is_bus_mute(music_bus), "Zero is silent")
	_expect(is_equal_approx(_volume(&"Effects"), 1.0), "Effects stop at full volume")
	await _tap(KEY_2)
	_expect(not AudioServer.is_bus_mute(music_bus), "Music comes back from zero")


func _race_calls_its_events() -> void:
	# Given the menu with the music of the short route.
	var screen := current_scene as RaceScreen
	var sound := screen.sound
	var playback := sound.music.get_stream_playback()
	_expect(sound.music.playing, "Music plays in the menu")
	_expect(sound.music.stream == _road.definition.music, "The route's own music plays")
	# When the race starts, then the count and GO are heard.
	await _tap(KEY_ENTER)
	await _ticks(2)
	_expect(screen.race != null, "Enter starts the race")
	_expect(sound.calls.stream == RaceCalls.COUNT, "The count is heard")
	await _ticks(185)
	_expect(screen.race.phase == RaceDirector.Phase.RACING, "The race is on")
	_expect(sound.calls.stream == RaceCalls.GO, "GO is heard")
	# When the player's car crashes into the rail in the tunnel, then the crash echoes.
	var car := screen.race.player.vehicle
	car.distance_m = 340.0
	car.speed_mps = 40.0
	car.offset_m = _road.half_width_m - VehicleController.HALF_WIDTH_M
	car.lateral_mps = 18.0
	await _ticks(2)
	_expect(sound.impacts.played.has(&"wreck_rail"), "The crash is heard")
	var effects := AudioServer.get_bus_index(&"Effects")
	_expect(AudioServer.is_bus_effect_enabled(effects, 0), "The tunnel echoes")
	# When the player finishes, then the finish is heard and the driving sounds fade.
	car.reset_s = 0.0
	car.distance_m = _road.length_m - 0.01
	car.speed_mps = 40.0
	await _ticks(3)
	_expect(screen.race.phase == RaceDirector.Phase.FINISHED, "The race is over")
	_expect(sound.calls.stream == RaceCalls.FINISH, "The finish is heard")
	_expect(not AudioServer.is_bus_effect_enabled(effects, 0), "The echo ends with the tunnel")
	await _ticks(120)
	_expect(sound.car.levels.values().max() == 0.0, "The car is silent after the finish")
	# When the player races again, then the music goes on and the count starts afresh.
	await _tap(KEY_ENTER)
	await _ticks(2)
	_expect(sound.calls.stream == RaceCalls.COUNT, "The next race is counted in")
	_expect(
		sound.music.playing and sound.music.get_stream_playback() == playback,
		"The music never restarts"
	)
	_expect(sound.mix.music == 1 and sound.mix.effects == 10, "Volumes last for the session")


## Hold one driving state for a while, return its levels and fade out again.
func _heard(speed: float, command: DrivingCommand, steer := 0.0, boost := false) -> Dictionary:
	var car := VehicleController.new(VehicleDefinition.new(), _road)
	car.speed_mps = speed
	car.steer = steer
	car.steering_hold = absf(steer)
	car.boost = boost
	_ears.fit(car.profile)
	for tick in range(240):
		_ears.drive(DT, car, command)
	var levels := _ears.levels.duplicate()
	for tick in range(180):
		_ears.rest(DT)
	# Thousands of volume changes in one frame stall the audio server.
	await process_frame
	return levels


func _pedals(throttle := 0.0, brake := 0.0) -> DrivingCommand:
	var command := DrivingCommand.new()
	command.throttle = throttle
	command.brake = brake
	return command


func _contact(gap: Vector2, own: Vector2) -> StringName:
	var car := VehicleController.new(VehicleDefinition.new(), _road)
	var other := VehicleController.new(VehicleDefinition.new(), _road)
	car.distance_m = 200.0
	car.offset_m = 0.0
	car.lateral_mps = own.x
	car.speed_mps = own.y
	other.distance_m = 200.0 + gap.y
	other.offset_m = gap.x
	other.speed_mps = 30.0
	car.contact(other)
	return ImpactSounds.kind_of(car, _road, car.reset_s > 0.0)


func _rail(sideways_mps: float) -> StringName:
	var car := VehicleController.new(VehicleDefinition.new(), _road)
	car.distance_m = 150.0
	car.offset_m = _road.half_width_m - VehicleController.HALF_WIDTH_M
	car.speed_mps = 40.0
	car.lateral_mps = sideways_mps
	car.step(DrivingCommand.new(), DT)
	return ImpactSounds.kind_of(car, _road, car.reset_s > 0.0)


func _volume(bus: StringName) -> float:
	return AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(bus))


func _ticks(count: int) -> void:
	for tick in range(count):
		await physics_frame


func _tap(code: Key, shift := false) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.shift_pressed = shift
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)
