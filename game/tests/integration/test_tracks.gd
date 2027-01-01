extends SceneTree

const Route := preload("res://tracks/pacific_coast/coastal_route.gd")

var failed := false


func _initialize() -> void:
	# Given the production catalog
	var catalog := TrackCatalog.new()
	# When look up the coast
	var coast := catalog.find(&"pacific_coast")
	# Then find a valid course
	_check(coast != null and not catalog.register(coast), "Duplicate id")
	_check(catalog.find(&"hills") == null, "Fixture absent from default catalog")
	_check(catalog.register(preload("res://tests/fixtures/hills.tres")), "Register second track")
	_reject_invalid_tracks(coast)
	_course(coast)
	_course(catalog.find(&"hills"))
	quit(1 if failed else 0)


func _check(ok: bool, label: String) -> void:
	if not ok and not failed:
		push_error(label)
		failed = true


func _reject_invalid_tracks(coast: TrackDefinition) -> void:
	# Given invalid track fields
	var catalog := TrackCatalog.new()
	var changes := {
		"length_m": 639,
		"lane_width_m": 2.0,
		"turn_radians": NAN,
		"peak_grade": 1.0,
		"wavelength_m": 0,
		"tunnel": Vector2i(382, 300),
		"ceiling_m": 3.0
	}
	# When apply each mutation
	for field: String in changes:
		var invalid: TrackDefinition = coast.duplicate()
		invalid.id = &"invalid"
		invalid.set(field, changes[field])
		# Then reject the definition
		_check(not catalog.register(invalid), "Reject " + field)


func _course(track: TrackDefinition) -> void:
	# Given a track query
	var road := TrackQuery.new(track)
	var geometry := Route.new()
	# When build geometry
	geometry.build(road)
	# Then match lanes and route poses
	_check(road.lanes.size() == 4, "Four lanes")
	var previous := road.pose(0, 0)
	for station in range(1, track.length_m + 1):
		var frame := road.pose(station, 0)
		var step := previous.origin.distance_to(frame.origin)
		_check(frame.is_finite() and absf(step - 1) < 0.001, "Continuous metre sampling")
		_check(frame.origin.z < previous.origin.z, "Forward progress")
		previous = frame
		if station % 10 == 0:
			for lane in road.lanes:
				var point := geometry.pose(station, lane)
				var projected := road.project(point.origin)
				_check(projected.distance_to(Vector2(station, lane)) < 0.12, "Lane projection")
				_check(absf(lane) < road.rail_limit_m, "Safe lane")
	_drive(road)
	geometry.free()
	print("TRACK ", track.id, " ", track.length_m, " m")


func _drive(road: TrackQuery) -> void:
	# Given a car beyond the edge
	var car := VehicleController.new(VehicleCatalog.new().all()[0])
	var cmd := DrivingCommand.new()
	car.offset_m = road.half_width_m + 1
	# When advance one tick
	car.advance(1.0 / 60, cmd, road)
	# Then begin the reset
	_check(car.reset_s == 1.0, "Off-road impact")
	for tick in range(60):
		car.advance(1.0 / 60, cmd, road)
	_check(car.reset_s == 0 and car.offset_m == road.lanes.back(), "Data-driven reset")
	for tick in range(2400):
		cmd.throttle = clampf((25 - car.speed_mps) * 0.3, 0, 1)
		cmd.steer = clampf(-car.offset_m * 0.22, -1, 1)
		car.advance(1.0 / 60, cmd, road)
		if car.distance_m >= road.length_m:
			break
	_check(car.distance_m >= road.length_m and car.crashes == 1, "Complete course after reset")
