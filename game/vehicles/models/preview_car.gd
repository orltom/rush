extends RefCounted

# Builds the neutral development cars from the shapes in CarBodies.
const Fixture := preload("res://shared/fixture.gd")
const Wheel := preload("res://vehicles/models/sport_wheel.gd")
const RING_SIZE := 80
const RUBBER := Color("12141a")
const TINT := Color("0b1118")
const STEEL := Color("565b64")
const PAINTED := &"painted"
const PAINT_SHADER := preload("res://vehicles/materials/paint.gdshader")

## Rear triangles of the body shells, kept so lamps and trim sit exactly on the surface.
static var _decks: Dictionary[String, Dictionary] = {}
static var _depths: Dictionary[String, Dictionary] = {}
static var _deck := ""


static func racer(car: Node3D, definition: VehicleDefinition, look := {}) -> ShaderMaterial:
	var livery := look.merged({"slot": 0})
	return dress(
		car, definition.body, look.get("paint", definition.paint), livery, true, definition.model
	)


## Give a node the body, paint and livery of a car. Builds only when the body changes and
## returns the material that turns its wheels. The parts belong to this class: callers say
## what they need, such as a car without headlights, and never free a part themselves.
static func dress(
	car: Node3D,
	body: StringName,
	color: Color,
	look := {},
	headlights := true,
	model: PackedScene = null
) -> ShaderMaterial:
	var slot: int = look.get("slot", -1)
	if (
		car.get_meta("body", &"") != body
		or car.get_meta("headlights", true) != headlights
		or (car.get_meta("model") if car.has_meta("model") else null) != model
		or car.get_meta("slot", -1) != slot
	):
		for part: Node in car.get_meta("parts", []):
			car.remove_child(part)
			part.free()
		var before := car.get_children()
		car.set_meta("wheels", build(car, color, true, body, headlights, model))
		car.set_meta("model", model)
		car.set_meta("slot", slot)
		if slot >= 0:
			var depth := _rear(0.0, 0.515)
			preload("res://vehicles/models/registration.gd").mount(car, slot, depth + 0.024, body)
		car.set_meta("body", body)
		car.set_meta("headlights", headlights)
		var parts: Array[Node] = []
		for child in car.get_children():
			if not before.has(child):
				parts.append(child)
		car.set_meta("parts", parts)
	repaint(car, color, look)
	return car.get_meta("wheels")


