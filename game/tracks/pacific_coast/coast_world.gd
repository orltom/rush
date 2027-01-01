extends "res://tracks/pacific_coast/seaside.gd"
## The short coast: 640 m with everything placed by hand.

var landscape := preload("res://tracks/pacific_coast/headland.gd").new()
var dressing := preload("res://tracks/pacific_coast/art/roadside_kit/roadside_dressing.gd").new()
var sailboat := preload("res://tracks/pacific_coast/art/coastal_details/sailboat.gd").new()
var gulls := preload("res://tracks/pacific_coast/art/coastal_details/gulls.gd").new()


func _init() -> void:
	road = TrackQuery.new(TrackCatalog.new().find(&"pacific_coast"))


func build(finish_line := true) -> void:
	super(finish_line)
	add_child(landscape)
	landscape.build(route.pose)
	add_child(dressing)
	dressing.build(route.pose, landscape.surface_height, route.paving)
	add_child(lamps)
	lamps.build(road, route.pose)
	_set_dusk(0.0)
	gulls.transform = route.pose(213.0, -31.0)
	add_child(gulls)
	sailboat.name = "Sailboat"
	# Keep the sail clear of the sun in the coastal chase view.
	var lookout := route.pose(200.0, -189.0)
	sailboat.position = lookout.origin - lookout.basis.z * 200.0
	sailboat.position.y = ocean.position.y
	sailboat.rotation = Vector3(0.08, 0.44, 0.0)
	add_child(sailboat)
	var chevron := preload("res://tracks/pacific_coast/art/coastal_details/chevron.gd").new()
	chevron.transform = route.pose(232.0, -11.2)
	add_child(chevron)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for part: Node in [landscape, dressing, gulls, sailboat]:
			discard(part)


func apply_preset(window: Window) -> void:
	var args := OS.get_cmdline_user_args()
	if "--preset=low" in args:
		window.msaa_3d = Viewport.MSAA_DISABLED
		$Sun.directional_shadow_max_distance = 75.0
		landscape.grass_blades = 6
	elif "--preset=high" in args:
		window.msaa_3d = Viewport.MSAA_4X
		$Sun.directional_shadow_max_distance = 210.0
		RenderingServer.directional_shadow_atlas_set_size(8192, false)
	else:
		window.msaa_3d = Viewport.MSAA_4X


func _show_dusk(dusk: float) -> void:
	super(dusk)
	landscape.set_dusk(dusk)
	sailboat.set_dusk(dusk)


func update_view(seconds: float, player: Node3D, camera: Camera3D) -> void:
	super(seconds, player, camera)
	landscape.set_wave_time(seconds)
	gulls.fly(seconds)
