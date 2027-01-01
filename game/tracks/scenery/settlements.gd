class_name Settlements
extends Node3D
## Villages, harbours and bridges along a road. Each stands where the sections of the track
## name it as their `place`. Everything keeps outside the rail or high above the road.
## The buildings are models, see TownKit. Bridges and lamp strings follow the road itself.

const PIECE_M := 160
const CELL_M := 80
const VILLAGE := "village"
const HARBOUR := "harbour"
const BRIDGE := "bridge"
const CAMP := "camp"
const KIND := SceneryBuilder.Kind
# From the edge of the pavement to the front of the houses.
const FRONT_M := 4.4
const QUAY_M := 24.0
const WALLS := {
	"coast":
	[
		Color("f0d9ac"),
		Color("e3a98a"),
		Color("f4ecdc"),
		Color("e0a078"),
		Color("d9d4bd"),
		Color("eec48c"),
		Color("d98f7a"),
		Color("c9d3cf")
	],
	"alpine": [Color("f2ece0"), Color("efe2c8"), Color("e6e4dc"), Color("f3dcb8")],
	"desert": [Color("d8c6a4"), Color("a8584a"), Color("8fa39a"), Color("c9a468"), Color("b9b2a4")],
}
const HALLS: Array[Color] = [Color("a7b3af"), Color("b5705a"), Color("7f9aac"), Color("cbbf9e")]
const CONTAINERS: Array[Color] = [
	Color("b8452f"), Color("2f6798"), Color("3d8058"), Color("cf942c"), Color("a5a9ad")
]
const HULLS: Array[Color] = [Color("3d7598"), Color("b84636"), Color("eae7dd"), Color("377a62")]
const STEEL := Color("5d6670")
const WHITE := Color("d9dde0")
const WARM := Color(1.0, 0.72, 0.40)

var material := ShaderMaterial.new()
var town := "coast"
var kit: TownKit
var _road: TrackQuery
var _edge := 0.0
var _rng := RandomNumberGenerator.new()
var _houses: Array[String] = []


func build(road: TrackQuery, looks: String) -> void:
	_road = road
	town = looks
	_edge = road.half_width_m + 0.4
	_rng.seed = 4711
	material.shader = preload("res://tracks/scenery/buildings.gdshader")
	var all := spans(road.definition)
	if all.any(func(span: Dictionary) -> bool: return span.place != BRIDGE):
		kit = TownKit.new()
		kit.name = "Kit"
		add_child(kit)
		_houses = kit.open(town)
		kit.material.set_shader_parameter("street_lamps", 0.6 if town == "coast" else 0.2)
		_houses.erase("water_tower")
		kit.open("street")
		kit.open("rest")
	if kit and all.any(func(s: Dictionary) -> bool: return s.place == HARBOUR) or road.rest_stops:
		kit.open("harbour")
	for span in all:
		if span.place == BRIDGE:
			_bridge(span.from, span.to)
			continue
		if span.place == CAMP:
			continue
		var from: int = span.from
		while from < span.to:
			var to := mini(from + PIECE_M, span.to)
			_pavement(from, to, span.place == HARBOUR)
			_fronts(from, to, span.place)
			if span.place == HARBOUR:
				_quay(from, to)
			else:
				var builder := SceneryBuilder.new()
				_strings(builder, from, to)
				_show(builder, "Strings%d" % from)
			kit.finish_ground("%s%d" % [span.place, from])
			from = to
		_landmark(span)
	for gap in road.gaps:
		_jump(gap)
	if kit != null:
		_billboards()
		_warnings()
		for stop in road.rest_stops:
			_rest_stop(stop)
	if kit != null:
		kit.finish()


## Stretches of road with the same place, joined where they touch.
static func spans(track: TrackDefinition) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var from := 0
	for section in track.sections:
		var to := from + section.length_m
		if section.place != "":
			if not found.is_empty() and found[-1].to == from and found[-1].place == section.place:
				found[-1].to = to
			else:
				found.append(
					{"place": section.place, "from": from, "to": to, "title": section.title}
				)
		from = to
	return found


func set_dusk(dusk: float) -> void:
	material.set_shader_parameter("dusk", dusk)
	if kit != null:
		kit.material.set_shader_parameter("dusk", dusk)


func _show(builder: SceneryBuilder, label: String) -> void:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = builder.commit()
	part.material_override = material
	part.visibility_range_end = 1800.0
	add_child(part)


