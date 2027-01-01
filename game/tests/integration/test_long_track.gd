extends SceneTree
## One of the long tracks, named by --track=: a road from sections, land that keeps off the
## road, a race that lasts as long as planned and traffic from start to finish.

const RACE_SCENE := preload("res://race/coastal_race.tscn")
const Skyline := preload("res://tracks/scenery/skyline.gd")
const DT := 1.0 / 60.0
# The planned length of a race, F-04 in the requirements.
const SHORTEST_S := 300.0
const LONGEST_S := 480.0
# Tunnels and the least height between the lowest and the highest place of each track.
const EXPECTED := {
	&"pacific_highway": Vector2(4, 150),
	&"alpine_pass": Vector2(3, 350),
	&"red_canyon": Vector2(5, 50),
}

var failed := false
var track: TrackDefinition
var road: TrackQuery


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok and not failed:
		push_error(message)
		failed = true


func _run() -> void:
	var id := &"pacific_highway"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--track="):
			id = StringName(argument.trim_prefix("--track="))
	track = TrackCatalog.new().find(id)
	_check(track != null, "The track is on offer")
	if track == null:
		quit(1)
		return
	road = TrackQuery.new(track)
	road.build_frames()
	_sections_join_smoothly()
	_bad_sections_are_refused()
	_land_keeps_off_the_road()
	_buildings_keep_off_the_road()
	_mountains_keep_their_distance()
	_races_last_as_planned()
	await _race_scene_on_the_track()
	if not failed:
		print("EVENT LONG_OK")
	await preload("res://tests/fixtures/quiet_exit.gd").settle(self)
	quit(1 if failed else 0)


func _sections_join_smoothly() -> void:
	# Given the road in steps of two metres
	var last := road.pose(0, 0)
	var top := -INF
	var low := INF
	for station in range(2, track.length_m + 1, 2):
		# When the next step is taken
		var here := road.pose(station, 0)
		# Then neither the direction nor the bend nor the grade jumps
		_check(absf(here.origin.distance_to(last.origin) - 2.0) < 0.01, "Even steps")
		_check(absf(road.heading(station) - road.heading(station - 2)) < 0.07, "No kink")
		var bend := absf(road.curvature(station) - road.curvature(station - 2))
		_check(bend < 0.0012, "The bend opens and closes gently")
		var hole := road.over_gap(station + 2) or road.over_gap(station - 4)
		var step := absf(road.grade(station) - road.grade(station - 2))
		_check(step < 0.012 or hole, "No bump")
		if track.id == &"pacific_highway":
			_check(here.origin.y > -6.0, "The road stays two metres above the sea")
		top = maxf(top, here.origin.y)
		low = minf(low, here.origin.y)
		last = here
	# The curvature belongs to the heading: its sum is the turn.
	var turned := 0.0
	for station in range(4000, 4600):
		turned -= road.curvature(station + 0.5)
	_check(absf(turned - road.heading(4600) + road.heading(4000)) < 0.001, "Bend and heading")
	for station: float in [-50.0, road.length_m + 40.0]:
		_check(road.curvature(station) == 0.0 and road.grade(station) == 0.0, "Straight run-off")
	var expected: Vector2 = EXPECTED[track.id]
	_check(road.tunnels.size() == int(expected.x), "Tunnels")
	_check(top - low > expected.y, "Height to climb")
	for tunnel in road.tunnels:
		_check(not road.open_edge(tunnel.x + 5.0, -1.0), "Nobody leaves the road in a tunnel")
		_check(road.nearest_tunnel(tunnel.x - 30.0) == tunnel, "The next tunnel is known")
	print(
		(
			"LONG %s %d m, %d sections, %.0f m between top and bottom"
			% [track.id, track.length_m, track.sections.size(), top - low]
		)
	)


