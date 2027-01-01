extends SceneTree

const TRACK := preload("res://tracks/short_coast.tres")
const TICK_S := 1.0 / 60.0

var _failed := false


func _initialize() -> void:
	_seeded_field_and_traffic()
	_pass_a_slower_car()
	_contact_with_traffic()
	if not _failed:
		print("Race field scenarios passed")
	quit(1 if _failed else 0)


func _seeded_field_and_traffic() -> void:
	# Given two races on the same course with the same seed.
	var road := TrackQuery.new(TRACK)
	var profile := VehicleDefinition.new()
	var first := RaceDirector.new(road, profile, [profile], 123)
	var second := RaceDirector.new(road, profile, [profile], 123)
	_expect(first.entrants.size() == 6, "Six cars are entered")
	_expect(first.rank(first.player) == 6, "The player starts last")
	var before: Array[float] = []
	for car in first.traffic.cars:
		before.append(car.distance_m)

	# When both races advance with the same controls.
	var command := DrivingCommand.new()
	for tick in range(360):
		first.advance(TICK_S, command)
		second.advance(TICK_S, command)

	# Then rival styles and positions repeat and civilian cars move forward without a rank.
	for slot in range(RaceDirector.RIVAL_COUNT):
		var a := first.entrants[slot]
		var b := second.entrants[slot]
		_expect(a.vehicle.profile == profile, "Rivals use the player's vehicle limits")
		_expect(a.driver.style.id == b.driver.style.id, "Driver style repeats")
		_expect(a.vehicle.distance_m == b.vehicle.distance_m, "Driver progress repeats")
	_expect(first.traffic.cars.size() == 2, "The course carries civilian traffic")
	for index in range(first.traffic.cars.size()):
		var car := first.traffic.cars[index]
		_expect(car.distance_m > before[index], "Traffic moves in the race direction")
		_expect(car.distance_m == second.traffic.cars[index].distance_m, "Traffic repeats")
	_expect(first.entrants.size() == 6, "Civilian traffic is outside the standings")


func _pass_a_slower_car() -> void:
	# Given a faster rival in a lane with a slower car and space beside it.
	var road := TrackQuery.new(TRACK)
	var profile := VehicleDefinition.new()
	var driver := AiDriver.new(123, DriverStyle.named("balanced"), 1, road)
	var passing := VehicleController.new(profile, road)
	passing.speed_mps = 30.0
	passing.distance_m = 130.0
	passing.offset_m = road.lanes[1]
	var slower := VehicleController.new(profile, road)
	slower.speed_mps = 16.0
	slower.distance_m = 152.0
	slower.offset_m = road.lanes[1]
	var others: Array[VehicleController] = [passing, slower]

	# When the rival plans and drives around the slower car.
	for tick in range(360):
		passing.step(driver.drive(TICK_S, passing, road, others), TICK_S)
		slower.distance_m += 16.0 * TICK_S
		if passing.distance_m > slower.distance_m:
			break

	# Then it changes to a clear lane and moves ahead.
	_expect(driver.lane != 1, "The rival chooses a clear lane")
	_expect(passing.distance_m > slower.distance_m, "The rival passes the slower car")


func _contact_with_traffic() -> void:
	# Given a player car approaching a civilian car in its lane.
	var road := TrackQuery.new(TRACK)
	var race := RaceDirector.new(road, VehicleDefinition.new(), [VehicleDefinition.new()], 123)
	var civilian := race.traffic.cars[0]
	var player := race.player.vehicle
	player.offset_m = civilian.offset_m
	player.distance_m = civilian.distance_m - 3.0
	player.speed_mps = civilian.speed_mps + 10.0
	var before := player.speed_mps
	var station := civilian.distance_m

	# When the two cars overlap.
	player.contact(civilian)

	# Then the player is held back and loses speed without pushing the other car ahead.
	_expect(player.distance_m <= station - VehicleController.LENGTH_M, "Cars separate")
	_expect(player.speed_mps < before, "Contact slows the trailing car")
	_expect(civilian.distance_m == station, "Contact does not advance the leading car")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)