## A level frame beside the road that faces it.
func _site(distance_m: float, lateral_m: float) -> Transform3D:
	var pose := _road.pose(distance_m, lateral_m)
	var along := -pose.basis.z
	along.y = 0.0
	along = along.normalized()
	var inward := along.cross(Vector3.UP) * -signf(lateral_m)
	return Transform3D(Basis(Vector3.UP.cross(inward), Vector3.UP, inward), pose.origin)


func _pick(colors: Array) -> Color:
	var color: Color = colors[_rng.randi() % colors.size()]
	return color * _rng.randf_range(0.9, 1.06)


## Put a model beside the road, its front at `lateral_m`.
func _put(piece: String, distance_m: float, lateral_m: float, paint: Color, turn := 0.0) -> void:
	var frame := _site(distance_m, lateral_m).rotated_local(Vector3.UP, turn)
	_put_at(piece, distance_m, frame, paint)


func _put_at(piece: String, distance_m: float, frame: Transform3D, paint: Color) -> void:
	kit.put(int(distance_m / CELL_M), piece, frame, paint, _rng.randf())


## Cobbles on both sides, with a kerb of hewn stone along the road.
func _pavement(from: int, to: int, wide: bool) -> void:
	const KERB_M := 0.35
	for side: int in [-1, 1]:
		var width := QUAY_M if wide and side < 0 else FRONT_M + 1.2
		for distance in range(from, to, 8):
			var next := mini(distance + 8, to)
			var spots: Array[Vector3] = []
			for step: Vector2 in [
				Vector2(-0.15, 0.0),
				Vector2(0.14, 0.0),
				Vector2(0.14, KERB_M),
				Vector2(0.12, KERB_M),
				Vector2(0.12, width)
			]:
				for station: int in [distance, next]:
					var pose := _road.pose(station, side * (_edge + step.y))
					spots.append(pose.origin + Vector3.UP * step.x)
			for index in range(3):
				var row: int = [0, 1, 3][index]
				var layer := TownKit.ASHLAR if index < 2 else TownKit.COBBLE
				var reach: float = [0.29, KERB_M, width - KERB_M][index]
				var uvs: Array[Vector2] = [
					Vector2(distance, 0),
					Vector2(next, 0),
					Vector2(next, reach),
					Vector2(distance, reach)
				]
				var corners: Array[Vector3] = [
					spots[row * 2], spots[row * 2 + 1], spots[row * 2 + 3], spots[row * 2 + 2]
				]
				if side < 0:
					corners.reverse()
					uvs.reverse()
				kit.surface(corners, uvs, layer, 0.5)


## Boards beside the open road, turned towards the cars that come.
func _billboards() -> void:
	const PICTURES := 6
	var last := -1
	var distance := 620
	while distance < _road.length_m - 300:
		var index := _road.section_at(distance)
		var section := _road.definition.sections[index]
		var tunnel := _road.nearest_tunnel(distance)
		var inside := distance > tunnel.x - 120 and distance < tunnel.y + 60
		var gap := _road.gap_near(distance)
		var jump := distance > gap.x - 260 and distance < gap.y + 60 and gap != Vector2i.ZERO
		var straight := absf(section.turn_deg) < 60.0
		if section.place != "" or inside or jump or not straight:
			distance += 80
			continue
		var picture := _rng.randi() % PICTURES
		if picture == last:
			picture = (picture + 1) % PICTURES
		last = picture
		# The board stands on the open side, where no slope hides it.
		var lateral := -(_edge + 7.0)
		var frame := _site(distance, lateral).rotated_local(Vector3.UP, -deg_to_rad(68.0))
		kit.put(distance / CELL_M, "billboard", frame, Color.WHITE, (picture + 0.5) / PICTURES)
		distance += _rng.randi_range(900, 1500)


## Boards with arrows along the rail where the road gets narrower.
func _warnings() -> void:
	const PITCH_M := 13
	for distance in range(PITCH_M, int(_road.length_m), PITCH_M):
		if _road.widening(distance) - _road.widening(distance + PITCH_M) > 0.12:
			if _road.island_at(distance - TrackQuery.TAPER_M) == Vector2.ZERO:
				var lateral := _road.edge_at(distance, 1.0) + 0.55
				# It faces the cars that come, not the road.
				var frame := _site(distance, lateral).rotated_local(Vector3.UP, PI * 0.5 - 0.2)
				kit.put(distance / CELL_M, "chevron", frame, Color.WHITE, 0.5)


