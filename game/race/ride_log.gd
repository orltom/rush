class_name RideLog
extends Node
## Writes down what the picture did during a ride, for hunting hitches on real hardware.
## `task run LOG=true` turns it on. It notes every frame that took too long with what was
## going on, a summary every few seconds and each restart. It holds no personal data.

const FLAG := "--log"
const FILE := "ride.log"
const SUMMARY_S := 5.0
# A frame is late when it took this many times as long as the screen allows.
const LATE := 1.6

var path := ""
var scene: Node3D
var _file: FileAccess
var _frame_ms := 1000.0 / 60.0
var _last_us := 0
var _times := PackedFloat32Array()
var _gpu := PackedFloat32Array()
var _nodes := 0
var _memory := 0.0
var _last_m := 0.0
# The longest step and the longest part of it for the rules since the last frame.
var _step_ms := 0.0
var _rules_ms := 0.0
var _steps := PackedFloat32Array()


static func is_wanted() -> bool:
	return FLAG in OS.get_cmdline_user_args()


## From a checkout the log lands in reports/ next to the game, otherwise in the user folder.
static func folder() -> String:
	var reports := ProjectSettings.globalize_path("res://").path_join("../reports").simplify_path()
	if OS.has_feature("editor") and DirAccess.make_dir_recursive_absolute(reports) == OK:
		return reports
	return ProjectSettings.globalize_path("user://")


func _init(race_scene: Node3D, file_path := "") -> void:
	scene = race_scene
	path = file_path if file_path else folder().path_join(FILE)


func _ready() -> void:
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		push_warning("The ride log cannot be written: %s" % path)
		set_process(false)
		return
	var window := get_window()
	var rate := DisplayServer.screen_get_refresh_rate(window.current_screen)
	if rate > 0.0:
		_frame_ms = 1000.0 / rate
	else:
		# Some screens do not tell.
		rate = -1.0
	RenderingServer.viewport_set_measure_render_time(window.get_viewport_rid(), true)
	note("%s, %s, %d threads" % [OS.get_name(), OS.get_processor_name(), OS.get_processor_count()])
	note(
		(
			"%s, %s, %s"
			% [
				RenderingServer.get_video_adapter_name(),
				RenderingServer.get_video_adapter_api_version(),
				RenderingServer.get_current_rendering_method()
			]
		)
	)
	note(
		(
			"screen %s at %.2f Hz, window %s, drawn %s, msaa %d, vsync %d"
			% [
				DisplayServer.screen_get_size(window.current_screen),
				rate,
				window.size,
				window.get_visible_rect().size,
				window.msaa_3d,
				DisplayServer.window_get_vsync_mode()
			]
		)
	)
	note("track %s, 3D at %.0f%%" % [scene.road.definition.id, window.scaling_3d_scale * 100.0])
	if scene.picture_scale:
		scene.picture_scale.changed.connect(
			func(share: float) -> void: note("3D at %.0f%%" % (share * 100.0))
		)
	print("Ride log: ", path)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var took := (now - _last_us) / 1000.0
	var fresh := _last_us == 0
	_last_us = now
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var memory := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	var view := get_viewport().get_viewport_rid()
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(view)
	var metres: float = scene.driver.distance_m
	if not fresh:
		_times.append(took)
		_gpu.append(gpu)
		if took > _frame_ms * LATE:
			_note_late(took, gpu, nodes - _nodes, memory - _memory)
		if absf(metres - _last_m) > 100.0:
			note("JUMP from %.0f m to %.0f m" % [_last_m, metres])
	_step_ms = 0.0
	_rules_ms = 0.0
	_nodes = nodes
	_memory = memory
	_last_m = metres
	if _times.size() * _frame_ms > SUMMARY_S * 1000.0:
		_sum_up()


func _exit_tree() -> void:
	if _file:
		_sum_up()
		_file.close()
		_file = null


## The scene tells how long its last step took.
func measure(step_us: int, rules_us: int) -> void:
	_step_ms = maxf(_step_ms, step_us / 1000.0)
	_rules_ms = maxf(_rules_ms, rules_us / 1000.0)
	_steps.append(step_us / 1000.0)


func note(text: String) -> void:
	if _file:
		_file.store_line("%9.2f  %s" % [Time.get_ticks_msec() / 1000.0, text])


func _note_late(took: float, gpu: float, nodes: int, memory: float) -> void:
	var car: VehicleController = scene.driver
	var tunnel: Vector2 = scene.road.nearest_tunnel(car.distance_m)
	var what := PackedStringArray()
	for flag: Array in [
		[car.boost, "nitro"],
		[car.reset_s > 0.0, "wreck"],
		[car.air_s > 0.0, "jump"],
		[tunnel.x < car.distance_m and tunnel.y > car.distance_m, "tunnel"],
		[scene.road.weather.storm(car.distance_m) > 0.0, "storm"],
		[scene.paused, "paused"],
		[scene.finished, "finished"]
	]:
		if flag[0]:
			what.append(flag[1])
	note(
		(
			(
				"LATE %.1f ms at %.0f m: gpu %.1f, step %.1f (rules %.1f), cpu %.1f,"
				+ " draws %d, triangles %dk, nodes %+d, video %+.1f MB  %s"
			)
			% [
				took,
				car.distance_m,
				gpu,
				_step_ms,
				_rules_ms,
				RenderingServer.viewport_get_measured_render_time_cpu(
					get_viewport().get_viewport_rid()
				),
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0,
				nodes,
				memory,
				", ".join(what)
			]
		)
	)


func _sum_up() -> void:
	if _times.is_empty():
		return
	var total := 0.0
	for took in _times:
		total += took
	var gpu := _gpu.duplicate()
	gpu.sort()
	_times.sort()
	_steps.sort()
	note(
		(
			(
				"%.0f fps, median %.1f ms, slowest 1%% %.1f ms, worst %.1f ms, gpu %.1f ms,"
				+ " step %.1f ms, longest %.1f ms, %.0f m"
			)
			% [
				1000.0 * _times.size() / maxf(total, 0.001),
				_times[_times.size() / 2],
				_times[_times.size() * 99 / 100],
				_times[-1],
				gpu[gpu.size() / 2],
				_steps[_steps.size() / 2] if _steps else 0.0,
				_steps[-1] if _steps else 0.0,
				_last_m
			]
		)
	)
	_times.clear()
	_gpu.clear()
	_steps.clear()
	_file.flush()