## Villages, harbours and bridges stand clear of the road, and nothing hangs too low.
func _buildings_keep_off_the_road() -> void:
	var spans := Settlements.spans(track)
	_check(spans.size() >= 2, "Places to drive through")
	var town := Settlements.new()
	town.build(road, "coast")
	_check(town.get_child_count() > spans.size() * 2, "Every place is built")
	var centres := PackedVector3Array()
	for station in range(0, track.length_m, 4):
		centres.append(road.pose(station, 0).origin)
	for part: MeshInstance3D in town.find_children("*", "MeshInstance3D", true, false):
		var points := part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
		_stays_off(part.name, points, 3, centres)
	# Without a window nothing can be read back from a MultiMesh, so ask the kit.
	var outlines := {}
	for key: String in town.kit.places:
		var piece := key.get_slice("/", 1)
		if not outlines.has(piece):
			var mesh: Mesh = town.kit.meshes[piece]
			outlines[piece] = _outline(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
		for place: Array in town.kit.places[key]:
			_stays_off(key, (place[0] as Transform3D) * outlines[piece], 1, centres)
	town.free()


## The points of a model at the height of a car, one per square of half a metre.
func _outline(points: PackedVector3Array) -> PackedVector3Array:
	var found := {}
	for point in points:
		if point.y > -0.5 and point.y < 7.0:
			found[Vector3i((point * 2.0).round())] = point
	return PackedVector3Array(found.values())


func _stays_off(
	label: String, points: PackedVector3Array, step: int, centres: PackedVector3Array
) -> void:
	var box := AABB(points[0] if points.size() > 0 else Vector3.ZERO, Vector3.ZERO)
	for point in points:
		box = box.expand(point)
	box = box.grow(road.rail_limit_m)
	var near := PackedVector3Array()
	var clear := PackedFloat32Array()
	for index in range(centres.size()):
		var centre := centres[index]
		if box.has_point(Vector3(centre.x, box.get_center().y, centre.z)):
			near.append(centre)
			# Where the road is narrower, less of it has to stay clear.
			clear.append(minf(road.rail_limit_m, road.rail_at(index * 4, 1.0)))
	for index in range(0, points.size(), step):
		for other in range(near.size()):
			var gap := points[index] - near[other]
			var flat := Vector2(gap.x, gap.z).length()
			if flat < clear[other] and gap.y > 0.6 and gap.y < 6.0:
				_check(false, "%s stands on the road" % label)
				return


## The painted mountains stay far away, even where a pass winds back and forth.
func _mountains_keep_their_distance() -> void:
	# Given the ranges on both sides
	var view: Node = load(track.landscape).instantiate()
	var style := SceneryStyle.new()
	if view is InlandCourse:
		style = view.style
	view.free()
	var ranges := Skyline.build(road, style, StandardMaterial3D.new(), [-1, 1])
	var spots := ranges.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	ranges.free()
	# When their ridges are followed, one piece per pair of triangles
	for index in range(0, spots.size(), 6):
		var a := Vector2(spots[index].x, spots[index].z)
		var b := Vector2(spots[index + 1].x, spots[index + 1].z)
		for station in range(0, track.length_m, 40):
			var centre := road.pose(station, 0).origin
			var spot := Vector2(centre.x, centre.z)
			var near := Geometry2D.get_closest_point_to_segment(spot, a, b)
			# Then none of them comes close to the road
			_check(near.distance_to(spot) > 200.0, "A mountain on the road at %d m" % station)


func _bad_sections_are_refused() -> void:
	# Given one broken value at a time
	var changes := [["length_m", 101], ["turn_deg", 900.0], ["rise_m", NAN]]
	for change: Array in changes:
		var bad: TrackDefinition = track.duplicate(true)
		bad.sections[4].set(change[0], change[1])
		# Then the track is refused
		_check(not bad.validation_error().is_empty(), "Refuse a bad " + change[0])
	var longer: TrackDefinition = track.duplicate(true)
	longer.length_m += 2
	_check(longer.validation_error().begins_with("Sections add up"), "Length matches sections")
	var loop: TrackDefinition = track.duplicate(true)
	for section in loop.sections:
		section.turn_deg = absf(section.turn_deg)
	_check(not loop.validation_error().is_empty(), "The road never turns back on itself")


## No ground may stand on the road, not even where the road bends back towards it.
func _land_keeps_off_the_road() -> void:
	var view: Node = load(track.landscape).instantiate()
	var terrain := RoadsideTerrain.new()
	if view is InlandCourse:
		terrain.style = view.style
	view.free()
	terrain.build(road)
	var centres := PackedVector3Array()
	for station in range(0, track.length_m, 8):
		centres.append(road.pose(station, 0).origin)
	for index in range(centres.size()):
		for side: int in [-1, 1]:
			var start := absf(terrain.ground(index * 8.0, 0.0, side).x)
			var edge := road.edge_at(index * 8.0, side)
			_check(start > edge and start < edge + 0.5, "Ground meets the edge of the road")
			for column in range(1, 11):
				var spot := terrain.point(index * 8.0, column * 0.1, side)
				var span := 40
				for other in range(maxi(0, index - span), mini(centres.size(), index + span), 2):
					var gap := spot - centres[other]
					var clear := minf(road.half_width_m, road.edge_at(other * 8, 1.0)) - 1.0
					if Vector2(gap.x, gap.z).length() < clear and gap.y > -0.2:
						_check(false, "Ground on the road at %d m" % (other * 8))
	terrain.free()


## A driver at rival level in every car. The race has to end within the planned time and
## nobody may get stuck on the way.
func _races_last_as_planned() -> void:
	var cars := VehicleCatalog.new().all()
	for pick in range(cars.size()):
		# Given the full field
		var rivals: Array[VehicleDefinition] = []
		for index in range(5):
			rivals.append(cars[(pick + 1 + index) % cars.size()])
		var race := RaceDirector.new(road, cars[pick], rivals, 123, 3)
		var pilot := AiDriver.new(1023, DriverStyle.named("aggressive"))
		var busiest := 0
		var met := {}
		var ticks := 0
		# When the race is driven to the end
		while race.phase != RaceDirector.Phase.FINISHED and ticks < 60 * 600:
			var own := race.player.vehicle
			race.advance(DT, pilot.drive(DT, own, road, race._road_users()))
			busiest = maxi(busiest, race.traffic.cars.size())
			for car in race.traffic.cars:
				if absf(car.distance_m - own.distance_m) < 10.0:
					met[car] = true
			ticks += 1
		# Then it took as long as planned, with traffic all along
		var time := race.player.finish_s
		_check(time > SHORTEST_S and time < LONGEST_S, "%.0f s is out of the plan" % time)
		_check(met.size() >= 8, "Some traffic to pass from start to finish")
		_check(busiest < 40, "Traffic far away is not computed")
		for entrant in race.entrants:
			_check(entrant.vehicle.distance_m > road.length_m * 0.75, "Nobody gets stuck")
		print(
			(
				"LONG %s: %.0f s, place %d, %d civilians passed, %d at most on the road"
				% [cars[pick].id, time, race.result_rank, met.size(), busiest]
			)
		)


func _race_scene_on_the_track() -> void:
	# Given the race scene with its landscape
	var scene := RACE_SCENE.instantiate()
	_check(scene.configure(track, VehicleCatalog.new().all(), 0), "The track can be raced")
	var path := "user://test-long-%d.json" % OS.get_process_id()
	scene.profile = LocalProfile.new(path)
	root.add_child(scene)
	var race: RaceDirector = scene.race
	_check(
		scene.course.terrain.get_child_count() >= track.length_m / RoadsideTerrain.PIECE_M,
		"Land along the whole road"
	)
	while race.phase == RaceDirector.Phase.COUNTDOWN:
		await physics_frame
	# When the race is far down the road, one place after the other
	var nodes: int = 0
	var fleet := race.traffic.fleet
	for index: int in [1, fleet.size() / 2, fleet.size() - 3]:
		var place := fleet[index].distance_m - 200.0
		for entrant in race.entrants:
			entrant.vehicle.distance_m = place - entrant.vehicle.offset_m * 8.0
		for tick in range(20):
			await physics_frame
		nodes = maxi(nodes, scene.traffic_cars.size())
		var shown := 0
		for car: Node3D in scene.traffic_cars:
			shown += int(car.visible)
		# Then exactly the traffic on the road is shown
		_check(shown == race.traffic.cars.size() and shown > 0, "Traffic on the road is shown")
	_check(nodes < race.traffic.fleet.size() / 2, "Cars are reused along the road")
	# And the tunnel around the car is the one that is lit
	scene.driver.distance_m = road.tunnels[2].x + 60.0
	await physics_frame
	await physics_frame
	var lit: Vector2 = scene.course.route.paving.get_shader_parameter("tunnel")
	_check(lit == Vector2(road.tunnels[2]), "The surface lights the tunnel the car is in")
	# And the finish counts
	scene.driver.distance_m = road.length_m - 1.0
	scene.driver.speed_mps = 40.0
	for tick in range(10):
		await physics_frame
	_check(scene.finished and race.result_rank >= 1, "The finish line ends the race")
	var kept := LocalProfile.new(path)
	_check(kept.records.keys() == ["%s/balanced" % track.id], "A best time of its own")
	DirAccess.remove_absolute(path)