## A petrol station on a lane of its own: canopy and pumps, a shop, lorries and tables.
func _rest_stop(stop: Vector2i) -> void:
	const APRON_M := 26.0
	var middle := (stop.x + stop.y) / 2
	var island := _road.island_at(middle)
	for distance in range(stop.x - 60, stop.y + 60, 8):
		var next := distance + 8
		var corners: Array[Vector3] = []
		for place: Vector2 in [
			Vector2(distance, 0), Vector2(next, 0), Vector2(next, 1), Vector2(distance, 1)
		]:
			var edge := _road.edge_at(place.x, 1.0)
			var reach := (
				APRON_M * smoothstep(0.0, 50.0, minf(place.x - stop.x, stop.y - place.x) + 60.0)
			)
			var pose := _road.pose(place.x, edge - 0.05 + place.y * reach)
			corners.append(pose.origin + Vector3.UP * 0.02)
		var uvs: Array[Vector2] = [
			Vector2(distance, 0),
			Vector2(next, 0),
			Vector2(next, APRON_M),
			Vector2(distance, APRON_M)
		]
		kit.surface(corners, uvs, TownKit.PLASTER, 0.16)
	kit.finish_ground("RestStop%d" % stop.x)
	_put("canopy", middle, island.y, Color.WHITE)
	_put("rest_shop", middle + 4.0, _road.edge_at(middle, 1.0) + 12.0, Color("d8cbb4"))
	for index in range(3):
		var piece := "truck_a" if index % 2 == 0 else "truck_b"
		var frame := _site(middle - 34.0 - index * 5.5, _road.edge_at(middle, 1.0) + 12.0)
		_put_at(piece, middle, frame.rotated_local(Vector3.UP, 1.15), Color.WHITE)
	for index in range(4):
		_put("table", middle + 18.0 + index * 3.2, _road.edge_at(middle, 1.0) + 9.5, Color.WHITE)
	for index in range(2):
		_put(
			"planter_a", middle + 16.0 + index * 14.0, _road.edge_at(middle, 1.0) + 7.5, Color.WHITE
		)
	for distance: int in [stop.x + 12, middle - 34, middle + 34, stop.y - 12]:
		_put("mast", distance, (island.x + island.y) * 0.5, Color.WHITE)
	for distance: int in [stop.x - 420, stop.x - 130]:
		var frame := _site(distance, _road.edge_at(distance, 1.0) + 3.4)
		_put_at(
			"stop_sign", distance, frame.rotated_local(Vector3.UP, PI * 0.5 - 0.25), Color.WHITE
		)


## A narrow street that leaves the main road, with houses on both sides and one at its end.
func _side_street(distance: float, side: int) -> void:
	const WIDE_M := 6.4
	var mouth := _site(distance, side * (_edge + FRONT_M))
	var corners: Array[Vector3] = [
		mouth * Vector3(-WIDE_M * 0.5, 0.14, 0.4),
		mouth * Vector3(WIDE_M * 0.5, 0.14, 0.4),
		mouth * Vector3(WIDE_M * 0.5, 0.14, -34.0),
		mouth * Vector3(-WIDE_M * 0.5, 0.14, -34.0)
	]
	var uvs: Array[Vector2] = [
		Vector2(0, 0), Vector2(WIDE_M, 0), Vector2(WIDE_M, 34), Vector2(0, 34)
	]
	kit.surface(corners, uvs, TownKit.COBBLE, 0.8)
	for way: int in [-1, 1]:
		# The houses of the main road take up the first metres.
		var depth := 11.0
		while depth < 28.0:
			var piece: String = _houses[_rng.randi() % _houses.size()]
			var width := kit.size_of(piece).x - 0.7
			var spot := Vector3(way * WIDE_M * 0.5, 0, -depth - width * 0.5)
			var frame := mouth.translated_local(spot).rotated_local(Vector3.UP, -way * PI * 0.5)
			_put_at(piece, distance, frame, _pick(WALLS[town]))
			depth += width
	var end := mouth.translated_local(Vector3(0, 0, -34.0))
	_put_at(_houses[_rng.randi() % _houses.size()], distance, end, _pick(WALLS[town]))
	for step in range(2):
		var lamp := Vector3(WIDE_M * 0.42 * (1 - step * 2), 0, -8.0 - step * 12.0)
		_put_at("lantern", distance, mouth.translated_local(lamp), Color.WHITE)


