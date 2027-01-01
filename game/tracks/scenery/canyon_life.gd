class_name CanyonLife
extends Node3D
## What makes the desert feel lived in: tall cacti on the slopes, camps of painted tents and
## vultures that circle over the road.

const VULTURES := preload("res://tracks/scenery/vulture.gdshader")
const CELL_M := 200
const CACTI: Array[String] = ["cactus_a", "cactus_b", "cactus_c", "cactus_d"]
const FLOCK_EVERY_M := 2300
const FLOCK_SIZE := 4
const SIGHT_M := 750.0

var kit := TownKit.new()
var _road: TrackQuery
var _terrain: RoadsideTerrain
var _rng := RandomNumberGenerator.new()
# Every bird with the middle of its circle, the radius, the height and its phase.
var _birds: Array[Dictionary] = []


func build(road: TrackQuery, terrain: RoadsideTerrain) -> void:
	_road = road
	_terrain = terrain
	_rng.seed = 808
	add_child(kit)
	kit.open("wild")
	var from := 0
	for section in road.definition.sections:
		if section.place == Settlements.CAMP:
			_camp(from + section.length_m / 2)
		from += section.length_m
	_grow()
	kit.finish()
	_flocks()


func _grow() -> void:
	for station in range(60, int(_road.length_m), 24):
		var section := _road.definition.sections[_road.section_at(station)]
		var tunnel := _road.nearest_tunnel(station)
		if section.place != "" or station > tunnel.x - 24 and station < tunnel.y + 24:
			continue
		for side: int in [-1, 1]:
			if _rng.randf() < 0.35:
				continue
			var where := station + _rng.randf_range(-10, 10)
			var share := _rng.randf_range(0.05, 0.34)
			var spot := _terrain.point(where, share, side)
			var above := _terrain.point(where, share + 0.03, side) - spot
			var out := absf(_terrain.ground(where, share, side).x) - _terrain.edge_at(where, side)
			# They stand on ledges and in the open, not on bare walls.
			if absf(above.y) > 0.8 * Vector2(above.x, above.z).length() or out < 2.6:
				continue
			var piece: String = CACTI[_rng.randi() % CACTI.size()]
			_stand(piece, where, spot, _rng.randf_range(0.75, 1.3))


func _stand(piece: String, station_m: float, spot: Vector3, size: float) -> void:
	var turn := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size)
	kit.put(int(station_m / CELL_M), piece, Transform3D(turn, spot), Color.WHITE, _rng.randf())


## Tents in a half circle around a fire, their doors towards it.
func _camp(station: int) -> void:
	for side: int in [-1, 1]:
		var fire := _road.pose(station, side * (_road.half_width_m + 17.0)).origin
		fire.y -= 0.2
		_stand("campfire", station, fire, 1.3)
		for index in range(5):
			var frame := _road.pose(station, 0.0).basis
			var angle := lerpf(-1.9, 1.9, index / 4.0) + _rng.randf_range(-0.12, 0.12)
			var out := frame.x * side * cos(angle) - frame.z * sin(angle)
			var spot := fire + out * _rng.randf_range(8.5, 11.0)
			var door := Basis(Vector3.UP, atan2(-out.x, -out.z))
			var where := Transform3D(door.scaled(Vector3.ONE * _rng.randf_range(1.0, 1.25)), spot)
			var piece := "tent_a" if index % 2 == 0 else "tent_b"
			kit.put(station / CELL_M, piece, where, Color.WHITE, _rng.randf())


func _flocks() -> void:
	var look := ShaderMaterial.new()
	look.shader = VULTURES
	for station in range(1400, int(_road.length_m) - 400, FLOCK_EVERY_M):
		var tunnel := _road.nearest_tunnel(station)
		if station > tunnel.x - 60 and station < tunnel.y + 120:
			continue
		for index in range(FLOCK_SIZE):
			var part := MeshInstance3D.new()
			part.mesh = kit.meshes["vulture"]
			part.material_override = look
			part.set_instance_shader_parameter("phase", _rng.randf() * TAU)
			part.scale = Vector3.ONE * 2.1
			part.visible = false
			add_child(part)
			(
				_birds
				. append(
					{
						"part": part,
						"station": float(station),
						"middle": _road.pose(station + index * 14.0, 0.0).origin,
						"radius": _rng.randf_range(11.0, 26.0),
						"height": 15.0 + index * 5.0,
						"phase": _rng.randf() * TAU,
					}
				)
			)


## Birds circle in a bank. Only those close to the race are moved and shown.
func fly(seconds: float, station_m: float) -> void:
	for bird in _birds:
		var part: MeshInstance3D = bird.part
		part.visible = absf(bird.station - station_m) < SIGHT_M
		if not part.visible:
			continue
		var angle: float = bird.phase + seconds * 9.0 / bird.radius
		var out := Vector3(cos(angle), 0, sin(angle))
		var ahead := Vector3(-sin(angle), 0, cos(angle))
		var spot: Vector3 = bird.middle + out * bird.radius
		spot.y += bird.height + 2.0 * sin(seconds * 0.4 + bird.phase)
		var lean := Basis.looking_at(-ahead, Vector3.UP) * Basis(Vector3.BACK, 0.4)
		part.transform = Transform3D(lean.scaled(Vector3.ONE * 2.1), spot)