static func build(
	car: Node3D,
	color: Color,
	detailed := false,
	body := CarBodies.DEFAULT,
	headlights := true,
	model: PackedScene = null
) -> ShaderMaterial:
	var shape: Dictionary = CarBodies.SHAPES[body]
	var cabin_z: float = shape.cabin_z
	var wheels: ShaderMaterial
	var paint: ShaderMaterial
	if detailed:
		wheels = ShaderMaterial.new()
		wheels.shader = preload("res://vehicles/materials/wheel.gdshader")
		wheels.set_shader_parameter("radius", Wheel.RADIUS)
		paint = ShaderMaterial.new()
		paint.shader = PAINT_SHADER
		paint.set_shader_parameter("paint", color)
		paint.set_shader_parameter("axles", Wheel.AXLES)
		paint.set_shader_parameter("radius", Wheel.RADIUS)
	_contact_shadow(car)
	_deck = "%s %s" % [body, detailed]
	if model and detailed:
		_deck += model.resource_path
		paint.set_shader_parameter("gt_panels", true)
		paint.set_shader_parameter(
			"grille_normal", preload("res://vehicles/materials/grille_normal.png")
		)
		paint.set_shader_parameter("grille_orm", preload("res://vehicles/materials/grille_orm.png"))
		paint.set_shader_parameter(
			"profile", {&"muscle": 1, &"wedge": 2, &"sedan": 3, &"wagon": 4}.get(body, 0)
		)
		_authored(car, model, paint)
	else:
		_shell(car, shape.shell, color, paint, false, shape)
	if detailed:
		if headlights:
			_headlights(car)
		_underbody(car, shape.shell[0])
	if not model or not detailed:
		_shell(car, shape.glass, TINT, null, detailed, {"cabin_z": cabin_z, "glass": true})
		_shell(car, shape.roof, color, paint, false, {"cabin_z": cabin_z})
		_wing(car, shape.wing, color)
	# The rear trim follows the curvature of the deck and wraps around both corners.
	var optics: StringName = shape.lamps if model and detailed else &"plain"
	var wide := optics in [&"rounds", &"bars", &"corners"]
	var housing := 0.195 if wide else 0.116
	_band(car, -0.91, 0.91, 0.785, housing, 0.004, TINT)
	if not wide:
		_band(car, -0.9, 0.9, 0.883, 0.04, 0.004, color)
	_band(car, -0.84, 0.84, 0.302, 0.183, 0.004, RUBBER)
	for side in [-1, 1]:
		_lamps(car, side, shape.lamps, optics)
		if model and detailed and headlights:
			_band(car, side * 0.33, side * 0.83, 0.471, 0.062, 0.005, RUBBER)
			_band(car, side * 0.36, side * 0.79, 0.477, 0.009, 0.009, STEEL)
		if detailed:
			Fixture.add(
				car,
				Transform3D(Basis.IDENTITY, Vector3(side * 0.895, 0.99, cabin_z - 0.5)),
				Vector3(0.235, 0.075, 0.11),
				RUBBER,
				false,
				true
			)
			Fixture.add(
				car,
				Transform3D(Basis.IDENTITY, Vector3(side * 0.99, 1.025, cabin_z - 0.49)),
				Vector3(0.224, 0.107, 0.156),
				color,
				false,
				true
			)
			_band(car, side * 0.59, side * 0.74, 0.494, 0.025, 0.006, Color("850f0a"))
		else:
			_trim(car, Vector3(side * 0.92, 0.99, -0.50), Vector3(0.23, 0.08, 0.11), RUBBER)
			_trim(car, Vector3(side * 1.02, 1.04, -0.49), Vector3(0.19, 0.085, 0.13), color)
			_trim(
				car, Vector3(side * 0.78, 0.50, 2.078), Vector3(0.15, 0.026, 0.06), Color("850f0a")
			)
		_halo(
			car,
			side * 0.2,
			side * 0.95,
			0.772,
			0.21 if model and detailed else 0.3,
			0.013,
			Color("ff1704"),
			optics
		)
		if model and detailed:
			_pipe(car, side * 0.64, 0.049 if headlights else 0.035, 2.103, RUBBER)
		else:
			_pipe(car, side * 0.64, 0.059, 2.136, STEEL)
			_pipe(car, side * 0.64, 0.045, 2.15, RUBBER)
			for fin in [0.15, 0.33]:
				_trim(car, Vector3(side * fin, 0.204, 2.113), Vector3(0.028, 0.13, 0.16), RUBBER)
		var rim := Wheel.build(side) if detailed else null
		for z in [Wheel.AXLES.x, Wheel.AXLES.y]:
			var wheel := MeshInstance3D.new()
			if z < 0:
				wheel.name = "FrontLeft" if side < 0 else "FrontRight"
			else:
				wheel.name = "RearLeft" if side < 0 else "RearRight"
			if detailed:
				wheel.mesh = rim
				wheel.position = Vector3(Wheel.CENTER_X * side, Wheel.RADIUS, z)
				wheel.material_override = wheels
				car.add_child(wheel)
				_wheel_house(car, side, z)
			else:
				var tire := CylinderMesh.new()
				tire.top_radius = Wheel.RADIUS
				tire.bottom_radius = Wheel.RADIUS
				tire.height = 0.265
				wheel.mesh = tire
				wheel.position = Vector3(0.874 * side, Wheel.RADIUS, z)
				wheel.rotation.z = PI / 2
				_attach(car, wheel, RUBBER)
	# Remember which trim parts carry the body colour, so the car can be repainted.
	for child in car.get_children():
		var part := child as MeshInstance3D
		var surface := part.material_override as StandardMaterial3D if part else null
		if surface and surface.albedo_color == color:
			part.set_meta(PAINTED, true)
	return wheels


