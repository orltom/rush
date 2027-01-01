extends SceneTree
## Checks that the three cars differ, load with their own model and image, and that every car
## on the road has a plate, dark glass and lights. How they look needs the owner's eyes.

const DT := 1.0 / 60.0
const GAME := preload("res://main.tscn")
const TRACK := preload("res://tracks/short_coast.tres")
const Quiet := preload("res://shared/quiet_exit.gd")

var _failed := false
var _cars: Array[VehicleDefinition] = VehicleCatalog.new().all()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_catalog_offers_three_cars()
	_broken_cars_are_refused()
	_cars_drive_differently()
	_every_car_finishes_the_route()
	_bodies_differ_and_fit_the_road()
	_car_is_shown_before_the_first_tick()
	await _player_picks_a_car()
	await _race_shows_every_car_complete()
	await _another_car_for_the_next_race()
	if not _failed:
		print("Car scenarios passed")
	await Quiet.settle(self)
	quit(1 if _failed else 0)


func _catalog_offers_three_cars() -> void:
	# Given the catalog, when its cars are read.
	var ids := _cars.map(func(car: VehicleDefinition) -> StringName: return car.id)
	# Then three valid cars come in a stable order, each with its own image and engine.
	_expect(ids == [&"balanced", &"power", &"handling"], "Three cars in a stable order")
	var images := {}
	var engines := {}
	for car in _cars:
		_expect(car.validation_error().is_empty(), "%s is valid" % car.id)
		_expect(car.preview.resource_path.get_file() == "%s.png" % car.id, "Own image")
		images[car.preview] = true
		engines[car.sound.on_load[0]] = true
	_expect(images.size() == 3 and engines.size() == 3, "Images and engines are not shared")


func _broken_cars_are_refused() -> void:
	# Given a catalog and copies of a valid car with one broken value each.
	var catalog := VehicleCatalog.new()
	var changes := {
		"id": &"balanced",
		"display_name": " ",
		"body": &"boat",
		"model": null,
		"preview": null,
		"mass_kg": 0.0,
		"power_w": INF,
		"grip": NAN,
		"steer_limit": 0.0,
	}
	for field: String in changes:
		var car := _cars[0].duplicate() as VehicleDefinition
		car.id = &"fourth"
		_expect(car.validation_error().is_empty(), "The copy starts valid")
		car.set(field, changes[field])
		# When it is registered, then the catalog refuses it. A used ID is refused as well.
		_expect(not catalog.register(car), "A car with a bad %s is refused" % field)
	_expect(catalog.all().size() == 3, "The offer stays the same")


func _cars_drive_differently() -> void:
	# Given the three cars on the same road.
	var pace := {}
	var stop_m := {}
	var reply := {}
	for profile in _cars:
		var command := DrivingCommand.new()
		command.throttle = 1.0
		var car := _new_car(profile)
		# When each one accelerates for six seconds, brakes from 50 m/s and steers at 40 m/s.
		for tick in range(360):
			_hold_station(car)
			car.step(command, DT)
		pace[profile.id] = car.speed_mps
		car = _new_car(profile)
		car.speed_mps = 50.0
		command.throttle = 0.0
		command.brake = 1.0
		while car.speed_mps > 0.0:
			car.step(command, DT)
		stop_m[profile.id] = car.distance_m
		car = _new_car(profile)
		car.speed_mps = 40.0
		command.brake = 0.0
		command.steer = 1.0
		for tick in range(12):
			car.step(command, DT)
		reply[profile.id] = car.lateral_mps
	# Then Power is the fastest, Handling stops and turns in best, and Balanced lies between.
	_expect(pace.power > pace.balanced and pace.balanced > pace.handling, "Order of pace")
	_expect(stop_m.power > stop_m.balanced and stop_m.balanced > stop_m.handling, "Braking")
	_expect(reply.handling > reply.balanced and reply.balanced > reply.power, "Order of agility")