func _fronts(from: int, to: int, place: String) -> void:
	for side: int in [-1, 1]:
		if place == HARBOUR and side < 0:
			continue
		var distance := from + _rng.randf_range(0.5, 2.0)
		var last := ""
		var opened := false
		while distance < to - 5.0:
			if not opened and distance > from + 45.0 and distance < to - 30.0:
				# Once per stretch the row opens for a street.
				opened = true
				if _rng.randf() < 0.8:
					_side_street(distance + 3.4, side)
					distance += 6.9
					continue
			var hall := place == HARBOUR and _rng.randf() < 0.45
			var piece: String = "hall_a" if _rng.randf() < 0.5 else "hall_b"
			if not hall:
				piece = _houses[_rng.randi() % _houses.size()]
				if piece == last:
					continue
			var width := kit.size_of(piece).x - 0.7
			if distance + width > to:
				break
			var middle := distance + width * 0.5
			var lateral := side * (_edge + FRONT_M + _rng.randf_range(0.0, 0.7))
			_put(piece, middle, lateral, _pick(HALLS if hall else WALLS[town]))
			if not hall:
				_doorstep(middle, width, side)
			# A second row looks over the first. Nobody sees it closely.
			if _rng.randf() < 0.75:
				var behind: String = _houses[_rng.randi() % _houses.size()]
				if town != "desert":
					behind += "_far"
				var back := side * (_edge + _rng.randf_range(21.0, 25.0))
				_put(behind, middle, back, _pick(WALLS[town]))
			last = piece
			distance += width + (0.1 if _rng.randf() < 0.7 else 4.5)
	for side: int in [-1, 1]:
		var pitch := 38 if place == HARBOUR else 26
		for lamp in range(from + 10, to, pitch):
			_put(
				"mast" if place == HARBOUR else "lantern",
				lamp,
				side * (_edge + 1.0),
				Color.WHITE,
				0.0 if place != HARBOUR else PI * 0.5
			)


## What stands in front of a house: goods, a table or a plant.
func _doorstep(middle: float, width: float, side: int) -> void:
	for spot: float in [-0.4, 0.05, 0.42]:
		var pick := _rng.randf()
		var piece := ""
		if pick < 0.16:
			piece = "goods_a" if _rng.randf() < 0.5 else "goods_b"
		elif pick < 0.34 and town != "desert":
			piece = "table"
		elif pick < 0.62 and town != "desert":
			piece = "planter_a" if _rng.randf() < 0.5 else "planter_b"
		if piece != "":
			var lateral := side * (_edge + _rng.randf_range(2.1, 2.5))
			_put(piece, middle + spot * width, lateral, Color.WHITE, _rng.randf_range(-0.4, 0.4))


## Strings of lamps and flags from house to house across the road.
func _strings(builder: SceneryBuilder, from: int, to: int) -> void:
	var colors: Array[Color] = [Color("c4452f"), Color("e2b23a"), Color("2f7f8c"), Color("e8e3d6")]
	for distance in range(from + 24, to - 8, 44):
		var a := _road.pose(distance, -_edge - 4.0).origin + Vector3.UP * 10.4
		var b := _road.pose(distance + 5, _edge + 4.0).origin + Vector3.UP * 10.4
		var last := a
		for step in range(1, 21):
			var share := step / 20.0
			var spot := a.lerp(b, share) + Vector3.DOWN * 2.4 * sin(PI * share)
			builder.bar(last, spot, 0.035, Color("22252a"))
			if step % 2 == 0:
				var lamp := Transform3D(Basis(), spot + Vector3.DOWN * 0.24)
				builder.box(lamp, Vector3(0.2, 0.24, 0.2), WARM, KIND.LIGHT)
			else:
				var side := (b - a).normalized() * 0.32
				var flag: Array[Vector3] = [
					spot - side, spot + Vector3.DOWN * 0.75, spot + Vector3.DOWN * 0.75, spot + side
				]
				builder.quad(flag, Vector2.ONE, colors[(step / 2 + distance) % colors.size()])
			last = spot


