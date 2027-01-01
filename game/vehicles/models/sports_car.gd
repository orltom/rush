class_name SportsCar
extends RefCounted
## Puts a sports car together from its Blender model: paint, glass, lamps, plate and wheels.

const Fixture := preload("res://shared/fixture.gd")
const Wheel := preload("res://vehicles/models/sport_wheel.gd")
const Registration := preload("res://vehicles/models/registration.gd")
const GRILLE_NORMAL := preload("res://vehicles/materials/grille_normal.png")
const GRILLE_ORM := preload("res://vehicles/materials/grille_orm.png")
const RING_SIZE := 80
const MIRROR_ARM := Vector3(0.235, 0.075, 0.11)
const MIRROR_CAP := Vector3(0.224, 0.107, 0.156)
const RUBBER := Color("12141a")
const TINT := Color("0b1118")
const STEEL := Color("565b64")
const PAINTED := &"painted"
const PAINT_SHADER := preload("res://vehicles/materials/paint.gdshader")

## Rear triangles of the body shells, kept so lamps and trim sit exactly on the surface.
static var _decks: Dictionary[String, Dictionary] = {}
static var _depths: Dictionary[String, Dictionary] = {}
static var _deck := ""


## Give a node the body, paint and livery of a car. Builds only when the body or the plate
## changes and returns the material that turns its wheels. `slot` picks the plate number.
static func dress(car: Node3D, definition: VehicleDefinition, look := {}) -> ShaderMaterial:
	var color: Color = look.get("paint", definition.paint)
	var slot: int = look.get("slot", 0)
	var worn := "%s %d" % [definition.id, slot]
	if car.get_meta("worn", "") != worn:
		for part: Node in car.get_meta("parts", []):
			car.remove_child(part)
			part.free()
		var before := car.get_children()
		car.set_meta("wheels", _build(car, definition, color, slot))
		car.set_meta("worn", worn)
		car.set_meta("parts", car.get_children().filter(func(part): return not before.has(part)))
	_repaint(car, color, look)
	return car.get_meta("wheels")


static func _build(
	car: Node3D, definition: VehicleDefinition, color: Color, slot: int
) -> ShaderMaterial:
	var shape: Dictionary = CarBodies.SHAPES[definition.body]
	var cabin_z: float = shape.cabin_z
	var lamps: StringName = shape.lamps
	var wheels := ShaderMaterial.new()
	wheels.shader = preload("res://vehicles/materials/wheel.gdshader")
	wheels.set_shader_parameter("radius", Wheel.RADIUS)
	contact_shadow(car)
	_deck = definition.model.resource_path
	_authored(car, definition.model, _paint(color, shape.profile))
	_headlights(car)
	_underbody(car, shape.sill)
	# The rear trim follows the curvature of the deck and wraps around both corners.
	var wide := lamps != &"blade"
	_band(car, -0.91, 0.91, 0.785, 0.195 if wide else 0.116, 0.004, TINT)
	if not wide:
		_band(car, -0.9, 0.9, 0.883, 0.04, 0.004, color)
	_band(car, -0.84, 0.84, 0.302, 0.183, 0.004, RUBBER)
	for side: int in [-1, 1]:
		_lamps(car, side, lamps)
		_band(car, side * 0.33, side * 0.83, 0.471, 0.062, 0.005, RUBBER)
		_band(car, side * 0.36, side * 0.79, 0.477, 0.009, 0.009, STEEL)
		_mirror(car, Vector3(side * 0.895, 0.99, cabin_z - 0.5), MIRROR_ARM, RUBBER)
		_mirror(car, Vector3(side * 0.99, 1.025, cabin_z - 0.49), MIRROR_CAP, color)
		_band(car, side * 0.59, side * 0.74, 0.494, 0.025, 0.006, Color("850f0a"))
		_halo(car, side * 0.2, side * 0.95, 0.772, 0.21, 0.013, Color("ff1704"), lamps)
		_pipe(car, side * 0.64, 0.049, 2.103, RUBBER)
		var rim := Wheel.build(side)
		for z: float in [Wheel.AXLES.x, Wheel.AXLES.y]:
			var wheel := MeshInstance3D.new()
			wheel.name = ("Front" if z < 0.0 else "Rear") + ("Left" if side < 0 else "Right")
			wheel.mesh = rim
			wheel.position = Vector3(Wheel.CENTER_X * side, Wheel.RADIUS, z)
			wheel.material_override = wheels
			car.add_child(wheel)
			wheel_house(car, side, z)
	# Remember which trim parts carry the body colour, so the car can be repainted.
	for child in car.get_children():
		var part := child as MeshInstance3D
		var surface := part.material_override as StandardMaterial3D if part else null
		if surface and surface.albedo_color == color:
			part.set_meta(PAINTED, true)
	Registration.mount(car, slot, _rear(0.0, 0.515) + 0.024, shape.plate)
	return wheels


static func _paint(color: Color, profile: int) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = PAINT_SHADER
	paint.set_shader_parameter("paint", color)
	paint.set_shader_parameter("axles", Wheel.AXLES)
	paint.set_shader_parameter("radius", Wheel.RADIUS)
	paint.set_shader_parameter("grille_normal", GRILLE_NORMAL)
	paint.set_shader_parameter("grille_orm", GRILLE_ORM)
	paint.set_shader_parameter("profile", profile)
	return paint


static func _mirror(car: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	Fixture.add(car, Transform3D(Basis.IDENTITY, at), size, color, false, true)


## Import rigid panels in vehicle coordinates. All enamel shares this driver's
## shader so street reflections and liveries follow the whole car.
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
			_glaze(car, part)
		else:
			part.material_override = paint
			car.add_child(part)
		if part.name == &"Body":
			_keep_deck(part.mesh)
	root.free()


## Tail lamps tell the bodies apart from behind, where the player sees them most.
static func _lamps(car: Node3D, side: int, kind: StringName) -> void:
	var red := Color("ff361c")
	match kind:
		&"bars":
			for i in range(3):
				var x := 0.36 + 0.19 * i
				_band(car, side * x, side * (x + 0.14), 0.80, 0.16, 0.009, red, kind)
		&"rounds":
			for x: float in [0.44, 0.68]:
				_band(car, side * x, side * (x + 0.19), 0.79, 0.17, 0.009, red, kind)
		_:
			_band(car, side * 0.27, side * 0.9, 0.79, 0.084, 0.009, red, kind)


## Close the body from below and hang the parts under it: exhaust with silencer, drive
## shaft, axle carriers and the arms that hold the wheels.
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
static func wheel_house(car: Node3D, side: int, z: float) -> void:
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


## Give a built car another paint without rebuilding it.
static func _repaint(car: Node3D, color: Color, look := {}) -> void:
	for child: Node in car.get_meta("parts"):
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


static func contact_shadow(car: Node3D) -> void:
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


static func _trim(car: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var part := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	part.mesh = shape
	part.position = at
	_attach(car, part, color)


static func _glaze(car: Node3D, part: MeshInstance3D) -> void:
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://vehicles/materials/glass.gdshader")
	part.material_override = glass
	car.add_child(part)


static func _attach(car: Node3D, part: MeshInstance3D, color: Color) -> void:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.roughness = 0.86 if color == RUBBER else 0.22
	if color != RUBBER:
		surface.metallic = 0.38
		surface.clearcoat_enabled = true
		surface.clearcoat = 0.68
		surface.clearcoat_roughness = 0.20
	part.material_override = surface
	car.add_child(part)
