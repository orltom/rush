extends Node3D

enum Surface { STONE, FOLIAGE, FOAM, RIDGE, APPROACH }

const ROCK := Color("857360")
const NEEDLES := Color("3c4826")
const BARK := Color("443733")
const SEA_LEVEL := -8.0

const TREE_SITES := [Vector2(222, 0.26), Vector2(239, 0.19), Vector2(265, 0.4)]
const INLAND_STEPS := 32
const SEAWARD_STEPS := 9

var grass_blades := 14
var coast: TrackDefinition
var _material := ShaderMaterial.new()
var _mesh := SurfaceTool.new()
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()


func build(pose: Callable, definition: TrackDefinition) -> void:
	coast = definition
	_rng.seed = 123
	_noise.seed = 123
	_noise.frequency = 0.08
	_noise.fractal_octaves = 4
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	_mesh.set_uv(Vector2.ZERO)
	_ridges()
	_offshore()
	_slope(pose, 1)
	_slope(pose, -1)
	_portals(pose)
	for site in TREE_SITES:
		var profile := _profile(site.x, site.y, 1)
		var frame: Transform3D = pose.call(site.x, profile.x)
		_pine(frame.origin + Vector3.UP * (profile.y - 0.45), _rng.randf_range(4.8, 6.7))
	_verge(pose)
	_mesh.generate_normals()
	var landscape := MeshInstance3D.new()
	landscape.mesh = _mesh.commit()
	_material.shader = preload("res://tracks/pacific_coast/materials/mineral.gdshader")
	landscape.material_override = _material
	add_child(landscape)
	add_child(preload("res://tracks/pacific_coast/approach_ridge.gd").build(_material))


func _ridges() -> void:
	# Keep the first pass skyline without changing the seed stream for the foreground.
	_mesh.set_uv(Vector2(Surface.RIDGE, 0))
	var foreground_state := _rng.state
	var ridge_rng := RandomNumberGenerator.new()
	ridge_rng.seed = 123
	for layer in range(3):
		var base := Vector3(-440 + layer * 115, -15, -1090 + layer * 160)
		var last := base
		for i in range(1, 72):
			var height := (
				minf(110, i * 4.0) * (0.8 + 0.17 * sin(i * 0.48 + layer))
				+ ridge_rng.randf_range(-5, 5)
			)
			var next := base + Vector3(i * 15, height, 0)
			if layer > 0:
				_finish_spur(last, next, layer * 2)
			else:
				_quad(
					last,
					next,
					Vector3(next.x, -20, next.z),
					Vector3(last.x, -20, last.z),
					Color("495364")
				)
			last = next
	_rng.state = foreground_state
	_mesh.set_uv(Vector2.ZERO)


## Carry the nearest skyline down to the water in fluted spurs. Both
## neighbours sample their common edge at exactly the same coordinates.
func _finish_spur(left: Vector3, right: Vector3, steps: int) -> void:
	_mesh.set_uv(Vector2(Surface.APPROACH, 0))
	var previous := PackedVector3Array()
	for column in range(steps + 1):
		var top := left.lerp(right, float(column) / steps)
		var points := PackedVector3Array()
		for row in range(steps * 3 + 1):
			var t := float(row) / (steps * 3)
			var x := top.x
			var fold := _noise.get_noise_2d(x * 0.42 + t * 2.0, left.z + t * 4.0)
			var reach := 41.0 + 13.0 * sin(x * 0.063) + 17.0 * fold
			var y := (
				lerpf(top.y + 3.0 * fold, -20.0, t)
				+ sin(PI * t) * (6.0 * fold + 1.5 * sin(t * 17.0))
			)
			var rib := _noise.get_noise_2d(x * 1.6 - t * 8.0, left.z + 7.0 * t)
			var point := Vector3(x, y + 2.5 * rib, top.z + 18.0 * fold + reach * t + 6.0 * rib)
			# Sparse wind-bent pines mark the scale of the nearest promontory.
			if steps == 4 and column > 0 and row in [0, 5, 8] and x < 65 and point.y > 5:
				if rib > 0.04 and _rng.randf() < 0.32:
					_pine(point - Vector3.UP * 0.55, _rng.randf_range(2.6, 4.9))
					_mesh.set_uv(Vector2(Surface.APPROACH, 0))
			points.append(point)
			if row > 0 and column > 0:
				_quad(previous[row - 1], points[row - 1], point, previous[row], ROCK)
		previous = points


