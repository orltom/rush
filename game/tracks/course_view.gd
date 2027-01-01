class_name CourseView
extends Node3D

var road: TrackQuery
## Where the player is. The scene sets it before each update.
var station_m := 0.0
var route := preload("res://tracks/pacific_coast/coastal_route.gd").new()


func build(finish_line := true) -> void:
	add_child(route)
	route.build(road, false, finish_line)


## Which scanned rocks lie in this landscape, see tracks/scenery/rocks.
func rock_kind() -> String:
	return "dry"


## The tint that fits those rocks to the ground.
func rock_paint() -> Color:
	return Color.WHITE


## Parts are created with the view and join the tree in build. A view that is replaced
## before it was built has to free them itself.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		discard(route)


func discard(part: Node) -> void:
	if is_instance_valid(part) and part.get_parent() == null:
		part.free()


func update_view(_seconds: float, _car: Node3D, _camera: Camera3D) -> void:
	pass


## Show the damage where a wreck hit the rail on the given side. A torn rail was broken
## through. A plain course shows nothing.
func break_rail(_distance_m: float, _side: float, _is_torn: bool) -> void:
	pass


## Remove all rail damage, for a new race.
func mend_rails() -> void:
	pass


## Shader parameters that tell a car's paint which lights it passes. Empty by default.
func car_lighting() -> Dictionary:
	return {}
