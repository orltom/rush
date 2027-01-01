extends SceneTree
## Content from data: the vehicle catalog, and a race in the race scene on a second
## track with a fourth car. Both are test fixtures and are not part of the catalogs.

const SEED := 123
const HILLS := preload("res://tests/fixtures/hills.tres")
const COUPE := preload("res://tests/fixtures/test_coupe.tres")
const RACE_SCENE := preload("res://race/coastal_race.tscn")

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok and not failed:
		push_error(message)
		failed = true


func _run() -> void:
	_production_choices()
	_invalid_vehicle_fields()
	_default_grid()
	await _fixture_race()
	if not failed:
		print("EVENT CATALOG_OK")
	await preload("res://tests/fixtures/quiet_exit.gd").settle(self)
	quit(1 if failed else 0)


func _production_choices() -> void:
	# Given production vehicles
	var catalog := VehicleCatalog.new()
	var ids: Array[StringName] = []
	# When enumerate the catalog
	for vehicle in catalog.all():
		ids.append(vehicle.id)
		# Then only valid unique choices appear
		_check(vehicle.validation_error().is_empty(), "Valid vehicle %s" % vehicle.id)
		_check(catalog.find(vehicle.id) == vehicle, "Vehicle found by id")
	_check(ids == [&"balanced", &"power", &"handling"], "Three cars in a stable order")
	_check(catalog.find(&"test_coupe") == null, "Fixture car is not on offer")
	_check(TrackCatalog.new().find(&"hills") == null, "Fixture track is not on offer")
	# The values the cars drove with before they became data.
	var balanced := catalog.find(&"balanced")
	_check(balanced.display_name == "Balanced", "Name from data")
	_check(balanced.paint.is_equal_approx(Color("ab151c")), "Balanced paint")
	_check(catalog.find(&"power").paint.is_equal_approx(Color("1d3a6b")), "Power paint")
	_check(catalog.find(&"handling").paint.is_equal_approx(Color("b4bac2")), "Handling paint")
	_check(balanced.mass_kg == 1440.0 and balanced.power_w == 306000.0, "Balanced mass and power")
	_check(balanced.launch_n == 13750.0 and balanced.brake_n == 16400.0, "Balanced forces")
	_check(is_equal_approx(balanced.grip, 1.24), "Balanced grip")
	_check(is_equal_approx(balanced.response_s, 0.19), "Balanced response")
	_check(is_equal_approx(balanced.steer_limit, 0.23), "Balanced steering")
	_check(catalog.register(COUPE), "A valid fourth car registers")
	_check(not catalog.register(COUPE), "Duplicate id rejected")
	_check(catalog.all().size() == 4, "Four cars after registration")
	_check(VehicleCatalog.new().all().size() == 3, "A new catalog is unaffected")


func _invalid_vehicle_fields() -> void:
	# Given a valid coupe
	var broken: VehicleDefinition = COUPE.duplicate()
	_check(broken.validation_error().is_empty(), "Fixture car is valid")
	# When break one field at a time
	broken.id = &"not an id"
	# Then reject each invalid definition
	_check(broken.validation_error() == "Invalid vehicle id", "Id checked")
	broken = COUPE.duplicate()
	broken.display_name = " "
	_check(broken.validation_error() == "Missing vehicle name", "Name checked")
	broken = COUPE.duplicate()
	broken.paint.a = 0.5
	_check(broken.validation_error() == "Paint must be opaque", "Paint checked")
	broken = COUPE.duplicate()
	broken.mass_kg = 0.0
	_check(broken.validation_error() == "Mass out of range", "Mass checked")
	broken = COUPE.duplicate()
	broken.power_w = INF
	_check(broken.validation_error() == "Power out of range", "Power checked")
	broken = COUPE.duplicate()
	broken.grip = NAN
	_check(broken.validation_error() == "Grip out of range", "Grip checked")
	broken = COUPE.duplicate()
	broken.steer_limit = 0.0
	_check(broken.validation_error() == "Steering out of range", "Steering checked")
	_check(not VehicleCatalog.new().register(broken), "Invalid car rejected")
	_check(not VehicleCatalog.new().register(null), "Missing car rejected")


