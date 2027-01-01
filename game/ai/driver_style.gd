class_name DriverStyle
extends RefCounted
## Fixed driving habits. Every style uses the same vehicle limits.

const TABLE := {
	"aggressive":
	{
		"reaction_s": 0.2,
		"cornering": 1.46,
		"braking": 0.92,
		"headway_s": 0.4,
		"plan_s": 2.6,
		"pass_gain_mps": 1.0,
		"rear_margin_s": 0.7,
		"hold_s": 1.0,
		"lane_mps": 4.0,
	},
	"balanced":
	{
		"reaction_s": 0.25,
		"cornering": 1.38,
		"braking": 0.88,
		"headway_s": 0.6,
		"plan_s": 3.2,
		"pass_gain_mps": 2.0,
		"rear_margin_s": 1.0,
		"hold_s": 1.3,
		"lane_mps": 3.4,
	},
	"defensive":
	{
		"reaction_s": 0.3,
		"cornering": 1.30,
		"braking": 0.84,
		"headway_s": 0.85,
		"plan_s": 4.0,
		"pass_gain_mps": 3.0,
		"rear_margin_s": 1.4,
		"hold_s": 1.7,
		"lane_mps": 2.8,
	},
}

var id: String
var reaction_s := 0.25
var cornering := 1.38
var braking := 0.88
var headway_s := 0.6
var plan_s := 3.2
var pass_gain_mps := 2.0
var rear_margin_s := 1.0
var hold_s := 1.3
var lane_mps := 3.4


static func named(key: String) -> DriverStyle:
	var style := DriverStyle.new()
	style.id = key
	var row: Dictionary = TABLE[key]
	for field: String in row:
		style.set(field, row[field])
	return style


static func styles() -> Array[DriverStyle]:
	var all: Array[DriverStyle] = []
	for key: String in TABLE:
		all.append(named(key))
	return all


## The same style with small personal differences. They are fixed for the whole race.
func varied(rng: RandomNumberGenerator) -> DriverStyle:
	var own := DriverStyle.new()
	own.id = id
	for field: String in TABLE["balanced"]:
		own.set(field, get(field) * rng.randf_range(0.95, 1.05))
	return own