func _verge(pose: Callable) -> void:
	# A low shelf outside the guardrail leaves the horizon clear.
	for distance in range(-20, coast.length_m + 28, 2):
		if distance >= coast.tunnel.x - 4 and distance <= coast.tunnel.y + 4:
			continue
		var height := 0.59 + 0.43 * _noise.get_noise_2d(distance * 0.58, 3)
		var frame: Transform3D = pose.call(distance, -11.86)
		var root := frame.origin + Vector3.DOWN * 0.47
		var tint := Color("414631").lerp(Color("99824c"), _rng.randf_range(0.1, 0.65))
		_mound(root, Vector3(1.55, height, 2.5), tint, true)
		for i in range(3):
			var clump := root + frame.basis.z * _rng.randf_range(-1.2, 1.2)
			clump += frame.basis.x * _rng.randf_range(-0.6, 0.6)
			_mound(clump, Vector3(0.81, height * _rng.randf_range(0.85, 1.57), 1.05), tint, true)
			_grass(clump + Vector3.UP * (height * 0.76))


func set_dusk(dusk: float) -> void:
	_material.set_shader_parameter("dusk", dusk)


func set_wave_time(seconds: float) -> void:
	_material.set_shader_parameter("wave_time", seconds)


func _offshore() -> void:
	# A few landmarks, each with a low broken shoulder at the waterline.
	for site: Vector3 in [Vector3(-94, 9, -135), Vector3(-92, 12, -293), Vector3(-81, 7, -470)]:
		var base := Vector3(site.x, SEA_LEVEL - 1, site.z)
		var size := Vector3(0.68, 1.0, 0.84) * site.y
		_mound(base, size, Color("574b46"))
		_mound(base + Vector3.RIGHT * size.x, size * Vector3(0.82, 0.36, 0.73), ROCK)
		var last := Vector3.ZERO
		for i in range(41):
			var angle := TAU * i / 40
			var radial := Vector3(cos(angle), 0, sin(angle)) * size
			if i > 0:
				var center := base + Vector3.UP * 1.1
				_breaker(
					center + last * 0.56,
					center + radial * 0.56,
					center + radial * 1.96,
					center + last * 1.96
				)
			last = radial