## Without a choice the race runs on the coast with the catalog cars, as before.
func _default_grid() -> void:
	# Given the default race
	var scene := RACE_SCENE.instantiate()
	# When mount the scene
	root.add_child(scene)
	# Then production defaults populate the grid
	_check(scene.road.definition.id == &"pacific_coast", "Coast by default")
	_check(scene.driver.profile.id == &"balanced", "First car by default")
	var rivals: Array[StringName] = []
	for entrant: RaceEntrant in scene.race.entrants:
		if entrant.driver:
			rivals.append(entrant.vehicle.profile.id)
	var turns: Array[StringName] = [&"power", &"handling", &"balanced", &"power", &"handling"]
	_check(rivals == turns, "Five rivals take turns through the cars on offer")
	_check(_paint(scene.get_node("Car/Shell")).is_equal_approx(Color("ab151c")), "Own paint")
	_check(_paint(scene.rival_views[0].car).is_equal_approx(Color("1d3a6b")), "First rival paint")
	_check(_paint(scene.rival_views[1].car).is_equal_approx(Color("b4bac2")), "Second rival paint")
	# No two racers look alike, although the cars on offer repeat.
	var looks := {}
	var racers: Array[Node3D] = [scene.get_node("Car/Shell")]
	for view: RivalPresentation in scene.rival_views:
		racers.append(view.car)
	for car in racers:
		looks["%s %s" % [car.get_meta("body"), _paint(car)]] = true
	_check(looks.size() == 6, "Six different cars in the race")
	var plates := {}
	var series := {}
	for racer in racers:
		for detail in ["ArchLips", "Seats", "Exhaust", "CarbonDiffuser"]:
			_check(racer.has_node(detail), "Every racer includes " + detail)
		var plate := racer.get_node("Registration") as MeshInstance3D
		series[plate.mesh] = true
		var digit := plate.get_node("Digit") as MeshInstance3D
		_check(plate.mesh.get_aabb().size.z > 0.03, "Plate includes a recessed holder")
		_check(digit.mesh.get_aabb().size.z > 0.001, "Raised plate lettering")
		plates[digit.mesh.get_faces()] = true
	_check(plates.size() == 6, "Each entrant has a different plate")
	_check(series.size() == 3, "Three plate designs in the field")
	_check(racers[0].has_node("Canopy"), "Balanced uses the imported GT")
	var shells := {}
	for racer in racers:
		shells[racer.get_node("Body").mesh] = true
	_check(shells.size() == 3, "Three distinct shared body meshes")
	var bodies := {}
	for rival: Node3D in racers.slice(1):
		bodies[rival.get_meta("body")] = true
		var reach := AABB()
		for part in rival.find_children("*", "MeshInstance3D", true, false):
			if part.name == "Body":
				reach = (part as MeshInstance3D).mesh.get_aabb()
		_check(reach.size.x <= VehicleController.CAR_WIDTH + 0.01, "Body within its contact width")
		_check(reach.size.z <= VehicleController.CAR_LENGTH, "Body within its contact length")
	_check(bodies.size() == 3, "Three different body shapes")
	for civilian: Node3D in scene.traffic_cars:
		_check(not bodies.has(civilian.get_meta("body")), "Everyday cars are no racers")
	_check(not scene.course.car_lighting().is_empty(), "The coast lights its cars")
	root.remove_child(scene)
	scene.free()
	var refused := RACE_SCENE.instantiate()
	var none: Array[VehicleDefinition] = []
	var four := VehicleCatalog.new().all()
	four.append(COUPE)
	var broken: TrackDefinition = HILLS.duplicate()
	broken.length_m = 7
	_check(not refused.configure(null, four), "Missing track refused")
	_check(not refused.configure(broken, four), "Invalid track refused")
	_check(not refused.configure(HILLS, none), "Empty field refused")
	_check(not refused.configure(HILLS, four, 4), "Choice outside the field refused")
	# Other data under the id of the built-in coast must not pass as the coast.
	var coast := TrackCatalog.new().find(&"pacific_coast")
	var longer: TrackDefinition = coast.duplicate()
	longer.length_m = 800
	_check(longer.validation_error().is_empty(), "The conflicting track is valid by itself")
	_check(not refused.configure(longer, four, 3), "Conflicting coast definition refused")
	_check(refused.get_node("Course").road.definition == coast, "A refused call keeps the track")
	_check(refused.vehicles.size() == 3 and refused.selected == 0, "A refused call keeps the cars")
	_check(refused.configure(coast, four, 3), "The built-in coast is accepted")
	_check(refused.get_node("Course").road.length_m == 640, "The coast keeps its length")
	_check(not refused.get_node("Course").car_lighting().is_empty(), "The coastal world stays")
	_check(refused.vehicles.size() == 4 and refused.selected == 3, "Cars taken with the coast")
	refused.free()


