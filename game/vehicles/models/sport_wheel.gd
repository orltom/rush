extends RefCounted
## A sports wheel: low tyre, dark alloy rim with five split spokes, brake disc and caliper.
## UV.x names the material for the wheel shader, UV.y carries a value for it.

const SEGMENTS := 64
const RADIUS := Suspension.RADIUS
const CENTER_X := Suspension.CENTER_X
const AXLES := Suspension.AXLES
const SPOKES := 5

const RUBBER := 0.0
const RIM := 1.0
const SPOKE := 2.0
## A flat ring in the plane of the spokes. It replaces them when they turn too fast to see.
const SMEAR := 3.0
const DISC := 4.0
## The only part that does not turn with the wheel.
const CALIPER := 5.0
const DARK := 6.0

# Each section is (axial position, radius) in metres, looking out from the car.
const TYRE := [
	Vector2(-0.106, 0.250),
	Vector2(-0.114, 0.284),
	Vector2(-0.112, 0.316),
	Vector2(-0.102, 0.334),
	Vector2(-0.086, 0.3425),
	Vector2(-0.066, RADIUS),
	Vector2(0.066, RADIUS),
	Vector2(0.086, 0.3425),
	Vector2(0.102, 0.334),
	Vector2(0.112, 0.316),
	Vector2(0.115, 0.290),
	Vector2(0.109, 0.264),
	Vector2(0.102, 0.254)
]
const LIP := [
	Vector2(0.102, 0.256),
	Vector2(0.108, 0.252),
	Vector2(0.108, 0.245),
	Vector2(0.097, 0.239),
	Vector2(0.050, 0.233),
	Vector2(-0.080, 0.228)
]


static func build(side: int) -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	_turn(mesh, side, TYRE, RUBBER)
	_turn(mesh, side, LIP, RIM)
	_turn(mesh, side, [Vector2(-0.030, 0.230), Vector2(-0.030, 0.0)], DARK)
	_turn(mesh, side, [Vector2(0.020, 0.186), Vector2(0.020, 0.095)], DISC)
	_turn(mesh, side, [Vector2(0.020, 0.186), Vector2(-0.004, 0.186)], DISC)
	_turn(mesh, side, [Vector2(0.022, 0.096), Vector2(0.040, 0.088), Vector2(0.040, 0.0)], DARK)
	_turn(mesh, side, [Vector2(0.088, 0.238), Vector2(0.078, 0.045)], SMEAR)
	# Hub with a small cap and five bolts between the spokes.
	_turn(mesh, side, [Vector2(0.040, 0.062), Vector2(0.072, 0.058), Vector2(0.076, 0.050)], SPOKE)
	_turn(mesh, side, [Vector2(0.076, 0.050), Vector2(0.074, 0.028)], SPOKE)
	_turn(mesh, side, [Vector2(0.074, 0.028), Vector2(0.081, 0.024), Vector2(0.081, 0.0)], DARK)
	for index in range(SPOKES):
		var angle := TAU * index / SPOKES
		for fork: float in [-1.0, 1.0]:
			_spoke(mesh, side, angle, fork)
	_caliper(mesh, side)
	mesh.generate_normals()
	mesh.index()
	return mesh.commit()


## The wheel of an everyday car: a taller tyre and a pressed cover with two rings of holes.
static func build_plain(side: int) -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tyre := TYRE.slice(0, -2)
	tyre.append_array([Vector2(0.109, 0.232), Vector2(0.098, 0.216)])
	_turn(mesh, side, tyre, RUBBER)
	_turn(mesh, side, [Vector2(-0.030, 0.240), Vector2(-0.030, 0.0)], DARK)
	_turn(mesh, side, [Vector2(0.098, 0.222), Vector2(0.104, 0.206), Vector2(0.092, 0.190)], DISC)
	_turn(mesh, side, [Vector2(0.092, 0.190), Vector2(0.082, 0.105), Vector2(0.098, 0.072)], DISC)
	_turn(mesh, side, [Vector2(0.098, 0.072), Vector2(0.104, 0.045), Vector2(0.104, 0.0)], DISC)
	mesh.generate_normals()
	mesh.index()
	return mesh.commit()


