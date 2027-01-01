extends "res://tracks/pacific_coast/seaside.gd"
## The full length of the coast. Its land follows from the sections of the track.

## Street lamps line the last part of the race, which is driven at dusk.
const LAMPS_FROM := "Fast coast"
const Skyline := preload("res://tracks/scenery/skyline.gd")

var terrain := RoadsideTerrain.new()
var planting := RoadsidePlanting.new()
var settlements := Settlements.new()
var waterfalls := Waterfalls.new()


func build(finish_line := true) -> void:
	super(finish_line)
	detail_road()
	terrain.sea_level = ocean.position.y
	add_child(terrain)
	terrain.build(road)
	add_child(planting)
	planting.build(road, terrain)
	add_child(settlements)
	settlements.build(road, terrain.style.town)
	add_child(waterfalls)
	waterfalls.build(road, terrain)
	add_child(Skyline.build(road, terrain.style, terrain.material, [1]))
	add_child(lamps)
	lamps.from_m = _start_of(LAMPS_FROM)
	lamps.build(road, route.pose)
	_set_dusk(0.0)


func rock_kind() -> String:
	return terrain.style.rocks


func rock_paint() -> Color:
	return terrain.style.rock_paint


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for part: Node in [terrain, planting, settlements, waterfalls]:
			discard(part)


func _start_of(title: String) -> int:
	var from := 0
	for section in road.definition.sections:
		if section.title == title:
			break
		from += section.length_m
	return from


func _show_dusk(dusk: float) -> void:
	super(dusk)
	terrain.set_dusk(dusk)
	settlements.set_dusk(dusk)
	planting.set_dusk(dusk)
	waterfalls.set_dusk(dusk)


func update_view(seconds: float, player: Node3D, camera: Camera3D) -> void:
	super(seconds, player, camera)
	terrain.set_wave_time(seconds)
	route.light_tunnel(station_m)
