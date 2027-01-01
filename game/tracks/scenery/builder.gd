class_name SceneryBuilder
extends RefCounted
## Puts simple solids together for buildings.gdshader: bridges and strings of lamps. Every
## solid stands in a frame of its own: x to the right, y up, z towards the viewer.

enum Kind { PLAIN, LIGHT }

var _surface := SurfaceTool.new()


func _init() -> void:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_smooth_group(-1)


func commit() -> ArrayMesh:
	_surface.generate_normals()
	return _surface.commit()


func quad(corners: Array[Vector3], size: Vector2, color: Color, kind := Kind.PLAIN) -> void:
	var places := [Vector2.ZERO, Vector2(0, size.y), size, Vector2(size.x, 0)]
	_surface.set_color(color)
	for index: int in [0, 1, 2, 0, 2, 3]:
		_surface.set_uv(places[index])
		_surface.set_uv2(Vector2(kind, 0))
		_surface.add_vertex(corners[index])


## A box standing on the ground of its frame.
func box(frame: Transform3D, size: Vector3, color: Color, kind := Kind.PLAIN) -> void:
	var x := size.x * 0.5
	var z := size.z * 0.5
	var feet := [Vector3(-x, 0, z), Vector3(x, 0, z), Vector3(x, 0, -z), Vector3(-x, 0, -z)]
	var up := Vector3.UP * size.y
	for side in range(4):
		var a: Vector3 = feet[side]
		var b: Vector3 = feet[(side + 1) % 4]
		quad(
			[frame * a, frame * (a + up), frame * (b + up), frame * b],
			Vector2(a.distance_to(b), size.y),
			color,
			kind
		)
	quad(
		[
			frame * (feet[0] + up),
			frame * (feet[3] + up),
			frame * (feet[2] + up),
			frame * (feet[1] + up)
		],
		Vector2(size.x, size.z),
		color,
		kind
	)


## A bar between two points, in world space.
func bar(from: Vector3, to: Vector3, width: float, color: Color, kind := Kind.PLAIN) -> void:
	var along := to - from
	var up := Vector3.UP if absf(along.normalized().y) < 0.9 else Vector3.RIGHT
	var right := along.cross(up).normalized() * width * 0.5
	var over := right.cross(along).normalized() * width * 0.5
	var rim := [right + over, -right + over, -right - over, right - over]
	for side in range(4):
		var a: Vector3 = rim[side]
		var b: Vector3 = rim[(side + 1) % 4]
		quad([from + a, to + a, to + b, from + b], Vector2(width, along.length()), color, kind)
