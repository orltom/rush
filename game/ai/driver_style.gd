class_name DriverStyle
extends RefCounted
## Habits of one rival driver. Every style drives at the same difficulty with the same
## car limits. The styles differ only in the risks a driver is willing to take.

## One row per style. Add a row to add a style; no code depends on the names.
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
		"nitro_reserve_s": 0.4,
		"boost_bend": 0.01,
		"block": 0.9,
		"brake_test": 0.55,
		"squeeze": 0.9,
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
		"nitro_reserve_s": 0.6,
		"boost_bend": 0.0092,
		"block": 0.6,
		"brake_test": 0.3,
		"squeeze": 0.55,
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
		"nitro_reserve_s": 0.9,
		"boost_bend": 0.0086,
		"block": 0.35,
		"brake_test": 0.12,
		"squeeze": 0.2,
	},
}

var id: String
## Delay after GO before the driver moves.
var reaction_s := 0.25
## Pace in bends. 1 is what the first tests took for the limit. The cars hold their lane up
## to about 1.6.
var cornering := 1.38
## How often the driver answers an attack, from 0 for never to 1 for always: by covering
## the lane a racer wants to pass in, by lifting right in front of one, and by leaning on
## one that is squeezed between the car and the rail.
var block := 0.6
var brake_test := 0.3
var squeeze := 0.55
## Share of the available braking the driver plans with. A higher share brakes later.
var braking := 0.88
## Time gap kept to a car ahead.
var headway_s := 0.6
## How many seconds ahead the driver looks for a slower car and plans a pass.
var plan_s := 3.2
## Speed advantage a free lane must offer before the driver bothers to change.
var pass_gain_mps := 2.0
## Time a faster car from behind must still need to arrive before a lane is entered.
var rear_margin_s := 1.0
## Shortest time between two lane decisions.
var hold_s := 1.3
## Sideways speed of a lane change.
var lane_mps := 3.4
## Nitro kept back for a pass and the finish.
var nitro_reserve_s := 0.6
## Sharpest bend in which the driver still uses nitro.
var boost_bend := 0.0092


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
