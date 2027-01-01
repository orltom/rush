extends SceneTree

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok and not failed:
		push_error(message)
		failed = true


## A vertex shared by triangles projects to exactly the same road position.
## Keep every distinct point so the clearance check only projects it once per instance.
func _vertices(mesh: Mesh) -> PackedVector3Array:
	var points := {}
	for point in mesh.get_faces():
		points[point] = true
	return PackedVector3Array(points.keys())


func _check_study(course: CourseView) -> void:
	# The Blender kit must import without Blender: metric, Y up, origin on the ground.
	# Given coastal scenery
	var kit: Node3D = (
		load("res://tracks/pacific_coast/art/roadside_kit/coast_kit.glb").instantiate()
	)
	var shapes := {}
	# When collect the kit meshes
	for part: MeshInstance3D in kit.get_children():
		shapes[String(part.name)] = _vertices(part.mesh)
	# Then the landmark shapes remain distinct
	for part: String in ["Boulder", "Crag", "Bluff"]:
		var rock: MeshInstance3D = kit.get_node_or_null(part)
		_check(rock != null and rock.mesh.get_surface_count() == 1, part + " mesh in the kit")
		var bounds := rock.mesh.get_aabb()
		_check(
			bounds.position.y < -0.1 and bounds.position.y > -0.9, part + " origin on the ground"
		)
		var stone: BaseMaterial3D = rock.mesh.surface_get_material(0)
		_check(stone.resource_name == "Rock" + part, part + " material name")
		_check(stone.albedo_texture != null and stone.normal_enabled, part + " colour and normal")
		_check(stone.roughness_texture != null and stone.ao_enabled, part + " roughness, occlusion")
	_check(kit.get_node("Crag").mesh.get_aabb().size.y > 8.0, "Crag scale")
	_check(kit.get_node("Bluff").mesh.get_aabb().size.x > 8.0, "Bluff scale")
	kit.free()
	var dressing: Node3D = course.dressing
	var reach: float = dressing.STUDY_M.y + dressing.FADE_M + 5.0
	var edge: float = course.road.half_width_m + 0.5
	var nearest := INF
	for part: String in shapes:
		var batch: MultiMeshInstance3D = dressing.get_node_or_null(part)
		var frames: Array[Transform3D] = dressing.placed[part]
		_check(batch != null and batch.multimesh.instance_count == frames.size(), "Batch " + part)
		_check(not frames.is_empty(), "Placed " + part)
		var radius := 0.0
		for point: Vector3 in shapes[part]:
			radius = maxf(radius, point.length())
		for frame in frames:
			var origin := frame.origin
			var place := course.road.project(origin)
			_check(place.x > dressing.STUDY_M.x - dressing.FADE_M - 5.0, part + " before study")
			_check(place.x < reach, part + " beyond study")
			_check(absf(place.y) > edge, part + " off the road")
			var ground: float = course.landscape.surface_height(place.x, place.y)
			# The projection error of 12 cm shifts the height on the steep bank.
			_check(origin.y < maxf(ground, dressing.HEDGE_M) + 0.3, part + " rests on terrain")
			# Instances that could reach the road must clear it with all of their geometry.
			if absf(place.y) - radius * frame.basis.get_scale().length() > edge:
				continue
			var surface: float = course.route.pose(place.x, 0.0).origin.y
			for point: Vector3 in shapes[part]:
				var world := frame * point
				if world.y > surface - 1.5:
					nearest = minf(nearest, absf(course.road.project(world).y))
	_check(nearest > edge, "Kit geometry clears the road edge")
	print("STUDY nearest kit geometry ", snappedf(nearest, 0.001), " m from the centre line")
	_check(course.route.paving.get_shader_parameter("road_detail") != null, "Road detail map")
	_check(dressing.presence(dressing.STUDY_M.x - dressing.FADE_M) == 0.0, "Soft start")
	_check(dressing.presence(230.0) == 1.0, "Full study section")