func _every_car_finishes_the_route() -> void:
	# Given a race with each car as the player's, when a simple driver holds its lane.
	for index in range(_cars.size()):
		var offer: Array[VehicleDefinition] = [_cars[(index + 1) % 3], _cars[(index + 2) % 3]]
		var race := RaceDirector.new(TrackQuery.new(TRACK), _cars[index], offer)
		var car := race.player.vehicle
		var lane := car.offset_m
		var command := DrivingCommand.new()
		command.throttle = 1.0
		for tick in range(3600):
			command.steer = clampf((lane - car.offset_m) * 0.3 - car.lateral_mps * 0.08, -1.0, 1.0)
			race.advance(DT, command)
			if race.phase == RaceDirector.Phase.FINISHED:
				break
		# Then the car reaches the finish, and the rivals drive with their own limits.
		_expect(race.phase == RaceDirector.Phase.FINISHED, "%s finishes" % _cars[index].id)
		_expect(race.entrants[0].vehicle.profile == offer[0], "First rival car")
		_expect(race.entrants[1].vehicle.profile == offer[1], "Second rival car")
		_expect(race.entrants[2].vehicle.profile == offer[0], "Rivals take turns")


func _bodies_differ_and_fit_the_road() -> void:
	# Given the three models, when their outlines are compared.
	var heights := {}
	for car in _cars:
		var node := Node3D.new()
		SportsCar.dress(node, car)
		var outline := (node.get_node("Body") as MeshInstance3D).mesh.get_aabb()
		for part: String in ["Glazing", "Canopy", "CarbonRoof"]:
			if node.has_node(part):
				outline = outline.merge((node.get_node(part) as MeshInstance3D).mesh.get_aabb())
		heights[roundi(outline.size.y * 100.0)] = true
		# Then no body reaches beyond the shape that counts for contacts.
		_expect(outline.size.x <= VehicleController.HALF_WIDTH_M * 2.0, "%s width" % car.id)
		_expect(outline.size.z <= VehicleController.LENGTH_M, "%s length" % car.id)
		node.free()
	_expect(heights.size() == 3, "Three different silhouettes")


func _car_is_shown_before_the_first_tick() -> void:
	# Given a car on the grid and a step time of zero, as before the first tick of the game.
	var view := CarView.new()
	root.add_child(view)
	view.wear(_cars[0])
	# When the car is shown.
	view.follow(0.0, _new_car(_cars[0]), TrackQuery.new(TRACK), {})
	# Then it has a valid place. Otherwise the engine sound of a rival would hang.
	_expect(view.transform.is_finite(), "The car has a place")
	view.free()


func _player_picks_a_car() -> void:
	# Given the start menu with the first car.
	change_scene_to_packed(GAME)
	await scene_changed
	var screen := current_scene as RaceScreen
	_expect(_shows(screen, 0), "The first car is shown")
	# When the player steps through the cars, then name, image and model follow.
	await _tap(KEY_RIGHT)
	_expect(_shows(screen, 1), "Right shows the next car")
	await _tap(KEY_D)
	_expect(_shows(screen, 2), "D shows the third car")
	await _tap(KEY_RIGHT)
	_expect(_shows(screen, 0), "After the last car the first one comes back")
	await _tap(KEY_LEFT)
	_expect(_shows(screen, 2), "Left goes back")
	await _tap(KEY_A)
	_expect(_shows(screen, 1), "A goes back")


