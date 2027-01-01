class_name CarBodies
extends RefCounted
## The shapes and liveries cars can wear. All are neutral designs of our own. Every body
## shares the wheels and stays within the contact size, so a shape never changes a race.

const DEFAULT := &"coupe"

## Rows of a shell hold height, half width and half length. `cabin_z` moves the glass
## along the car, `wedge` lifts the tail over the nose, `edge` is lower for boxier bodies.
const SHAPES: Dictionary[StringName, Dictionary] = {
	&"coupe":
	{
		"shell":
		[
			Vector3(0.16, 0.86, 1.91),
			Vector3(0.27, 0.96, 2.02),
			Vector3(0.46, 1.0, 2.14),
			Vector3(0.58, 1.015, 2.10),
			Vector3(0.70, 1.035, 2.055),
			Vector3(0.81, 1.025, 2.09),
			Vector3(0.88, 0.98, 2.035),
			Vector3(0.93, 0.89, 1.83),
			Vector3(0.96, 0.76, 1.65)
		],
		"glass":
		[
			Vector3(0.91, 0.865, 1.70),
			Vector3(1.04, 0.827, 1.36),
			Vector3(1.19, 0.77, 0.94),
			Vector3(1.25, 0.733, 0.68),
			Vector3(1.275, 0.70, 0.52)
		],
		"roof": [Vector3(1.235, 0.742, 0.76), Vector3(1.28, 0.68, 0.58), Vector3(1.30, 0.53, 0.39)],
		"cabin_z": 0.0,
		"wedge": 0.0,
		"edge": 0.44,
		"lamps": &"blade",
		"wing": &"",
	},
	# Long bonnet, cabin far back, flat and wide.
	&"muscle":
	{
		"shell":
		[
			Vector3(0.18, 0.90, 1.98),
			Vector3(0.29, 0.99, 2.07),
			Vector3(0.48, 1.02, 2.15),
			Vector3(0.62, 1.03, 2.14),
			Vector3(0.76, 1.04, 2.13),
			Vector3(0.88, 1.03, 2.12),
			Vector3(0.96, 0.99, 2.07),
			Vector3(1.0, 0.90, 1.95),
			Vector3(1.015, 0.76, 1.78)
		],
		"glass":
		[
			Vector3(0.97, 0.84, 1.24),
			Vector3(1.09, 0.80, 1.02),
			Vector3(1.22, 0.75, 0.78),
			Vector3(1.30, 0.71, 0.60),
			Vector3(1.33, 0.67, 0.46)
		],
		"roof": [Vector3(1.285, 0.725, 0.68), Vector3(1.34, 0.67, 0.52), Vector3(1.36, 0.52, 0.36)],
		"cabin_z": 0.34,
		"wedge": 0.0,
		"edge": 0.33,
		"lamps": &"bars",
		"wing": &"lip",
	},
	# Low nose, cabin forward, engine and a real wing behind it.
	&"wedge":
	{
		"shell":
		[
			Vector3(0.14, 0.87, 1.90),
			Vector3(0.24, 0.97, 2.00),
			Vector3(0.42, 1.01, 2.12),
			Vector3(0.54, 1.02, 2.09),
			Vector3(0.66, 1.035, 2.05),
			Vector3(0.76, 1.025, 2.06),
			Vector3(0.83, 0.98, 2.0),
			Vector3(0.875, 0.88, 1.80),
			Vector3(0.90, 0.74, 1.58)
		],
		"glass":
		[
			Vector3(0.87, 0.84, 1.42),
			Vector3(0.98, 0.79, 1.12),
			Vector3(1.09, 0.73, 0.78),
			Vector3(1.15, 0.69, 0.56),
			Vector3(1.17, 0.65, 0.42)
		],
		"roof": [Vector3(1.135, 0.70, 0.64), Vector3(1.18, 0.64, 0.48), Vector3(1.20, 0.50, 0.32)],
		"cabin_z": -0.24,
		"wedge": 0.055,
		"edge": 0.5,
		"lamps": &"rounds",
		"wing": &"tall",
	},
	&"sedan":
	{
		"shell":
		[
			Vector3(0.20, 0.86, 1.95),
			Vector3(0.32, 0.94, 2.05),
			Vector3(0.52, 0.97, 2.13),
			Vector3(0.66, 0.985, 2.12),
			Vector3(0.80, 0.99, 2.10),
			Vector3(0.92, 0.97, 2.07),
			Vector3(1.0, 0.92, 1.98),
			Vector3(1.03, 0.84, 1.84),
			Vector3(1.045, 0.72, 1.68)
		],
		"glass":
		[
			Vector3(1.0, 0.85, 1.36),
			Vector3(1.15, 0.81, 1.13),
			Vector3(1.31, 0.76, 0.92),
			Vector3(1.41, 0.72, 0.78),
			Vector3(1.44, 0.68, 0.64)
		],
		"roof": [Vector3(1.395, 0.735, 0.85), Vector3(1.45, 0.67, 0.70), Vector3(1.47, 0.52, 0.52)],
		"cabin_z": 0.14,
		"wedge": 0.0,
		"edge": 0.36,
		"lamps": &"corners",
		"wing": &"",
	},
	&"wagon":
	{
		"shell":
		[
			Vector3(0.24, 0.87, 1.96),
			Vector3(0.36, 0.95, 2.06),
			Vector3(0.56, 0.98, 2.13),
			Vector3(0.70, 0.995, 2.12),
			Vector3(0.86, 1.0, 2.11),
			Vector3(0.98, 0.98, 2.09),
			Vector3(1.06, 0.94, 2.03),
			Vector3(1.09, 0.88, 1.95),
			Vector3(1.10, 0.80, 1.85)
		],
		"glass":
		[
			Vector3(1.06, 0.87, 1.62),
			Vector3(1.22, 0.84, 1.52),
			Vector3(1.40, 0.80, 1.41),
			Vector3(1.50, 0.76, 1.32),
			Vector3(1.53, 0.72, 1.20)
		],
		"roof": [Vector3(1.485, 0.775, 1.40), Vector3(1.55, 0.72, 1.28), Vector3(1.57, 0.58, 1.05)],
		"cabin_z": 0.34,
		"wedge": 0.0,
		"edge": 0.3,
		"lamps": &"corners",
		"wing": &"",
	},
	# A delivery van: tall, straight sides, short bonnet.
	&"van":
	{
		"shell":
		[
			Vector3(0.26, 0.90, 2.00),
			Vector3(0.38, 0.97, 2.08),
			Vector3(0.62, 0.99, 2.13),
			Vector3(0.82, 1.0, 2.13),
			Vector3(1.02, 1.0, 2.12),
			Vector3(1.16, 0.99, 2.10),
			Vector3(1.24, 0.975, 2.06),
			Vector3(1.27, 0.95, 2.02),
			Vector3(1.285, 0.92, 1.98)
		],
		"glass":
		[
			Vector3(1.25, 0.945, 1.76),
			Vector3(1.50, 0.93, 1.70),
			Vector3(1.82, 0.90, 1.62),
			Vector3(1.98, 0.87, 1.56),
			Vector3(2.02, 0.84, 1.48)
		],
		"roof": [Vector3(1.96, 0.88, 1.62), Vector3(2.06, 0.83, 1.52), Vector3(2.09, 0.70, 1.34)],
		"cabin_z": 0.28,
		"wedge": 0.0,
		"edge": 0.26,
		"lamps": &"corners",
		"wing": &"",
	},
}


## Livery of a rival. The first car of a model wears its own colour. The player's model and
## every repeated model get another paint and a stripe, so no two racers look alike.
## Returns the paint, the stripe colour and the kind of stripe the paint shader knows.
static func livery(slot: int, own: Color, is_repeat: bool) -> Dictionary:
	if not is_repeat:
		return {"slot": slot + 1, "paint": own, "stripe": Color.WHITE, "kind": 0}
	var looks: Array[Dictionary] = [
		{"paint": Color("1c4a35"), "stripe": Color("d8c48a"), "kind": 1},
		{"paint": Color("b04a14"), "stripe": Color("14161a"), "kind": 2},
		{"paint": Color("23262c"), "stripe": Color("e0a81c"), "kind": 3},
		{"paint": Color("2d1a36"), "stripe": Color("c9ced6"), "kind": 2},
		{"paint": Color("0d5560"), "stripe": Color("e6e2d6"), "kind": 1},
	]
	var look := looks[slot % looks.size()]
	look.slot = slot + 1
	return look