## The same scene and the same race logic, with a second track and a fourth car.
func _fixture_race() -> void:
	# Given an extra coupe and course
	var field := VehicleCatalog.new().all()
	field.append(COUPE)
	var scene := RACE_SCENE.instantiate()
	# When launch a seeded custom race
	_check(scene.configure(HILLS, field, 3), "Track and cars accepted")
	scene.race_seed = SEED
	# One rival per other car and an empty road, as this track is too short for traffic.
	scene.rival_count = 3
	scene.traffic_count = 0
	root.add_child(scene)
	var race: RaceDirector = scene.race
	# Then use the selected assets throughout
	_check(scene.road.definition == HILLS and race.road == scene.road, "Race runs on the track")
	_check(race.entrants.size() == 4 and scene.rival_views.size() == 3, "Four cars in the race")
	_check(scene.driver == race.player.vehicle, "Camera follows the player")
	_check(not scene.get_node("Car/Shell").has_node("Canopy"), "Procedural fixture fallback")
	_check(scene.driver.profile == COUPE, "Player drives the fourth car")
	_check(race.rank(race.player) == 4, "Player starts last")
	_check(_paint(scene.get_node("Car/Shell")).is_equal_approx(COUPE.paint), "Own paint from data")
	for index in range(3):
		var rival: VehicleDefinition = race.entrants[index].vehicle.profile
		_check(rival == field[index], "Catalog car %s is a rival" % rival.id)
		_check(
			_paint(scene.rival_views[index].car).is_equal_approx(rival.paint),
			"Rival paint from data"
		)
	_check(scene.course.car_lighting().is_empty(), "A plain track adds no lights")
	_check(scene.get_node("HUD/Place/Field").text == "/ 4", "Field size on screen")
	Input.action_press("throttle")
	var ticks := 0
	while race.phase != RaceDirector.Phase.FINISHED and ticks < 3600:
		await physics_frame
		ticks += 1
	Input.action_release("throttle")
	_check(race.phase == RaceDirector.Phase.FINISHED, "Player finishes on the second track")
	_check(race.result_rank >= 1 and race.result_rank <= 4, "Result with a rank")
	_check(scene.driver.distance_m >= HILLS.length_m, "Finish line of the track")
	var shell: Node3D = scene.get_node("Car")
	var pose: Transform3D = scene.route.pose(scene.driver.distance_m, scene.driver.offset_m)
	_check(shell.position.is_equal_approx(pose.origin), "Car shown on the track")
	var times := PackedStringArray()
	for entrant in race.entrants:
		_check(entrant.vehicle.crashes == 0, "Nobody resets")
		times.append("%s %.4f" % [entrant.vehicle.profile.id, entrant.finish_s])
	print(
		(
			"CATALOG %s seed %d rank %d of %d: %s"
			% [HILLS.id, SEED, race.result_rank, race.entrants.size(), ", ".join(times)]
		)
	)
	# The number keys follow the cars on offer.
	var key := InputEventKey.new()
	key.keycode = KEY_2
	key.pressed = true
	scene._unhandled_key_input(key)
	_check(scene.driver.profile.id == &"power", "Key 2 picks the second car")
	_check(_paint(scene.get_node("Car/Shell")).is_equal_approx(field[1].paint), "Repainted")
	_check(scene.race.entrants[0].vehicle.profile.id == &"handling", "Rivals follow the choice")
	_check(_paint(scene.rival_views[2].car).is_equal_approx(field[0].paint), "Rivals repainted")
	_check(scene.get_node("Car/Shell").get_meta("body") == field[1].body, "Player in the new body")
	root.remove_child(scene)
	scene.free()


func _paint(car: Node3D) -> Color:
	for child in car.get_children():
		var part := child as MeshInstance3D
		var surface := part.material_override as ShaderMaterial if part else null
		if surface and surface.shader.resource_path.ends_with("paint.gdshader"):
			return surface.get_shader_parameter("paint")
	return Color.TRANSPARENT
