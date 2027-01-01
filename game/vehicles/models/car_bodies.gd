class_name CarBodies
extends RefCounted
## What tells the bodies apart besides their model, and the liveries of the rivals. Every
## body shares the wheels and stays within the contact size, so a shape never changes a race.

const DEFAULT := &"coupe"

## `cabin_z` places the mirrors, `sill` holds height, half width and half length of the
## underside, `lamps` names the tail lamps, `plate` the number plate series and `profile`
## the trim that the paint shader draws.
const SHAPES: Dictionary[StringName, Dictionary] = {
	&"coupe":
	{
		"cabin_z": 0.0,
		"sill": Vector3(0.16, 0.86, 1.91),
		"lamps": &"blade",
		"plate": "PACIFIC",
		"profile": 0,
	},
	# Long bonnet, cabin far back, flat and wide.
	&"muscle":
	{
		"cabin_z": 0.34,
		"sill": Vector3(0.18, 0.90, 1.98),
		"lamps": &"bars",
		"plate": "RIDGE",
		"profile": 1,
	},
	# Low nose, cabin forward, engine and a real wing behind it.
	&"wedge":
	{
		"cabin_z": -0.24,
		"sill": Vector3(0.14, 0.87, 1.90),
		"lamps": &"rounds",
		"plate": "TIDE",
		"profile": 2,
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