## The water's edge of a harbour: a wall, bollards, containers, goods and boats.
func _quay(from: int, to: int) -> void:
	var rim := -(_edge + QUAY_M)
	for distance in range(from, to, 8):
		var next := mini(distance + 8, to)
		var a := _road.pose(distance, rim).origin + Vector3.UP * 0.12
		var b := _road.pose(next, rim).origin + Vector3.UP * 0.12
		var drop := Vector3.DOWN * 9.0
		kit.surface(
			[a + drop, b + drop, b, a],
			[Vector2(distance, 9), Vector2(next, 9), Vector2(next, 0), Vector2(distance, 0)],
			TownKit.ASHLAR,
			0.7
		)
		if distance % 16 == 0:
			_put("bollard", distance, rim + 0.8, Color.WHITE)
	var distance := from + 8.0
	while distance < to - 14.0:
		var pick := _rng.randf()
		if pick < 0.45:
			for stack in range(_rng.randi_range(1, 3)):
				var lateral := -(_edge + 7.5 + stack * 3.0)
				for level in range(_rng.randi_range(1, 3)):
					var spot := _site(distance + 6.5, lateral)
					spot = spot.translated_local(
						Vector3(_rng.randf_range(-0.1, 0.1), 2.6 * level + 0.1, 0)
					)
					_put_at("container", distance, spot, _pick(CONTAINERS))
			distance += 14.0
		elif pick < 0.7:
			for index in range(3):
				var piece := "goods_a" if _rng.randf() < 0.5 else "goods_b"
				var lateral := -(_edge + _rng.randf_range(4.0, 9.0))
				_put(piece, distance + index * 2.6, lateral, Color.WHITE, _rng.randf() * TAU)
			distance += 9.0
		else:
			distance += 12.0
	for mooring in range(from + 12, to - 6, 22):
		var frame := _site(mooring, rim - 4.2).rotated_local(
			Vector3.UP, _rng.randf_range(-0.12, 0.12)
		)
		frame.origin.y = -8.0
		frame = frame.scaled_local(Vector3.ONE * _rng.randf_range(0.85, 1.25))
		_put_at("boat_a" if _rng.randf() < 0.5 else "boat_b", mooring, frame, _pick(HULLS))


## The one thing everybody remembers: gates and a church, or cranes and a lighthouse.
func _landmark(span: Dictionary) -> void:
	if span.place == VILLAGE:
		for distance: int in [span.from + 6, span.to - 6]:
			if town == "desert":
				_put("water_tower", distance, _edge + 9.0, Color.WHITE)
				continue
			var middle := _road.pose(distance, 0)
			middle.basis = Basis(Vector3.UP, middle.basis.get_euler().y)
			var piece := "gate_3" if _road.half_width_m > 6.5 else "gate_2"
			_put_at(piece, distance, middle, Color.WHITE)
		var church := "church_alpine" if town == "alpine" else "church_coast"
		_put(church, (span.from + span.to) / 2 + 20, _edge + 24.0, WALLS[town][0])
		return
	for distance in range(span.from + 90, span.to - 60, 230):
		var paint := Color("e09a34") if _rng.randf() < 0.5 else Color("5588a8")
		_put("crane", distance, -(_edge + 16.0), paint)
	var mole := _site(span.to - 20, -(_edge + 48.0))
	mole.origin.y = -8.0
	_rock_base(mole)
	_put_at("lighthouse", span.to - 20, mole.translated_local(Vector3.UP * 2.5), Color.WHITE)


## A block of rough stone with leaning sides under the lighthouse.
func _rock_base(frame: Transform3D) -> void:
	for side in range(4):
		var turned := frame.rotated_local(Vector3.UP, side * PI * 0.5)
		kit.surface(
			[
				turned * Vector3(-10, -3, 10),
				turned * Vector3(10, -3, 10),
				turned * Vector3(8, 2.5, 8),
				turned * Vector3(-8, 2.5, 8)
			],
			[Vector2(0, 6), Vector2(20, 6), Vector2(18, 0), Vector2(2, 0)],
			TownKit.RUBBLE,
			0.8
		)
	kit.surface(
		[
			frame * Vector3(-8, 2.5, 8),
			frame * Vector3(8, 2.5, 8),
			frame * Vector3(8, 2.5, -8),
			frame * Vector3(-8, 2.5, -8)
		],
		[Vector2(0, 0), Vector2(16, 0), Vector2(16, 16), Vector2(0, 16)],
		TownKit.COBBLE
	)
	kit.finish_ground("Mole")


