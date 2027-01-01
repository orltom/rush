extends SceneTree

const TRACK := preload("res://tracks/short_coast.tres")
const ROUTE := preload("res://main.tscn")

var _failed := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var invalid := TrackDefinition.new()
	_expect(not invalid.validation_error().is_empty(), "An empty ID is rejected")
	invalid.id = &"off_sample"
	invalid.length_m = 641
	_expect(not invalid.validation_error().is_empty(), "The finish must match a road sample")
	_expect(TRACK.validation_error().is_empty(), "The short route is valid")

	var query := TrackQuery.new(TRACK)
	_expect(query.lanes == [-7.5, -2.5, 2.5, 7.5], "The four lanes fit inside the road")
	_expect(query.pose(0).origin.is_zero_approx(), "The grid starts at the course origin")
	for station: float in [10.0, 170.0, 260.0, 428.0, 620.0]:
		var sample := Vector2(station, query.lanes[1])
		var point := query.pose(sample.x, sample.y).origin
		_expect(query.project(point).distance_to(sample) < 0.15, "Road position round-trips")

	var route := ROUTE.instantiate()
	root.add_child(route)
	await physics_frame
	await physics_frame
	for station: float in [4.0, 264.0, 638.0]:
		var point := query.pose(station, query.lanes[2]).origin
		_expect(_hits_road(point), "Road collision exists at %s m" % station)
	_expect(not _hits_road(query.pose(264, query.half_width_m + 2).origin), "Road has an edge")
	_expect(not _hits_road(query.pose(query.length_m).origin + Vector3.FORWARD * 3), "Road ends")
	if not _failed:
		print("Short coastal route checks passed")
	quit(1 if _failed else 0)


func _hits_road(point: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP, point - Vector3.UP)
	return not root.world_3d.direct_space_state.intersect_ray(ray).is_empty()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)
