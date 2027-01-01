class_name RaceTime
extends RefCounted
## One way to write a race time, for the clock, the results and the personal bests.


static func text(seconds: float) -> String:
	# Round first, so that 59.996 s reads 1:00.00 and not 0:60.00.
	var hundredths := roundi(seconds * 100.0)
	return "%d:%05.2f" % [hundredths / 6000, (hundredths % 6000) / 100.0]
