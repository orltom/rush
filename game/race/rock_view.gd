class_name RockView
extends Node3D
## Shows the falling rocks of a race: they break out of the slope, bounce once and come to
## rest on the road.

## Called with place and strength when a rock hits the road.
signal landed(place: Transform3D, strength: float)

const RUBBLE := 7
const FROM_M := 24.0
const SHAPES := "res://tracks/scenery/rocks/%s.glb"

var _parts: Dictionary[FallingRock, MeshInstance3D] = {}
var _down: Dictionary[FallingRock, bool] = {}


func show_race(fall: RockFall, looks: String, paint: Color) -> void:
	for part: MeshInstance3D in _parts.values():
		part.queue_free()
	_parts.clear()
	_down.clear()
	if fall.rocks.is_empty():
		return
	var kit: Node = (load(SHAPES % looks) as PackedScene).instantiate()
	var meshes: Array[Mesh] = []
	for part: MeshInstance3D in kit.find_children("Boulder*", "MeshInstance3D", true, false):
		meshes.append(part.mesh)
	var stone: BaseMaterial3D = meshes[0].surface_get_material(0).duplicate()
	stone.albedo_color = paint * 1.1
	kit.free()
	for index in range(fall.rocks.size()):
		var rock := fall.rocks[index]
		var part := MeshInstance3D.new()
		part.mesh = meshes[index % meshes.size()]
		var size := part.mesh.get_aabb().size
		part.scale = Vector3.ONE * rock.radius_m * 2.0 / maxf(size.x, size.z)
		# As high as a car at least, so nobody takes it for a pebble.
		part.scale.y *= maxf(1.0, rock.radius_m * 1.35 / (size.y * part.scale.y))
		part.material_override = stone
		part.visible = false
		add_child(part)
		_parts[rock] = part
		_add_rubble(part, meshes, stone, index)


## Smaller pieces come down around a rock and stay lying beside it.
func _add_rubble(
	part: MeshInstance3D, meshes: Array[Mesh], stone: BaseMaterial3D, index: int
) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = index + 7
	for piece in range(RUBBLE):
		var bit := MeshInstance3D.new()
		bit.mesh = meshes[(index + piece + 1) % meshes.size()]
		bit.material_override = stone
		var angle := rng.randf() * TAU
		var reach := rng.randf_range(0.75, 1.5) / part.scale.x
		bit.position = Vector3(cos(angle) * reach, -0.12 / part.scale.x, sin(angle) * reach)
		bit.basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(
			Vector3.ONE * rng.randf_range(0.10, 0.24)
		)
		part.add_child(bit)


func update_view(road: TrackQuery) -> void:
	for rock: FallingRock in _parts:
		var part := _parts[rock]
		part.visible = rock.fallen_s >= 0.0
		if not part.visible:
			continue
		var done := rock.progress()
		var start := rock.from_side * (road.half_width_m + 6.5)
		var lateral := lerpf(start, rock.offset_m, 1.0 - pow(1.0 - done, 1.6))
		# Down the slope, one bounce on the road, then a short roll.
		var high := FROM_M * maxf(0.0, 1.0 - pow(done / 0.55, 2.0))
		if done > 0.55:
			high = 1.7 * sin(PI * clampf((done - 0.55) / 0.33, 0.0, 1.0))
			if not _down.get(rock, false):
				_down[rock] = true
				landed.emit(road.pose(rock.distance_m, lateral), rock.radius_m / 1.4)
		var pose := road.pose(rock.distance_m, lateral)
		var turn := Basis(Vector3.BACK, rock.from_side * (1.0 - done) * 9.0)
		var size := part.scale
		part.transform = Transform3D(
			(pose.basis * turn).scaled_local(size),
			pose.origin + Vector3.UP * (high + rock.radius_m * 0.25)
		)