func _breaker(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	# UV.y is the normalized distance from the rock face to open water.
	var corners := [a, b, c, d]
	_mesh.set_color(Color.WHITE)
	for i in [0, 1, 2, 0, 2, 3]:
		_mesh.set_uv(Vector2(Surface.FOAM, 0 if i < 2 else 1))
		_mesh.add_vertex(corners[i])
	_mesh.set_uv(Vector2.ZERO)


func _waterline(row: PackedVector3Array) -> Vector3:
	for i in range(1, row.size()):
		if row[i].y <= SEA_LEVEL:
			var factor := inverse_lerp(row[i - 1].y, row[i].y, SEA_LEVEL)
			return row[i - 1].lerp(row[i], factor) + Vector3.UP * 0.09
	return row[-1]


func _slope(pose: Callable, side: int) -> void:
	# Adjacent metre samples share the same edge, including the ends of each shelf.
	var last := PackedVector3Array()
	var steps := INLAND_STEPS if side > 0 else SEAWARD_STEPS
	for distance in range(-40, coast.length_m + 50):
		var frame: Transform3D = pose.call(distance, 0)
		var row := PackedVector3Array()
		for j in range(steps + 1):
			var t := float(j) / steps
			var profile := _profile(distance, t, side)
			if distance >= coast.tunnel.x - 1 and distance <= coast.tunnel.y + 1:
				profile.x = side * maxf(absf(profile.x), 11.0)
			var point := frame * Vector3(profile.x, profile.y, 0)
			row.append(point)
			if j > 0 and not last.is_empty():
				var tint := _noise.get_noise_2d(distance * 0.4, j * 0.7)
				var color := ROCK.lightened(0.06 + tint * 0.12)
				_quad(last[j - 1], row[j - 1], point, last[j], color)
				_plant(point, profile, distance, j, side)
		if side < 0 and not last.is_empty():
			var a := _waterline(last)
			var b := _waterline(row)
			var seaward := -frame.basis.x
			_breaker(a - seaward, b - seaward, b + seaward * 8, a + seaward * 8)
		last = row


func surface_height(distance_m: float, lateral_m: float) -> float:
	# Follows the rows of the slope mesh so roadside objects rest on it.
	var station := floorf(distance_m)
	return lerpf(
		_row_height(station, lateral_m), _row_height(station + 1, lateral_m), distance_m - station
	)


func _row_height(distance: float, lateral_m: float) -> float:
	var side := 1 if lateral_m > 0 else -1
	var steps := INLAND_STEPS if side > 0 else SEAWARD_STEPS
	var last := _profile(distance, 0, side)
	for j in range(1, steps + 1):
		var next := _profile(distance, float(j) / steps, side)
		if absf(next.x) >= absf(lateral_m):
			var span := absf(next.x) - absf(last.x)
			var weight := clampf((absf(lateral_m) - absf(last.x)) / maxf(span, 0.001), 0, 1)
			return lerpf(last.y, next.y, weight)
		last = next
	return last.y


func _profile(distance: float, t: float, side: int) -> Vector2:
	var ridge := _noise.get_noise_2d(distance * 0.24, 12)
	var detail := _noise.get_noise_2d(distance + t * 9, t * 42)
	if side < 0:
		return Vector2(-9.9 - t * (9 + ridge * 6), -0.32 - 11 * t * t + detail * t * 2)
	# Inclined seams, a lower talus bank and a broken crest above the road.
	var seam := _noise.get_noise_2d(distance - t * 15, t * 12)
	var rise := 27 + 12 * sin(distance * 0.036) + ridge * 15
	var x := 10.05 + 7 * t + 27 * pow(t, 3) + (seam * 4 + detail) * smoothstep(0.0, 0.34, t)
	var y := -0.5 + rise * pow(t, 1.3) + detail * minf(t * 9, 1.9)
	return Vector2(maxf(10.15, x), y)


func _plant(point: Vector3, profile: Vector2, distance: int, level: int, side: int) -> void:
	if distance >= coast.tunnel.x - 6 and distance <= coast.tunnel.y + 6 and point.y < 10:
		return
	if point.y < -1 or absf(profile.x) < 10.65:
		return
	var cover := _noise.get_noise_2d(distance * 0.68, level * 1.1)
	if side > 0 and level in [6, 19, 29] and cover > 0 and _rng.randf() < 0.061:
		_pine(point - Vector3.UP * 0.6, _rng.randf_range(3.0, 7.5))
	if level < 8 and cover > -0.24:
		_grass(point)
		if _rng.randf() < 0.23:
			var radius := _rng.randf_range(0.09, 0.37)
			_mound(
				point,
				Vector3(radius, radius * 0.63, radius * 1.26),
				ROCK.lightened(_rng.randf_range(0, 0.24))
			)
	if cover < -0.06 or _rng.randf() > 0.26:
		return
	var size := minf(absf(profile.x) - 10.25, _rng.randf_range(0.42, 1.38))
	if side < 0:
		size *= 0.62
	var color := NEEDLES.lerp(Color("998347"), _rng.randf_range(0, 0.6))
	_mound(point, Vector3(size, size * 0.79, size * 1.18), color, true)


func _grass(point: Vector3) -> void:
	for blade in range(14):
		var root := (
			point + Vector3(_rng.randf_range(-0.24, 0.24), -0.085, _rng.randf_range(-0.32, 0.32))
		)
		var tip := (
			root
			+ Vector3(
				_rng.randf_range(-0.12, 0.26),
				_rng.randf_range(0.30, 0.79),
				_rng.randf_range(-0.25, 0.25)
			)
		)
		if blade >= grass_blades:
			continue
		var width := Vector3(0.024, 0, 0.035)
		_triangle(root - width, tip, root + width, Color("a99254"))


func _portals(pose: Callable) -> void:
	for station in [coast.tunnel.x, coast.tunnel.y]:
		var face: Transform3D = pose.call(station, 0)
		_mesh.set_uv(Vector2(Surface.STONE, 0))
		for i in range(24):
			var points := PackedVector3Array()
			for j in [i, i + 1]:
				var angle: float = PI * j / 24.0
				var x := -11.55 * cos(angle)
				points.append(face * Vector3(x, 3 + 5.85 * sin(angle), 0))
				points.append(face * Vector3(x * 1.25, 11 + sin(j), 0.75 * cos(j)))
			_quad(points[0], points[1], points[3], points[2], ROCK)
	for distance in range(coast.tunnel.x, coast.tunnel.y + 1, 3):
		var frame: Transform3D = pose.call(distance, 0)
		var t := float(distance - coast.tunnel.x) / (coast.tunnel.y - coast.tunnel.x)
		var crown := 5 + 11 * sin(PI * t)
		for x in range(-12, 25, 4):
			var h := crown + x * 0.29 + _rng.randf_range(0.0, 3.5)
			var root := frame * Vector3(x, 9.5, 0)
			_mound(root, Vector3(6, h, 6), ROCK)
			_mound(root + Vector3.UP * h * 0.83, Vector3(3, 1.8, 2), NEEDLES, true)
			if x in [-4, 12] and _rng.randf() < 0.05:
				_pine(root + Vector3.UP * h * 0.72, _rng.randf_range(3, 7))
		for side in [-1, 1]:
			for j in range(3):
				var offset := 16.2 + j * 4.2
				var foot := frame * Vector3(side * offset, -9, 0)
				_mound(foot, Vector3(4.5, 21 - j * 4 + 5 * sin(t * PI), 7), ROCK)


func _pine(root: Vector3, height: float) -> void:
	var lean := _rng.randf_range(-0.32, 0.07)
	var spread := _rng.randf_range(0.26, 0.53)
	var fork := root + Vector3(lean, _rng.randf_range(0.41, 0.62), 0) * height
	_branch(root, fork, height * 0.038)
	for i in range(7):
		var angle := i * 2.4 + _rng.randf_range(-0.45, 0.45)
		var limb := (
			Vector3(cos(angle) * spread + lean, 0.53 - i * 0.05, sin(angle) * spread) * height
		)
		var elbow := fork + limb * 0.5 + Vector3.DOWN * height * 0.07
		_branch(fork, elbow, 0.022 * height)
		_branch(elbow, fork + limb, 0.015 * height)
		for j in range(3):
			var tip := fork + limb + Vector3(cos(j * 2.1), 0, sin(j * 2.1)) * height * 0.105
			_mound(
				tip,
				Vector3(0.23, 0.11, 0.20) * height,
				NEEDLES.darkened(_rng.randf_range(0, 0.45)),
				true
			)


## One pine on its own, a metre tall, for landscapes that plant many of them.
func loose_pine(variant: int) -> ArrayMesh:
	_rng.seed = 700 + variant
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	_mesh.set_uv(Vector2.ZERO)
	_pine(Vector3.ZERO, 1.0)
	_mesh.generate_normals()
	return _mesh.commit()


func _branch(a: Vector3, b: Vector3, width: float) -> void:
	for direction in [Vector3.RIGHT, Vector3.BACK]:
		var r: Vector3 = direction * width
		_quad(a - r, b - r * 0.4, b + r * 0.4, a + r, BARK)


func _mound(base: Vector3, size: Vector3, color: Color, foliage: bool = false) -> void:
	_mesh.set_uv(Vector2(Surface.FOLIAGE if foliage else Surface.STONE, 0))
	var last := PackedVector3Array()
	var samples := 9 if foliage else 16
	var soften := not foliage and size.length_squared() > 16.0
	var count := samples * 2 if soften else samples
	var steps := 3 if foliage else 7
	for level in range(steps):
		var ring := PackedVector3Array()
		var t := float(level) / steps
		for j in range(samples):
			var angle := TAU * j / samples
			var radius := sqrt(1 - t * t) * _rng.randf_range(0.59 if foliage else 0.73, 1.05)
			var offset := Vector3(radius * cos(angle) + t * 0.17, t, radius * sin(angle))
			if foliage:
				offset.y += _rng.randf_range(-0.21, 0.2)
			ring.append(base + size * offset)
		if soften:
			# Cut large rock corners without changing the seeded vegetation sequence.
			var rounded := PackedVector3Array()
			for j in range(samples):
				var next := ring[(j + 1) % samples]
				rounded.append(ring[j].lerp(next, 0.20))
				rounded.append(ring[j].lerp(next, 0.80))
			ring = rounded
		for j in range(count):
			var k := (j + 1) % count
			if level > 0:
				_quad(last[j], last[k], ring[k], ring[j], color)
			if level == steps - 1:
				_triangle(ring[j], ring[k], base + Vector3.UP * size.y, color)
			elif level == 0:
				_triangle(ring[k], ring[j], base - Vector3.UP * minf(size.y * 0.32, 1.1), color)
		last = ring
	_mesh.set_uv(Vector2.ZERO)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_triangle(a, b, c, color)
	_triangle(a, c, d, color)


func _triangle(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	_mesh.set_color(color)
	_mesh.add_vertex(a)
	_mesh.add_vertex(b)
	_mesh.add_vertex(c)
