class_name RockFall
extends RefCounted
## The places where rocks come down on the road. The seed decides which lanes they block,
## and one lane always stays free.

# A rock lets go when the player is this many seconds away, but no closer than MIN_WAKE_M.
# The first ones give a warning, the last ones land just ahead.
const WAKE_S := Vector2(4.2, 2.6)
const MIN_WAKE_M := 90.0
const BEHIND_M := 160.0
const SPREAD_M := 19.0
const PER_PLACE := 4
const MASS := "res://race/traffic/civilian.tres"

## Every rock of the race, in the order of the road.
var rocks: Array[FallingRock] = []


func _init(road: TrackQuery, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 104729 + 3
	var data := load(MASS) as VehicleDefinition
	for place in road.rockfalls:
		var count := road.definition.lane_count
		var free := rng.randi_range(0, count - 1)
		for index in range(PER_PLACE):
			# Two in one lane, then two in the other, so the gap is easy to read.
			var lane := (free + 1 + floori(index * 2.0 / PER_PLACE) % (count - 1)) % count
			var station := place + index * SPREAD_M + rng.randf_range(-3.0, 3.0)
			var rock := FallingRock.new(data, station, road.lanes[lane], 1.0)
			rock.offset_m += rng.randf_range(-0.4, 0.4)
			rock.radius_m = rng.randf_range(2.0, 2.9)
			rock.wake_s = lerpf(WAKE_S.x, WAKE_S.y, float(index) / (PER_PLACE - 1))
			rock.from_side = _side(road, station, rock.offset_m)
			rocks.append(rock)


## The rock comes from the closer slope, if there is one on the left.
func _side(road: TrackQuery, station_m: float, lane_m: float) -> float:
	var index := road.section_at(station_m)
	if index < 0 or lane_m > 0.0:
		return 1.0
	var section := road.definition.sections[index]
	return -1.0 if section.far_bank_m > 20.0 and section.gorge_m < 4.0 else 1.0


## Let go of the rocks the player gets close to, and roll those that are loose. Whoever is
## in front of the player passes before they fall.
func advance(dt: float, player_m: float, player_mps: float) -> void:
	for rock in rocks:
		var wake := maxf(MIN_WAKE_M, player_mps * rock.wake_s)
		if rock.fallen_s < 0.0 and rock.distance_m < player_m + wake:
			rock.fallen_s = 0.0
		rock.roll(dt)


## The rocks drivers have to reckon with.
func on_road(last_racer_m: float) -> Array[VehicleController]:
	var found: Array[VehicleController] = []
	for rock in rocks:
		if rock.fallen_s >= 0.0 and rock.distance_m > last_racer_m - BEHIND_M:
			found.append(rock)
	return found


func strike(car: VehicleController) -> void:
	for rock in rocks:
		if absf(rock.distance_m - car.distance_m) < 8.0:
			rock.strike(car)