## Import rigid panels in vehicle coordinates. All enamel shares this driver's
## shader so street reflections, scratches and liveries follow the whole car.
static func _authored(car: Node3D, model: PackedScene, paint: ShaderMaterial) -> void:
	var trim := ShaderMaterial.new()
	trim.shader = preload("res://vehicles/materials/gt_trim.gdshader")
	var root := model.instantiate()
	for part: MeshInstance3D in root.get_children():
		part.owner = null
		root.remove_child(part)
		if String(part.name).begins_with("Carbon"):
			part.material_override = trim
			car.add_child(part)
			continue
		if part.name == &"Seats":
			_attach(car, part, RUBBER)
		elif part.name == &"Exhaust":
			_attach(car, part, Color("91979e"))
		elif part.name == &"Glazing":
			_attach(car, part, TINT, false, true, true)
			part.material_override.set_shader_parameter("privacy_glass", true)
		else:
			part.material_override = paint
			car.add_child(part)
		if part.name == &"Body":
			_keep_deck(part.mesh)
	root.free()


## Tail lamps tell the bodies apart from behind, where the player sees them most.
static func _lamps(car: Node3D, side: int, kind: StringName, optics: StringName) -> void:
	var red := Color("ff361c")
	match kind:
		&"bars":
			for i in range(3):
				var x := 0.36 + 0.19 * i
				_band(car, side * x, side * (x + 0.14), 0.80, 0.16, 0.009, red, optics)
		&"rounds":
			for x: float in [0.44, 0.68]:
				_band(car, side * x, side * (x + 0.19), 0.79, 0.17, 0.009, red, optics)
		&"corners":
			_band(car, side * 0.60, side * 0.93, 0.84, 0.15, 0.009, red, optics)
		_:
			_band(car, side * 0.27, side * 0.9, 0.79, 0.084, 0.009, red, optics)


## Close the body from below and hang the parts under it that a tumbling car shows: exhaust
## with silencer, drive shaft, axle carriers and the arms that hold the wheels.
static func _underbody(car: Node3D, sill: Vector3) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := PackedVector3Array()
	for i in range(RING_SIZE):
		var angle := TAU * i / RING_SIZE
		var x := signf(cos(angle)) * pow(absf(cos(angle)), 0.25)
		var z := signf(sin(angle)) * pow(absf(sin(angle)), 0.25)
		ring.append(Vector3(x * sill.y * 0.995, sill.x + 0.012, z * sill.z * 0.995))
	for i in range(RING_SIZE):
		for point: Vector3 in [Vector3(0, sill.x + 0.012, 0), ring[(i + 1) % RING_SIZE], ring[i]]:
			mesh.set_normal(Vector3.DOWN)
			mesh.add_vertex(point)
	var tray := MeshInstance3D.new()
	tray.name = "Underbody"
	tray.mesh = mesh.commit()
	tray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://vehicles/materials/underbody.gdshader")
	surface.set_shader_parameter("axles", Wheel.AXLES)
	tray.material_override = surface
	car.add_child(tray)
	var iron := Color("3d4046")
	var hang := sill.x - 0.004
	# Drive shaft and one silencer in front of the two tail pipes.
	_rod(car, Vector3(0, hang, -0.95), Vector3(0, hang, 1.25), 0.034, iron)
	_rod(car, Vector3(-0.105, hang, -0.8), Vector3(-0.105, hang, 1.55), 0.026, STEEL)
	_rod(car, Vector3(0.105, hang, -0.8), Vector3(0.105, hang, 1.55), 0.026, STEEL)
	_rod(car, Vector3(-0.44, hang + 0.055, 1.72), Vector3(0.44, hang + 0.055, 1.72), 0.08, STEEL)
	for side: float in [-1.0, 1.0]:
		_rod(
			car,
			Vector3(side * 0.44, hang + 0.055, 1.74),
			Vector3(side * 0.64, 0.311, 2.10),
			0.034,
			STEEL
		)
	for z: float in [Wheel.AXLES.x, Wheel.AXLES.y]:
		_trim(car, Vector3(0, hang + 0.012, z), Vector3(0.52, 0.055, 0.26), iron)
		for side: float in [-1.0, 1.0]:
			var hub := Vector3(side * 0.80, 0.24, z)
			_rod(car, Vector3(side * 0.24, hang + 0.01, z - 0.24), hub, 0.021, iron)
			_rod(car, Vector3(side * 0.24, hang + 0.01, z + 0.24), hub, 0.021, iron)


