extends RefCounted

## A saddle inland of the tunnel exit. Keep the toes below the coastal bank
## and the back of the formation out of the shared skyline mesh.
const ROCK := Color("877869")
const ORIGIN := Vector3(14, 0, -490)
const STEP_M := 4
const COLUMNS := 52
const ROWS := 68


static func build(material: ShaderMaterial) -> MeshInstance3D:
	var noise := FastNoiseLite.new()
	noise.seed = 46123
	noise.frequency = 0.037
	noise.fractal_octaves = 3
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_uv(Vector2(4, 0))
	for row in range(ROWS + 1):
		for column in range(COLUMNS + 1):
			var point := ORIGIN + Vector3(column, 0, -row) * STEP_M
			point.y = _height(point.x, ORIGIN.z - point.z, noise)
			surface.set_color(ROCK.lightened(0.13 * noise.get_noise_2d(point.x, point.z)))
			surface.add_vertex(point)
			if row > 0 and column > 0:
				var i := row * (COLUMNS + 1) + column
				var above := i - COLUMNS - 1
				for index in [above - 1, i - 1, i, above - 1, i, above]:
					surface.add_index(index)
	surface.generate_normals()
	var ridge := MeshInstance3D.new()
	ridge.name = "ApproachRidge"
	ridge.mesh = surface.commit()
	ridge.material_override = material
	return ridge


static func _height(x: float, z: float, noise: FastNoiseLite) -> float:
	var fold := noise.get_noise_2d(x, z)
	var spur := x + 0.23 * (z - 130) + 8.0 * fold
	var peak := 101.0 - absf(spur - 77) * 0.65
	var shoulder := 83.0 - absf(spur - 136) * 0.78
	var crest := maxf(peak, shoulder) - absf(z - 130 + 0.24 * x) * 0.95
	var wall := minf((x - 14) * 2.05, (222 - x) * 1.25)
	var foot := minf(z, ROWS * STEP_M - z)
	return (
		minf(wall, minf(foot, crest))
		+ smoothstep(0, 25, minf(wall, foot)) * (14.0 * fold + 1.4 * sin(0.39 * x + 0.17 * z))
		- 9.0
	)