func _check_tail_lamps(shell: Node3D) -> void:
	# The glow must hug the lamps. A flat plane left the body when the car turned.
	for child in shell.get_children():
		var part := child as MeshInstance3D
		_check(part == null or not part.mesh is QuadMesh, "No flat glow plane on the car")
	for part_name: String in ["TailHaloLeft", "TailHaloRight"]:
		var halo: MeshInstance3D = shell.get_node_or_null(part_name)
		_check(halo != null, part_name + " present")
		if halo == null:
			continue
		var side := -1.0 if part_name.ends_with("Left") else 1.0
		for point: Vector3 in halo.mesh.get_faces():
			_check(point.x * side > 0.15 and point.x * side < 0.96, part_name + " within the body")
			_check(point.y > 0.6 and point.y < 0.98, part_name + " at lamp height")
	# Lamps and glow lie on the paint. A gap behind the body shows as soon as the car turns.
	var body: MeshInstance3D = shell.get_node("Body")
	var deck := PackedVector3Array()
	var faces := body.mesh.get_faces()
	for i in range(0, faces.size(), 3):
		if maxf(faces[i].z, maxf(faces[i + 1].z, faces[i + 2].z)) > 1.2:
			deck.append_array([faces[i], faces[i + 1], faces[i + 2]])
	var widest := 0.0
	var lamps := 0
	for child in shell.get_children():
		var part := child as MeshInstance3D
		if part == null:
			continue
		if not String(part.name).begins_with("Tail"):
			continue
		lamps += 1
		var points := _vertices(part.mesh)
		for i in range(points.size()):
			var depth := _body_depth(deck, points[i])
			if depth > -INF:
				widest = maxf(widest, absf(points[i].z - depth))
	_check(lamps == 4, "Two tail lamps and two glows found")
	_check(widest < 0.02, "Lamps and glow lie on the body")
	print("LAMPS widest gap to the body ", snappedf(widest, 0.0001), " m")


func _body_depth(deck: PackedVector3Array, at: Vector3) -> float:
	var depth := -INF
	for i in range(0, deck.size(), 3):
		var a := deck[i]
		var b := deck[i + 1]
		var c := deck[i + 2]
		var area := (b.y - c.y) * (a.x - c.x) + (c.x - b.x) * (a.y - c.y)
		if absf(area) < 1e-9:
			continue
		var u := ((b.y - c.y) * (at.x - c.x) + (c.x - b.x) * (at.y - c.y)) / area
		var v := ((c.y - a.y) * (at.x - c.x) + (a.x - c.x) * (at.y - c.y)) / area
		if u >= 0.0 and v >= 0.0 and u + v <= 1.0:
			depth = maxf(depth, u * a.z + v * b.z + (1.0 - u - v) * c.z)
	return depth


func _check_lighting(scene: Node3D) -> void:
	# Given the coastal course
	var course: CourseView = scene.get_node("Course")
	var lamps: Node3D = course.lamps
	# When locate the tunnel
	var tunnel := course.road.definition.tunnel
	# Then lights cover the route
	_check(lamps.stations.size() >= 10, "Street lamps line the open road")
	for station in lamps.stations:
		_check(station < tunnel.x - 10 or station > tunnel.y + 10, "No street lamp at the tunnel")
	var lighting := course.car_lighting()
	_check(lighting["street_lamps"].x == lamps.PITCH_M, "Paint knows the lamp spacing")
	var body: MeshInstance3D = scene.get_node("Car/Shell/Body")
	var paint: ShaderMaterial = body.material_override
	scene._refresh()
	_check(
		paint.get_shader_parameter("station") == scene.driver.distance_m, "Paint knows the place"
	)
	_check(paint.get_shader_parameter("tunnel") == Vector2(tunnel), "Paint knows the tunnel")
	var lamp_mesh := lamps.get_node("Light") as MeshInstance3D
	var lamp_light := lamp_mesh.material_override as ShaderMaterial
	var coast_mesh := course.landscape.get_child(0) as MeshInstance3D
	var coast_light := coast_mesh.material_override as ShaderMaterial
	var ridge := course.landscape.get_node("ApproachRidge") as MeshInstance3D
	_check(ridge.material_override == coast_light, "The approach uses the same twilight clock")
	var previous: float = scene.driver.time_s
	for seconds in [180.0, 330.0, 480.0, previous]:
		scene.driver.time_s = seconds
		scene._refresh()
		var reflected: float = paint.get_shader_parameter("dusk")
		var sky: float = course.sky.get_shader_parameter("dusk")
		_check(is_equal_approx(reflected, sky), "Paint follows the sky in the same frame")
		_check(lamp_light.get_shader_parameter("dusk") == sky, "Street lamps follow the sky")
		_check(coast_light.get_shader_parameter("dusk") == sky, "Ridges and foam follow the sky")


func _check_dusk(course: Node) -> void:
	# Given a fresh start
	course._set_dusk(0.0)
	var start: float = course.environment.ambient_light_energy
	_check(course.sky.get_shader_parameter("elevation") > 0.0, "Disc starts over the sea")
	course._set_dusk(60.0)
	_check(course.environment.ambient_light_energy == start, "The first minute holds steady")
	_check(course.sky.get_shader_parameter("dusk") == 0.0, "Original sunset on short drives")
	# When halfway through sunset, water and sky follow the same clock
	course._set_dusk(195.0)
	var middle: float = course.environment.ambient_light_energy
	_check(is_equal_approx(course.sky.get_shader_parameter("dusk"), 0.5), "Halfway at 195 s")
	_check(is_equal_approx(course.water.get_shader_parameter("dusk"), 0.5), "Sea follows sky")
	_check(course.lamps.clock == 195.0, "Lamp timing follows the drive")
	# Then twilight holds until retry
	course._set_dusk(330.0)
	_check(start > middle and middle > course.environment.ambient_light_energy, "Dimming")
	_check(course.sky.get_shader_parameter("elevation") < 0.0, "Disc sets")
	_check(course.water.get_shader_parameter("dusk") == 1.0, "Twilight before the end of a race")
	course._set_dusk(600.0)
	_check(course.water.get_shader_parameter("dusk") == 1.0, "No day cycle")
	course._set_dusk(0.0)
	_check(course.environment.ambient_light_energy == start, "Retry restores ambient light")
	_check(course.lamps.clock == 0.0, "Retry restores lamps")


