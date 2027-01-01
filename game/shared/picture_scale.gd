class_name PictureScale
extends Node
## Keeps the race fluent on large screens. When the graphics card needs almost the whole
## time of a frame, the 3D view is drawn with fewer pixels, but never with fewer than the
## native minimum of 1080 lines. Lettering always stays at full resolution.

signal changed(scale: float)

# Share of the frame time the card should need, and from where on the scale goes down.
const AIM := 0.72
const TIGHT := 0.84
# Below this share there is room for a sharper picture, but only between two races: each
# change costs a moment.
const ROOM := 0.60
const LOWEST := 0.5
const STEP := 0.05
const SAMPLE_FRAMES := 45
const SETTLE_FRAMES := 20

## The scale that held in the last race. The next one starts with it.
static var kept := 1.0

var budget_ms := 1000.0 / 60.0
var _times := PackedFloat32Array()
var _settle := SETTLE_FRAMES
var _worst_ms := 0.0


## The smallest scale that still draws the native minimum.
static func floor_for(size: Vector2i) -> float:
	var least := DisplayRules.minimum(size)
	var share := maxf(float(least.x) / size.x, float(least.y) / size.y)
	return clampf(share, LOWEST, 1.0)


## The scale to use after the card took this long, or the same one if that is fine.
static func next(scale: float, took_ms: float, limit_ms: float, lowest: float) -> float:
	if took_ms <= limit_ms * TIGHT:
		return scale
	# The time goes with the number of pixels, so with the square of the scale.
	var wanted := scale * sqrt(limit_ms * AIM / took_ms)
	return maxf(lowest, floorf(wanted / STEP) * STEP)


func _ready() -> void:
	process_priority = 100
	var window := get_window()
	var rate := DisplayServer.screen_get_refresh_rate(window.current_screen)
	if rate > 0.0:
		# A faster screen is welcome, but the game does not blur the picture for it.
		budget_ms = 1000.0 / minf(rate, 60.0)
	RenderingServer.viewport_set_measure_render_time(window.get_viewport_rid(), true)
	window.size_changed.connect(_fit, CONNECT_DEFERRED)
	_fit()


func _process(_delta: float) -> void:
	if _settle > 0:
		_settle -= 1
		return
	var view := get_viewport().get_viewport_rid()
	_times.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
	if _times.size() >= SAMPLE_FRAMES:
		_times.sort()
		judge(_times[_times.size() / 2])
		_times.clear()


## Take the usual time of the card and change the scale if it has to be.
func judge(took_ms: float) -> void:
	_worst_ms = maxf(_worst_ms, took_ms)
	var window := get_window()
	_set_scale(next(window.scaling_3d_scale, took_ms, budget_ms, floor_for(window.size)))


## Before a race: sharper again if the last one left room.
func start_race() -> void:
	if _worst_ms > 0.0 and _worst_ms < budget_ms * ROOM:
		_set_scale(minf(1.0, get_window().scaling_3d_scale + STEP * 2.0))
	_worst_ms = 0.0


func _fit() -> void:
	var window := get_window()
	_set_scale(clampf(kept, floor_for(window.size), 1.0))


func _set_scale(scale: float) -> void:
	var window := get_window()
	kept = scale
	if is_equal_approx(window.scaling_3d_scale, scale):
		return
	window.scaling_3d_scale = scale
	_settle = SETTLE_FRAMES
	_times.clear()
	_worst_ms = 0.0
	changed.emit(scale)


func _exit_tree() -> void:
	get_window().scaling_3d_scale = 1.0
