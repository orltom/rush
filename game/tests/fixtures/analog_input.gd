extends RefCounted
## Stands in for a stick and pedals: every value lies between the ends, never on a key.

var steer := 0.0
var throttle := 0.0
var brake := 0.0
var reads := 0


func read() -> DrivingCommand:
	reads += 1
	var command := DrivingCommand.new()
	command.steer = steer
	command.throttle = throttle
	command.brake = brake
	return command