func _race_shows_every_car_complete() -> void:
	# Given Power as the picked car.
	var screen := current_scene as RaceScreen
	# When the race starts and the steering keys are pressed.
	await _tap(KEY_ENTER)
	_expect(screen.race != null, "Enter starts the race")
	await _tap(KEY_RIGHT)
	_expect(screen.selected == 1, "Steering does not change the car")
	_expect(screen.race.player.vehicle.profile == _cars[1], "The player drives the picked car")
	var ids: Array[StringName] = []
	for entrant in screen.race.entrants:
		ids.append(entrant.vehicle.profile.id)
	_expect(ids.slice(0, 3) == [&"handling", &"balanced", &"power"], "All cars are in the race")
	# Then each racer has its own look and number, dark rear glass and two tail lamps.
	var racers: Array[Node3D] = [screen.get_node("Car")]
	racers.append_array(screen.rivals)
	var looks := {}
	var digits := {}
	for racer in racers:
		var plate := racer.get_node("Registration") as MeshInstance3D
		digits[(plate.get_node("Digit") as MeshInstance3D).mesh.get_aabb()] = true
		var paint := _paint(racer)
		looks["%s %s" % [plate.mesh.get_aabb(), paint.get_shader_parameter("paint")]] = true
		for part: String in ["Glazing", "TailLampLeft", "TailLampRight", "Headlights"]:
			_expect(racer.has_node(part), "Every racer has %s" % part)
	_expect(racers.size() == 6 and looks.size() == 6, "No two racers look alike")
	_expect(digits.size() == 6, "Every racer has its own number")
	# And traffic uses other bodies. Its plate, glass and lamps are part of one drawing.
	_expect(screen.civilians.size() == 2, "Traffic is on the road")
	for civilian in screen.civilians:
		_expect(not civilian.has_node("Registration"), "Traffic is no racing car")
		_expect(_paint(civilian).get_shader_parameter("look") != null, "Traffic has its drawing")
	# When dusk has come, then the paint of every car follows the light.
	screen.race.time_s = 30.0
	await physics_frame
	await physics_frame
	racers.append_array(screen.civilians)
	for car in racers:
		_expect(_paint(car).get_shader_parameter("dusk") == 1.0, "The car stands in the dusk")
		_expect(_paint(car).get_shader_parameter("tunnel") == Vector2(300, 380), "Tunnel known")


func _another_car_for_the_next_race() -> void:
	# Given a finished race.
	var screen := current_scene as RaceScreen
	while screen.race.phase == RaceDirector.Phase.COUNTDOWN:
		await physics_frame
	for tick in range(90):
		await physics_frame
	screen.race.player.vehicle.distance_m = TRACK.length_m - 0.01
	screen.race.player.vehicle.speed_mps = 40.0
	for tick in range(3):
		await physics_frame
	_expect((screen.get_node("HUD/Overlay") as Control).visible, "The result is shown")
	var engine := screen.rivals[0].engine
	_expect(engine.stream == _cars[2].sound.on_load[2], "A rival has the engine of its car")
	var loud := engine.volume_linear
	for tick in range(30):
		await physics_frame
	_expect(loud > 0.1 and engine.volume_linear < loud, "Rival engines fade after the finish")
	var nodes := get_node_count()
	# When the player picks the next car and races again.
	await _tap(KEY_RIGHT)
	await _tap(KEY_ENTER)
	# Then the new race uses it, and nothing of the old cars is left behind.
	_expect(screen.race.player.vehicle.profile == _cars[2], "The next race uses the new car")
	_expect(_shows(screen, 2), "The new car is on the road")
	_expect(screen.rivals.size() == 5 and absi(get_node_count() - nodes) < 60, "Cars are reused")


## Name, image and model on screen belong to the car at this place of the catalog.
func _shows(screen: RaceScreen, index: int) -> bool:
	var car := _cars[index]
	var source := car.model.instantiate()
	var body: Mesh = (source.get_node("Body") as MeshInstance3D).mesh
	source.free()
	var content := screen.get_node("HUD/Overlay/Content")
	return (
		car.display_name in (content.get_node("CarName") as Label).text
		and (content.get_node("Preview") as TextureRect).texture == car.preview
		and (screen.get_node("Car/Body") as MeshInstance3D).mesh == body
	)


func _paint(car: Node3D) -> ShaderMaterial:
	return (car.get_node("Body") as MeshInstance3D).material_override as ShaderMaterial


func _new_car(profile: VehicleDefinition) -> VehicleController:
	var car := VehicleController.new(profile, TrackQuery.new(TRACK))
	car.offset_m = 0.0
	return car


## Keep the car on a straight, level piece of road while it gains speed.
func _hold_station(car: VehicleController) -> void:
	car.distance_m = 160.0
	car.offset_m = 0.0


func _tap(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await physics_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)