func _check_coastal_detail(course: Node) -> void:
	var ridge := course.landscape.get_node("ApproachRidge") as MeshInstance3D
	var copy := preload("res://tracks/pacific_coast/approach_ridge.gd").build(ShaderMaterial.new())
	_check(ridge.mesh.get_faces() == copy.mesh.get_faces(), "The same crest on every build")
	copy.free()
	var bounds := ridge.get_aabb()
	_check(bounds.position.x > 10.0 and bounds.end.y > 70.0, "High crest inland of the road")
	# Given the short material study and the three gulls above the sea
	var scan: Texture2D = course.route.paving.get_shader_parameter("asphalt_scan")
	_check(scan != null and scan.get_width() == 1024, "Asphalt scan on the study road")
	var boat := course.get_node("Sailboat") as MeshInstance3D
	_check(boat.mesh.get_surface_count() == 1, "Sailboat uses a single surface")
	_check(boat.mesh.get_aabb().size.z > 4.0, "Hull has a full beam")
	_check(boat.mesh.get_aabb().size.y > 18.0, "Rig imported in metres")
	_check(is_equal_approx(boat.position.y, course.ocean.position.y), "Hull at sea level")
	var flock: Node3D = course.gulls
	_check(flock.get_child_count() == 3, "Three gulls")
	var bird := flock.get_child(0) as Node3D
	var wing := bird.get_node("Left") as MeshInstance3D
	_check(wing.mesh.get_aabb().size.x > 0.75, "Wing imported in metres")
	# When time advances and then returns to the same instant
	flock.fly(6.0)
	var pose := bird.transform
	var lift := wing.rotation.z
	flock.fly(6.1)
	_check(not pose.is_equal_approx(bird.transform), "Bird flies along the shore")
	_check(not is_equal_approx(lift, wing.rotation.z), "Wings beat at the shoulder")
	flock.fly(6.0)
	# Then pause and replay reproduce the same pose without integrating frame deltas
	_check(pose.is_equal_approx(bird.transform), "Repeatable flight")
	_check(is_equal_approx(lift, wing.rotation.z), "Repeatable wing beat")
	flock.fly(0.0)


func _run() -> void:
	# Given a coastal drive
	var scene := preload("res://race/coastal_drive.tscn").instantiate()
	# When load the scene
	root.add_child(scene)
	var road: TrackQuery = scene.road
	var camera: Camera3D = scene.get_node("Car/Camera")
	var mount := camera.transform
	# Then the course and car are ready
	_check(road.definition.id == &"pacific_coast", "Coastal scene uses the catalog")
	_check(scene.get_node("Course/Ocean").visible, "Ocean present")
	_check_coastal_detail(scene.get_node("Course"))
	_check_study(scene.get_node("Course"))
	_check_tail_lamps(scene.get_node("Car/Shell"))
	_check_lighting(scene)
	_check_dusk(scene.get_node("Course"))
	# Given each car profile
	for profile in range(scene.vehicles.size()):
		scene.selected = profile
		scene._restart()
		var inside := false
		var exited := false
		# When boost along the coast
		Input.action_press("throttle")
		Input.action_press("nitro")
		for tick in range(2400):
			await physics_frame
			if tick == 45:
				_check(scene.trails.visible and scene.driver.boost, "Nitro on the coast")
				Input.action_release("nitro")
			var distance: float = scene.driver.distance_m
			var tunnel := road.definition.tunnel
			if distance >= tunnel.x and distance < tunnel.y:
				inside = true
				_check(camera.transform == mount, "Fixed camera in tunnel")
				_check(camera.global_position.is_finite(), "Finite camera pose")
			if inside and distance >= tunnel.y:
				exited = true
			_check(scene.finished == (distance >= road.length_m), "Finish crossing")
			if scene.finished:
				break
		Input.action_release("throttle")
		# Then cross the tunnel and finish
		_check(exited and scene.finished, "Pass both portals and finish")
		print("PACIFIC ", scene.driver.profile.id, " ", scene.driver.time_s, " s")
	scene._restart()
	_check(not scene.finished and scene.driver.distance_m == 0, "Restart after finish")
	if not failed:
		print("EVENT PACIFIC_FINISH")
	await preload("res://tests/fixtures/quiet_exit.gd").settle(self)
	quit(1 if failed else 0)
