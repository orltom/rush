extends RefCounted
## Ranges far from the road. They run along it, so they drift past in the distance.

const STEP_M := 60
const NEAR := Vector2(620, 150)
const FAR := Vector2(1150, 290)


## One mesh with two ranges on each of the given sides.
static func build(
	road: TrackQuery, style: SceneryStyle, material: Material, sides: Array[int]
) -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 123
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_uv(Vector2(3, 0))
	surface.set_color(style.ridge)
	var start := road.pose(0, 0).origin
	var finish := road.pose(road.length_m, 0).origin
	var centres := PackedVector3Array()
	for station in range(0, int(road.length_m) + 1, 40):
		centres.append(road.pose(station, 0).origin)
	for side in sides:
		for layer: Vector2 in [NEAR, FAR]:
			var last := Vector3.ZERO
			var z := start.z + 1200.0
			while z > finish.z - 5000.0:
				# Follow the broad course of the road, not its bends.
				var share := inverse_lerp(start.z, finish.z, z)
				var middle := Vector3.ZERO
				for offset: float in [-0.06, -0.03, 0.0, 0.03, 0.06]:
					middle += road.pose(clampf(share + offset, 0, 1) * road.length_m, 0).origin
				middle /= 5.0
				# A pass winds far away from that course. The range keeps outside of every bend.
				var out := side * middle.x
				for centre in centres:
					out = maxf(out, side * centre.x - 0.5 * absf(centre.z - z))
				var phase := layer.x * 0.01 + side
				var wave := 0.62 + 0.25 * sin(z * 0.0041 + phase) + 0.13 * sin(z * 0.0127)
				if style.mesas:
					wave = smoothstep(0.42, 0.55, wave) * 0.55 + 0.28
				var top := Vector3(
					side * (out + layer.x + 90.0 * sin(z * 0.0023)),
					(
						layer.y * wave * style.ridge_height
						+ rng.randf_range(-9, 9) * (0.3 if style.mesas else 1.0)
						+ maxf(0.0, middle.y)
					),
					z
				)
				if last != Vector3.ZERO:
					var foot := Vector3(top.x, minf(-20.0, middle.y - 60.0), top.z)
					var foot_before := Vector3(last.x, foot.y, last.z)
					for corner: Vector3 in [last, top, foot, last, foot, foot_before]:
						surface.add_vertex(corner)
				last = top
				z -= STEP_M
	surface.generate_normals()
	var ranges := MeshInstance3D.new()
	ranges.name = "Ridges"
	ranges.mesh = surface.commit()
	ranges.material_override = material
	ranges.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ranges
