extends SceneTree

const TRACK := preload("res://tracks/short_coast.tres")
const ROUTE := preload("res://tracks/short_coast.tscn")

var _failed := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_validate_course_data()
	_locate_lane_positions()
	await _check_road_collision()
	if not _failed:
		print("Short coastal route scenarios passed")
	quit(1 if _failed else 0)


func _validate_course_data() -> void:
	# Given an unnamed track and a track whose finish falls between road samples.
	var unnamed := TrackDefinition.new()
	var off_sample := TrackDefinition.new()
	off_sample.id = &"off_sample"
	off_sample.length_m = 641

	# When the invalid tracks and the short coastal route are validated.
	var unnamed_error := unnamed.validation_error()
	var finish_error := off_sample.validation_error()
	var course_error := TRACK.validation_error()

	# Then only the short coastal route is accepted.
	_expect(unnamed_error == "Invalid track ID", "An empty ID is rejected")
	_expect(finish_error == "Finish must lie on a road sample", "An off-sample finish is rejected")
	_expect(course_error.is_empty(), "The short route is valid")


func _locate_lane_positions() -> void:
	# Given the four-lane coastal route.
	var query := TrackQuery.new(TRACK)
	_expect(query.lanes == [-7.5, -2.5, 2.5, 7.5], "The road has four lane centres")
	_expect(query.pose(0).origin.is_zero_approx(), "The route begins at the course origin")

	for station: float in [10.0, 170.0, 260.0, 428.0, 620.0]:
		# When a position in a lane is converted to world coordinates and back.
		var sample := Vector2(station, query.lanes[1])
		var point := query.pose(sample.x, sample.y).origin
		var projected := query.project(point)

		# Then the track query returns the same station and lateral position.
		_expect(projected.distance_to(sample) < 0.15, "Road position round-trips")


func _check_road_collision() -> void:
	# Given the coastal route is loaded in the physics world.
	var query := TrackQuery.new(TRACK)
	var route := ROUTE.instantiate()
	root.add_child(route)
	await physics_frame
	await physics_frame

	# When a downward ray checks the start, curve and finish.
	for station: float in [4.0, 264.0, 638.0]:
		var point := query.pose(station, query.lanes[2]).origin
		# Then it finds the road in each lane position.
		_expect(_hits_road(point), "Road collision exists at %s m" % station)

	# When the ray checks beyond the road edge and finish, it finds no road.
	var beyond_edge := query.pose(264, query.half_width_m + 2).origin
	var finish := query.pose(query.length_m)
	var beyond_finish := finish.origin - finish.basis.z * 3
	_expect(not _hits_road(beyond_edge), "Road collision stops at the edge")
	_expect(not _hits_road(beyond_finish), "Road collision stops at the finish")


func _hits_road(point: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP, point - Vector3.UP)
	return not root.world_3d.direct_space_state.intersect_ray(ray).is_empty()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)
