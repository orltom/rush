class_name Waterfalls
extends Node3D
## Waterfalls that cross the road: rocks carry a ledge over it, and the race drives through
## the curtain that falls from it.

const HEIGHT_M := 15.5
const STEP_M := 0.5

var material := ShaderMaterial.new()


func build(road: TrackQuery, terrain: RoadsideTerrain) -> void:
	if road.waterfalls.is_empty():
		return
	material.shader = preload("res://tracks/scenery/waterfall.gdshader")
	material.set_shader_parameter("height", HEIGHT_M + 8.0)
	for index in range(road.waterfalls.size()):
		var frame := road.pose(road.waterfalls[index], 0)
		frame.basis = Basis(Vector3.UP, frame.basis.get_euler().y)
		_arch(frame, road.half_width_m + 3.4, terrain.land)
		_curtain(frame, road.half_width_m + 2.6)


func set_dusk(dusk: float) -> void:
	material.set_shader_parameter("dusk", dusk)


## An arch of rock over the road. The river runs across its back and falls off its edge.
func _arch(frame: Transform3D, half_m: float, rock: ShaderMaterial) -> void:
	const AROUND := 44
	const RIB := 18
	var noise := FastNoiseLite.new()
	noise.seed = 9
	noise.frequency = 0.11
	noise.fractal_octaves = 4
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for step in range(AROUND + 1):
		var angle := PI * step / AROUND
		# The feet reach far below the road, into the slopes on both sides.
		var foot := 16.0 * pow(absf(cos(angle)), 6.0)
		var middle := Vector3(-cos(angle) * (half_m + 4.2), sin(angle) * 17.0 - foot, -3.4)
		var out := Vector3(-cos(angle), sin(angle) * 0.9 + 0.1, 0).normalized()
		for turn in range(RIB + 1):
			var round := TAU * turn / RIB
			var reach := out * cos(round) * 3.6 + Vector3.BACK * sin(round) * 4.6
			var spot := middle + reach
			var rough := noise.get_noise_3dv(frame * spot)
			spot += reach.normalized() * rough * (2.6 if cos(round) > -0.3 else 1.1)
			surface.add_vertex(spot)
			if step > 0 and turn > 0:
				var here := step * (RIB + 1) + turn
				var before := here - RIB - 1
				for index: int in [before - 1, here, before, before - 1, here - 1, here]:
					surface.add_index(index)
	surface.generate_normals()
	var part := MeshInstance3D.new()
	part.name = "Arch"
	part.mesh = surface.commit()
	part.material_override = rock
	part.transform = frame
	add_child(part)


func _curtain(frame: Transform3D, half_m: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tall := HEIGHT_M + 8.0
	var rows := int(tall / 1.5)
	var columns := int(half_m * 2.0 / 1.2)
	for row in range(rows + 1):
		var drop := tall * row / rows
		for column in range(columns + 1):
			var x := lerpf(-half_m, half_m, float(column) / columns)
			# The water shoots over the edge before it falls.
			var out := 1.9 * (1.0 - exp(-drop * 0.45)) + 0.35 * sin(x * 1.7)
			surface.set_uv(Vector2(x + half_m, drop))
			surface.set_uv2(Vector2(0.0, half_m - absf(x)))
			surface.set_normal(Vector3.BACK)
			surface.add_vertex(Vector3(x, HEIGHT_M - drop, out))
			if row > 0 and column > 0:
				var here := row * (columns + 1) + column
				var up := here - columns - 1
				for index: int in [up - 1, up, here, up - 1, here, here - 1]:
					surface.add_index(index)
	var first := (rows + 1) * (columns + 1)
	for puff in range(15):
		var spot := Vector3(
			lerpf(-half_m - 1.0, half_m + 1.0, puff / 14.0), 0.8, 2.2 + sin(puff * 4.1)
		)
		for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
			surface.set_uv(corner)
			surface.set_uv2(Vector2(1.0, puff))
			surface.set_normal(Vector3.BACK)
			surface.add_vertex(spot)
		for index: int in [0, 1, 2, 0, 2, 3]:
			surface.add_index(first + puff * 4 + index)
	var part := MeshInstance3D.new()
	part.name = "Curtain"
	part.mesh = surface.commit()
	part.material_override = material
	part.transform = frame
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.extra_cull_margin = 6.0
	part.visibility_range_end = 900.0
	add_child(part)