static func _turn(mesh: SurfaceTool, side: int, profile: Array, part: float) -> void:
	mesh.set_smooth_group(int(part) + 1)
	for i in range(SEGMENTS):
		for j in range(1, profile.size()):
			# End caps need a single triangle per sector.
			var corners := [0, 1, 2] if profile[j].y == 0 else [0, 1, 2, 2, 1, 3]
			for corner: int in corners:
				var section: Vector2 = profile[j - 1 + corner % 2]
				var angle := TAU * ((i + (1 if corner >= 2 else 0)) % SEGMENTS) / SEGMENTS
				mesh.set_uv(Vector2(part, 0))
				mesh.add_vertex(
					Vector3(side * section.x, section.y * cos(angle), section.y * sin(angle))
				)


## One half of a split spoke. It dips from the rim to the hub, widens at both ends and has
## bevelled edges, so it catches light like a cast part.
static func _spoke(mesh: SurfaceTool, side: int, angle: float, fork: float) -> void:
	const RINGS := 5
	var rows: Array[PackedVector3Array] = []
	for ring in range(RINGS + 1):
		var t := float(ring) / RINGS
		var radius := lerpf(0.048, 0.240, t)
		var centre := angle + fork * lerpf(0.16, 0.235, t)
		var half := lerpf(0.0135, 0.0125, sin(t * PI)) + 0.007 * t * t
		var front := lerpf(0.074, 0.098, t * t)
		var row := PackedVector3Array()
		for point: Vector2 in [
			Vector2(-1.0, 0.034),
			Vector2(-1.0, 0.007),
			Vector2(-0.62, 0.0),
			Vector2(0.62, 0.0),
			Vector2(1.0, 0.007),
			Vector2(1.0, 0.034)
		]:
			var turn := centre + point.x * half / radius
			row.append(Vector3(side * (front - point.y), radius * cos(turn), radius * sin(turn)))
		rows.append(row)
	mesh.set_smooth_group(-1)
	for ring in range(RINGS):
		for edge in range(5):
			# The machined face is brighter than the flanks.
			var face := 1.0 if edge == 2 else 0.35
			for corner: Vector2i in [
				Vector2i(0, 0),
				Vector2i(1, 0),
				Vector2i(1, 1),
				Vector2i(0, 0),
				Vector2i(1, 1),
				Vector2i(0, 1)
			]:
				mesh.set_uv(Vector2(SPOKE, face))
				mesh.add_vertex(rows[ring + corner.x][edge + corner.y])


## A brake caliper that hugs the front edge of the disc and stands still.
static func _caliper(mesh: SurfaceTool, side: int) -> void:
	const STEPS := 6
	mesh.set_smooth_group(-1)
	for step in range(STEPS):
		var from := deg_to_rad(-112.0 + 58.0 * step / STEPS)
		var to := deg_to_rad(-112.0 + 58.0 * (step + 1) / STEPS)
		var ring := [Vector2(0.046, 0.128), Vector2(0.046, 0.196), Vector2(0.0, 0.200)]
		for band in range(2):
			var a: Vector2 = ring[band]
			var b: Vector2 = ring[band + 1]
			var quad := [
				Vector3(side * a.x, a.y * cos(from), a.y * sin(from)),
				Vector3(side * b.x, b.y * cos(from), b.y * sin(from)),
				Vector3(side * b.x, b.y * cos(to), b.y * sin(to)),
				Vector3(side * a.x, a.y * cos(to), a.y * sin(to))
			]
			for index: int in [0, 1, 2, 0, 2, 3]:
				mesh.set_uv(Vector2(CALIPER, 0))
				mesh.add_vertex(quad[index])