## A cable-stayed bridge. The road itself is the deck; the bridge carries it.
func _bridge(from: int, to: int) -> void:
	var length := to - from
	var towers := maxi(1, roundi(length / 340.0))
	var pitch := float(length) / towers
	var side_m := _edge + 0.9
	for index in range(towers):
		var middle := from + pitch * (index + 0.5)
		var builder := SceneryBuilder.new()
		var frame := _road.pose(middle, 0)
		frame.basis = Basis(Vector3.UP, frame.basis.get_euler().y)
		var tops: Array[Vector3] = []
		for side: float in [-1.0, 1.0]:
			var foot := frame * Vector3(side * (side_m + 1.4), -95.0, 0)
			var knee := frame * Vector3(side * (side_m + 1.0), 10.0, 0)
			var top := frame * Vector3(side * 2.6, 62.0, 0)
			builder.bar(foot, knee, 3.2, WHITE * 0.92)
			builder.bar(knee, top, 2.4, WHITE)
			tops.append(top)
			var red := Transform3D(Basis(), top + Vector3.UP * 1.0)
			builder.box(red, Vector3(0.8, 0.8, 0.8), Color(1.0, 0.18, 0.1), KIND.LIGHT)
		builder.bar(tops[0], tops[1], 2.6, WHITE)
		builder.bar(
			frame * Vector3(-side_m + 1.0, 12.5, 0),
			frame * Vector3(side_m - 1.0, 12.5, 0),
			2.0,
			WHITE
		)
		builder.bar(
			frame * Vector3(-side_m - 1.0, -4.0, 0),
			frame * Vector3(side_m + 1.0, -4.0, 0),
			3.0,
			WHITE * 0.9
		)
		for step in range(1, 13):
			for way: float in [-1.0, 1.0]:
				var station := middle + way * step * pitch * 0.5 / 12.6
				for side in range(2):
					var hook := _road.pose(station, (side * 2 - 1) * side_m).origin
					var high := tops[side] + Vector3.DOWN * (2.0 + (12 - step) * 1.5)
					builder.bar(high, hook, 0.13, Color("c9ced2"))
		_show(builder, "Bridge%d" % int(middle))
	_girders(from, to)


## Where the road breaks off over a gorge: stripes that lead up to the ramp, warning lamps
## and the stump of the pier that once carried the bridge.
func _jump(gap: Vector2i) -> void:
	var builder := SceneryBuilder.new()
	for step in range(9):
		for side: float in [-1.0, 1.0]:
			var post := _road.pose(gap.x - 200 + step * 22, side * (_edge + 0.5))
			post.basis = Basis(Vector3.UP, post.basis.get_euler().y)
			builder.box(post, Vector3(0.12, 2.5, 0.12), STEEL)
			for stripe in range(4):
				var color := Color("ffc21a") if (stripe + step) % 2 else Color("15171a")
				var at := Vector3(side * -0.75 + stripe * side * 0.5, 1.5, 0)
				builder.box(post.translated_local(at), Vector3(0.5, 0.9, 0.06), color)
	for side: float in [-1.0, 1.0]:
		var lamp := _road.pose(gap.x - 4, side * (_edge + 0.2)).translated_local(Vector3.UP)
		builder.box(lamp, Vector3(0.3, 0.3, 0.3), Color(1.0, 0.2, 0.08), KIND.LIGHT)
	_show(builder, "Jump%d" % gap.x)


## The girders under the road.
func _girders(from: int, to: int) -> void:
	var side_m := _edge + 0.9
	var from_piece := from
	while from_piece < to:
		var builder := SceneryBuilder.new()
		for distance in range(from_piece, mini(from_piece + PIECE_M * 2, to), 10):
			for side: float in [-1.0, 1.0]:
				var a := _road.pose(distance, side * side_m).origin + Vector3.DOWN * 1.4
				var b := (
					_road.pose(mini(distance + 10, to), side * side_m).origin + Vector3.DOWN * 1.4
				)
				builder.bar(a, b, 1.3, STEEL)
				var low := Vector3.DOWN * 3.2
				builder.bar(a + low, b + low, 0.7, STEEL)
				builder.bar(a + low, b, 0.4, STEEL)
				if side < 0.0 and distance % 40 == 0:
					var lamp := Transform3D(Basis(), a + Vector3.UP * 2.5)
					builder.box(lamp, Vector3(0.3, 0.3, 0.3), WARM, KIND.LIGHT)
		_show(builder, "Girder%d" % from_piece)
		from_piece += PIECE_M * 2