static func _rod(car: Node3D, from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var tube := CylinderMesh.new()
	tube.radial_segments = 12
	tube.rings = 0
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = from.distance_to(to)
	var part := MeshInstance3D.new()
	part.mesh = tube
	var along := Quaternion(Vector3.UP, (to - from).normalized())
	part.transform = Transform3D(Basis(along), (from + to) * 0.5)
	_attach(car, part, color)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A dark, closed housing around each wheel. Without it one looks through the car.
static func _wheel_house(car: Node3D, side: int, z: float) -> void:
	const STEPS := 28
	const FLOOR := 0.17
	var reach := Wheel.RADIUS + 0.062
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim: Array[Vector2] = []
	for step in range(STEPS + 1):
		var angle := lerpf(-0.62, PI + 0.62, float(step) / STEPS)
		var at := Vector2(cos(angle), sin(angle)) * reach
		rim.append(Vector2(z + at.x, maxf(Wheel.RADIUS + at.y, FLOOR)))
	var inner := side * 0.60
	# Out to the inside of the flank, so no light shows between body and housing.
	var outer := side * 1.015
	for step in range(STEPS):
		var a := rim[step]
		var b := rim[step + 1]
		for point: Vector3 in [
			Vector3(inner, a.y, a.x),
			Vector3(outer, a.y, a.x),
			Vector3(outer, b.y, b.x),
			Vector3(inner, a.y, a.x),
			Vector3(outer, b.y, b.x),
			Vector3(inner, b.y, b.x),
			Vector3(inner, FLOOR, z),
			Vector3(inner, a.y, a.x),
			Vector3(inner, b.y, b.x)
		]:
			mesh.add_vertex(point)
	var part := MeshInstance3D.new()
	part.mesh = mesh.commit()
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	dark.albedo_color = Color("08090b")
	part.material_override = dark
	car.add_child(part)


static func _wing(car: Node3D, kind: StringName, color: Color) -> void:
	if kind == &"lip":
		_trim(car, Vector3(0, 0.995, 1.90), Vector3(1.62, 0.07, 0.24), color)
		_trim(car, Vector3(0, 1.035, 2.0), Vector3(1.62, 0.018, 0.05), RUBBER)
	elif kind == &"tall":
		_trim(car, Vector3(0, 1.235, 1.93), Vector3(1.78, 0.035, 0.32), RUBBER)
		_trim(car, Vector3(0, 1.262, 2.08), Vector3(1.78, 0.03, 0.035), color)
		for side in [-1, 1]:
			_trim(car, Vector3(side * 0.52, 1.08, 1.90), Vector3(0.04, 0.30, 0.2), RUBBER)
			_trim(car, Vector3(side * 0.90, 1.23, 1.93), Vector3(0.025, 0.14, 0.36), color)


## Give a built car another paint without rebuilding it.
static func repaint(car: Node3D, color: Color, look := {}) -> void:
	for child in car.get_children():
		var part := child as MeshInstance3D
		if part == null:
			continue
		var paint := part.material_override as ShaderMaterial
		if paint and paint.shader == PAINT_SHADER:
			paint.set_shader_parameter("paint", color)
			paint.set_shader_parameter("stripe", look.get("stripe", Color.WHITE))
			paint.set_shader_parameter("stripe_kind", look.get("kind", 0))
		elif part.has_meta(PAINTED):
			(part.material_override as StandardMaterial3D).albedo_color = color


static func _pipe(car: Node3D, x: float, radius: float, z: float, color: Color) -> void:
	var part := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.radial_segments = 16
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = 0.08
	part.mesh = tube
	part.position = Vector3(x, 0.311, z)
	part.rotation.x = PI / 2
	_attach(car, part, color)


static func _keep_deck(mesh: Mesh) -> void:
	if _decks.has(_deck):
		return
	var faces := mesh.get_faces()
	# Bucket rear triangles by height so a trim sample only tests nearby stations.
	var back: Dictionary[int, PackedVector3Array] = {}
	for i in range(0, faces.size(), 3):
		if maxf(faces[i].z, maxf(faces[i + 1].z, faces[i + 2].z)) > 1.2:
			var low := minf(faces[i].y, minf(faces[i + 1].y, faces[i + 2].y))
			var high := maxf(faces[i].y, maxf(faces[i + 1].y, faces[i + 2].y))
			for row in range(floori(low * 20), floori(high * 20) + 1):
				if not back.has(row):
					back[row] = PackedVector3Array()
				back[row].append_array([faces[i], faces[i + 1], faces[i + 2]])
	_decks[_deck] = back
	_depths[_deck] = {}


## Depth of the rear body surface at one point of the rear view. Outside the body
## outline it returns the depth of the nearest point further in.
static func _rear(x: float, y: float) -> float:
	var known: Dictionary = _depths[_deck]
	var key := Vector2(x, y)
	if known.has(key):
		return known[key]
	var height := clampf(y, 0.17, 0.955)
	var deck: PackedVector3Array = _decks[_deck].get(floori(height * 20), PackedVector3Array())
	var reach := x
	var depth := -INF
	for attempt in range(60):
		depth = _hit(deck, reach, height)
		if depth > -INF or reach == 0.0:
			break
		reach = move_toward(reach, 0.0, 0.02)
	known[key] = depth
	return depth


static func _hit(deck: PackedVector3Array, x: float, y: float) -> float:
	var depth := -INF
	for i in range(0, deck.size(), 3):
		var a := deck[i]
		var b := deck[i + 1]
		var c := deck[i + 2]
		if (
			(a.x < x and b.x < x and c.x < x)
			or (a.x > x and b.x > x and c.x > x)
			or (a.y < y and b.y < y and c.y < y)
			or (a.y > y and b.y > y and c.y > y)
		):
			continue
		var area := (b.y - c.y) * (a.x - c.x) + (c.x - b.x) * (a.y - c.y)
		if absf(area) < 1e-9:
			continue
		var u := ((b.y - c.y) * (x - c.x) + (c.x - b.x) * (y - c.y)) / area
		var v := ((c.y - a.y) * (x - c.x) + (a.x - c.x) * (y - c.y)) / area
		var w := 1.0 - u - v
		if u >= -1e-4 and v >= -1e-4 and w >= -1e-4:
			depth = maxf(depth, u * a.z + v * b.z + w * c.z)
	return depth


## Points of a strip that lies on the rear of the body. It rises towards the corners
## like the deck and stands `lift` proud of the paint, so it cannot leave the car.
static func _strip(
	start: float, end: float, height: float, width: float, lift: float
) -> Array[PackedVector3Array]:
	var columns := maxi(4, ceili(absf(end - start) / 0.03))
	var rows := maxi(1, ceili(width / 0.03))
	var grid: Array[PackedVector3Array] = []
	for i in range(columns + 1):
		var x := lerpf(start, end, float(i) / columns)
		var rise := height + 0.06 * pow(absf(x), 5)
		var column := PackedVector3Array()
		for j in range(rows + 1):
			var y := rise + width * (float(j) / rows - 0.5)
			column.append(Vector3(x, y, _rear(x, y) + lift))
		grid.append(column)
	return grid


static func _band(
	car: Node3D,
	start: float,
	end: float,
	height: float,
	width: float,
	lift: float,
	color: Color,
	lamp: StringName = &""
) -> void:
	var grid := _strip(start, end, height, width, lift)
	var ribbon := SurfaceTool.new()
	ribbon.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := grid.size() - 1
	var rows := grid[0].size() - 1
	for i in range(columns):
		for j in range(rows):
			for corner: Vector2i in [
				Vector2i(i, j),
				Vector2i(i, j + 1),
				Vector2i(i + 1, j + 1),
				Vector2i(i, j),
				Vector2i(i + 1, j + 1),
				Vector2i(i + 1, j)
			]:
				ribbon.set_uv(Vector2(float(corner.x) / columns, float(corner.y) / rows))
				ribbon.add_vertex(grid[corner.x][corner.y])
	ribbon.generate_normals()
	var part := MeshInstance3D.new()
	part.mesh = ribbon.commit()
	if lamp == &"":
		_attach(car, part, color)
		return
	# The lamp is a soft shape in a shader, not the outline of this strip.
	part.name = "TailLampLeft" if end < 0.0 else "TailLampRight"
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://vehicles/materials/tail_lamp.gdshader")
	glass.set_shader_parameter("segmented", lamp == &"blade")
	glass.set_shader_parameter("ring", lamp == &"rounds")
	glass.set_shader_parameter("bar", lamp == &"bars")
	glass.set_shader_parameter("even", absf(end - start) < 0.4)
	part.material_override = glass
	car.add_child(part)


## Light spill of a lamp strip. It lies on the paint around the lamps, so it stays
## attached at every body angle.
static func _halo(
	car: Node3D,
	start: float,
	end: float,
	height: float,
	width: float,
	lift: float,
	tint: Color,
	lamp: StringName
) -> void:
	var grid := _strip(start, end, height, width, lift)
	var ribbon := SurfaceTool.new()
	ribbon.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := grid.size() - 1
	var rows := grid[0].size() - 1
	for i in range(columns):
		for j in range(rows):
			var corners := [
				Vector2i(i, j),
				Vector2i(i, j + 1),
				Vector2i(i + 1, j + 1),
				Vector2i(i, j),
				Vector2i(i + 1, j + 1),
				Vector2i(i + 1, j)
			]
			if end < start:
				corners.reverse()
			for corner: Vector2i in corners:
				ribbon.set_uv(Vector2(float(corner.x) / columns, float(corner.y) / rows))
				ribbon.add_vertex(grid[corner.x][corner.y])
	ribbon.generate_normals()
	var part := MeshInstance3D.new()
	part.name = "TailHaloLeft" if end < 0.0 else "TailHaloRight"
	part.mesh = ribbon.commit()
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://vehicles/materials/lamp_halo.gdshader")
	surface.set_shader_parameter("tint", tint)
	surface.set_shader_parameter("bars", lamp == &"bars")
	surface.set_shader_parameter("rings", lamp == &"rounds")
	part.material_override = surface
	car.add_child(part)


## One beam for both headlamps. It lights the road, the rails and cars ahead.
static func _headlights(car: Node3D) -> void:
	var beam := SpotLight3D.new()
	beam.name = "Headlights"
	beam.position = Vector3(0, 0.66, -1.95)
	beam.rotation_degrees.x = -5.5
	beam.light_color = Color("fff0d2")
	beam.light_energy = 22.0
	beam.light_specular = 0.25
	beam.spot_range = 62.0
	beam.spot_angle = 36.0
	beam.spot_attenuation = 0.5
	beam.spot_angle_attenuation = 0.6
	car.add_child(beam)


static func _contact_shadow(car: Node3D) -> void:
	var patch := MeshInstance3D.new()
	patch.name = "Contact"
	var plane := PlaneMesh.new()
	plane.size = Vector2(3.2, 5.6)
	patch.mesh = plane
	patch.position.y = 0.035
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = preload("res://vehicles/materials/contact.gdshader")
	patch.material_override = material
	car.add_child(patch)


static func _smooth_profile(sections: Array) -> Array:
	var result := []
	for i in range(sections.size() - 1):
		var a: Vector3 = sections[i]
		for step in range(3):
			result.append(
				a.cubic_interpolate(
					sections[i + 1],
					sections[maxi(i - 1, 0)],
					sections[mini(i + 2, sections.size() - 1)],
					step / 3.0
				)
			)
	result.append(sections.back())
	return result


static func _shell(
	car: Node3D,
	sections: Array,
	color: Color,
	paint: ShaderMaterial = null,
	detailed_glass := false,
	shape := {}
) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body: bool = shape.has("shell")
	var glazing: bool = shape.has("glass") and not body
	var shift: float = 0.0 if body else shape.get("cabin_z", 0.0)
	var tilt: float = shape.get("wedge", 0.0)
	var exponent := 0.42 if body else 0.82
	var last := PackedVector3Array()
	if paint or detailed_glass:
		sections = _smooth_profile(sections)
		if body:
			exponent = shape.edge
	for section: Vector3 in sections:
		var ring := PackedVector3Array()
		for i in range(RING_SIZE):
			var angle := TAU * i / RING_SIZE
			# Below the belt the plan is boxier, so the bumpers wrap around the wheels.
			var plan := exponent
			if body and paint:
				plan = lerpf(minf(0.25, exponent), exponent, smoothstep(0.52, 0.80, section.x))
			var x := signf(cos(angle)) * pow(absf(cos(angle)), plan)
			var z := signf(sin(angle)) * pow(absf(sin(angle)), plan)
			var flare := smoothstep(0.40, 0.83, absf(x)) * smoothstep(0.42, 0.84, absf(z))
			var shoulder := (
				0.068 * flare * (1.0 - smoothstep(0.87, 0.96, section.x)) if body else 0.0
			)
			var lift := tilt * z * section.z * smoothstep(0.35, 0.8, section.x)
			ring.append(Vector3(x * section.y, section.x + shoulder + lift, z * section.z + shift))
		if not last.is_empty():
			for i in range(RING_SIZE):
				var j := (i + 1) % RING_SIZE
				for point: Vector3 in [last[i], last[j], ring[i], ring[i], last[j], ring[j]]:
					mesh.add_vertex(point)
		last = ring
	for i in range(1, RING_SIZE - 1):
		for point: Vector3 in [last[0], last[i], last[i + 1]]:
			mesh.add_vertex(point)
	mesh.index()
	mesh.generate_normals()
	var part := MeshInstance3D.new()
	part.mesh = mesh.commit()
	if body:
		part.name = "Body"
		_keep_deck(part.mesh)
	if paint:
		part.material_override = paint
		car.add_child(part)
	else:
		_attach(car, part, color, false, glazing, detailed_glass)


static func _trim(car: Node3D, at: Vector3, size: Vector3, color: Color, lit: bool = false) -> void:
	var part := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	part.mesh = shape
	part.position = at
	_attach(car, part, color, lit)


static func _attach(
	car: Node3D,
	part: MeshInstance3D,
	color: Color,
	lit: bool = false,
	glazing := false,
	detailed_glass := false
) -> void:
	if glazing:
		var glass := ShaderMaterial.new()
		glass.shader = preload("res://vehicles/materials/glass.gdshader")
		glass.set_shader_parameter("detailed", detailed_glass)
		part.material_override = glass
		car.add_child(part)
		return
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.roughness = 0.86 if color == RUBBER else 0.22
	if color != RUBBER and not lit:
		surface.metallic = 0.38
		surface.clearcoat_enabled = true
		surface.clearcoat = 0.68
		surface.clearcoat_roughness = 0.20
	if lit:
		surface.emission_enabled = true
		surface.emission = color
		surface.emission_energy_multiplier = 2.3
	part.material_override = surface
	car.add_child(part)
