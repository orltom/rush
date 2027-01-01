extends SceneTree
## Bake catalog stills offline. No additional viewport is needed during play.


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1280, 560)
	view.transparent_bg = true
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.position = Vector3(8.6, 3.1, 6.6)
	camera.look_at(Vector3(0, 0.51, 0))
	camera.fov = 15
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-39, 26, 0)
	key.light_energy = 1.6
	view.add_child(key)
	var car := Node3D.new()
	view.add_child(car)
	for vehicle in VehicleCatalog.new().all():
		preload("res://vehicles/models/preview_car.gd").racer(car, vehicle)
		await process_frame
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		if image.get_used_rect().size.x < 640:
			push_error("Missing car in still")
			quit(1)
			return
		image.resize(480, 210, Image.INTERPOLATE_LANCZOS)
		if image.save_png("res://vehicles/models/%s.png" % vehicle.id) != OK:
			quit(1)
			return
	quit()
