extends SceneTree

const COURSE := preload("res://tracks/short_coast.tscn")

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Given a short route with the coastal scene and a tunnel.
	var route := COURSE.instantiate()
	root.add_child(route)
	var look: Node3D = route.look
	_expect(route.track.tunnels == [Vector2i(300, 380)], "The route contains one 80 m tunnel")
	_expect(look.find_child("TunnelShell", true, false) != null, "The tunnel shell is present")
	_expect(look.find_child("ApproachRidge", true, false) != null, "The approach ridge is present")

	# When the short race clock advances, the sky, sea and road share the dusk value.
	look.update_view(12.0)
	var middle: float = look.dusk
	_expect(middle > 0.0 and middle < 1.0, "Dusk transitions gradually")
	_expect(look.water.get_shader_parameter("dusk") == middle, "The sea follows the sky")
	look.update_view(25.0)
	_expect(is_equal_approx(look.dusk, 1.0), "The short race reaches night")
	_expect(is_zero_approx(look.sun.light_energy), "The sun has set")

	# Then starting a new race restores the opening light.
	look.update_view(0.0)
	_expect(is_zero_approx(look.dusk) and look.sun.light_energy > 0.0, "Retry restores daylight")
	if not _failed:
		print("Coastal look scenarios passed")
	quit(1 if _failed else 0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)
