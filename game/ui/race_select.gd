extends Node
## Choose a car and a track with the keyboard, then start the shared race scene with
## that choice. The options come from the catalogs, so new content needs no change here.

signal race_started(race: Node)

const RACE_SCENE := preload("res://race/coastal_race.tscn")
# Rendered from the game itself: two cars trading paint on the Pacific Coast.
const TICK := preload("res://vehicles/sounds/balanced/shift_up.wav")
const TITLE := preload("res://ui/title.jpg")
const PAPER := Color("f1f3f6")
const SIGNAL := Color("ffc21a")
const STEEL := Color("9aa3ad")
const INK := Color("0a0c10")
const ROWS: Array[String] = ["VEHICLE", "TRACK"]
const SOUND_ROWS: Array[String] = ["MUSIC", "EFFECTS"]
const WIDTH := 720.0

## The content on offer. Replace both before the scene enters the tree to offer other
## content, as the tests do with their fixtures.
var vehicles: Array[VehicleDefinition] = VehicleCatalog.new().all()
var tracks: Array[TrackDefinition] = TrackCatalog.new().offered()
## The input adapter the race drives with.
var read_controls: Callable = KeyboardInput.read
## Which row has the focus, and the option chosen in each row.
var focus := 0
var choice: Array[int] = [0, 0]
## The running race, or null while the selection is shown.
var race: Node

var profile: LocalProfile
var _start: Label
var _settings: Label
## The soundtrack of the chosen track. It lives here, so it runs on from the menu into the
## race and loops until the player picks another landscape.
var _music: AudioStreamPlayer
var _tick: AudioStreamPlayer
## The volume steps on screen, one row per kind.
var _steps: Array[Array] = []
var _screen: CanvasLayer
var _bars: Array[ColorRect] = []
var _names: Array[Label] = []
var _facts: Array[Label] = []
var _counts: Array[Label] = []
var _swatch: ColorRect
var _preview: TextureRect
var _column: VBoxContainer
var _board: BestBoard
var _board_title: Label


func _ready() -> void:
	if profile == null:
		profile = LocalProfile.new()
	# A window that is already fullscreen, for example through --fullscreen, stays so.
	if profile.fullscreen and not DisplayRules.is_fullscreen(get_window()):
		get_window().mode = Window.MODE_FULLSCREEN
	profile.apply_quality(get_window())
	profile.apply_sound()
	get_tree().auto_accept_quit = false
	_start_sound()
	_screen = CanvasLayer.new()
	add_child(_screen)
	var picture := TextureRect.new()
	picture.texture = TITLE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(picture)
	# The picture stays bright in the middle. Lettering sits on the darkened edges.
	var shade := TextureRect.new()
	shade.texture = _shade()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(shade)
	var frame := MarginContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "top", "right", "bottom"]:
		frame.add_theme_constant_override("margin_" + side, 56)
	_screen.add_child(frame)
	var title := _label("PACIFIC RUSH", 92, PAPER)
	title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	title.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	frame.add_child(title)
	frame.add_child(_best_times())
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_SHRINK_END
	column.size_flags_vertical = Control.SIZE_SHRINK_END
	column.add_theme_constant_override("separation", 30)
	frame.add_child(column)
	_column = column
	for row in range(ROWS.size()):
		column.add_child(_row(row))
	for row in SOUND_ROWS:
		column.add_child(_volume_row(row))
	_settings = _label("", 23, PAPER)
	_settings.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(_inset(_settings))
	_start = _label("ENTER   START RACE", 40, SIGNAL)
	_start.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(_inset(_start))
	var help := _label("UP / DOWN  ROW     LEFT / RIGHT  CHANGE     ESC  QUIT", 20, STEEL)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_inset(help))
	get_viewport().size_changed.connect(_fit)
	# The window mode may change outside the game, and its label follows.
	get_viewport().size_changed.connect(_refresh)
	_fit()
	_refresh()


## The list of the chosen track, below the title.
func _best_times() -> Control:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.size_flags_vertical = Control.SIZE_SHRINK_END
	box.add_theme_constant_override("separation", 10)
	_board_title = _label("BEST TIMES", 22, STEEL)
	_board_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(_board_title)
	_board = BestBoard.new(_board_title.get_theme_font("font"), 25)
	box.add_child(_board)
	return box


func _can_race() -> bool:
	return (
		DisplayServer.get_name() == "headless" or start_hint(_window_size(), _screen_size()) == ""
	)


## What stops the race from starting in this window, or nothing if it can start.
static func start_hint(size: Vector2i, screen: Vector2i) -> String:
	if not DisplayRules.covers(screen, DisplayRules.minimum(screen)):
		return "NEED 1920 × 1080  /  1200 (16:10)"
	if not DisplayRules.covers(size, DisplayRules.required(size, screen)):
		return "F11   FULLSCREEN TO START"
	return ""


func _window_size() -> Vector2i:
	return get_window().size


func _screen_size() -> Vector2i:
	return DisplayServer.screen_get_size(get_window().current_screen)


## Keep the rows inside a window that is narrower than the layout.
func _fit() -> void:
	_start.text = (
		"ENTER   START RACE" if _can_race() else start_hint(_window_size(), _screen_size())
	)
	_column.custom_minimum_size.x = minf(WIDTH, get_viewport().get_visible_rect().size.x - 112.0)


## Line a label up with the text of the rows, to the right of their focus bar.
func _inset(label: Label) -> MarginContainer:
	var box := MarginContainer.new()
	box.add_theme_constant_override("margin_left", 26)
	box.add_child(label)
	return box


## Dark towards the top and the bottom, clear in between.
func _shade() -> GradientTexture2D:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 0.55, 1.0])
	ramp.colors = PackedColorArray(
		[Color(INK, 0.72), Color(INK, 0.12), Color(INK, 0.3), Color(INK, 0.9)]
	)
	var shade := GradientTexture2D.new()
	shade.gradient = ramp
	shade.fill_from = Vector2(0.5, 0.0)
	shade.fill_to = Vector2(0.5, 1.0)
	return shade


## One plain row: a thin bar that lights up with the focus, a small caption with the
## position in the list, the chosen option and one line of facts.
func _row(row: int) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 20)
	var bar := ColorRect.new()
	bar.color = SIGNAL
	bar.custom_minimum_size = Vector2(6, 0)
	line.add_child(bar)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation", 2)
	line.add_child(lines)
	var head := HBoxContainer.new()
	lines.add_child(head)
	var caption := _label(ROWS[row], 20, STEEL)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(caption)
	var count := _label("", 20, STEEL)
	head.add_child(count)
	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 18)
	lines.add_child(middle)
	var title := _label("", 58, PAPER)
	middle.add_child(title)
	if row == 0:
		_swatch = ColorRect.new()
		_swatch.custom_minimum_size = Vector2(44, 12)
		_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		middle.add_child(_swatch)
		_preview = TextureRect.new()
		_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_preview.custom_minimum_size = Vector2(150, 65)
		_preview.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		middle.add_child(_preview)
	var facts := _label("", 22, PAPER)
	facts.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	facts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(facts)
	_bars.append(bar)
	_names.append(title)
	_facts.append(facts)
	_counts.append(count)
	return line


## A slim row for a volume: the focus bar, its name and ten steps.
func _volume_row(caption: String) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 20)
	var bar := ColorRect.new()
	bar.color = SIGNAL
	bar.custom_minimum_size = Vector2(6, 0)
	line.add_child(bar)
	_bars.append(bar)
	var name_label := _label(caption, 22, STEEL)
	name_label.custom_minimum_size.x = 130.0
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	line.add_child(name_label)
	var steps := HBoxContainer.new()
	steps.add_theme_constant_override("separation", 7)
	line.add_child(steps)
	var row: Array[ColorRect] = []
	for step in range(LocalProfile.VOLUME_STEPS):
		var mark := ColorRect.new()
		mark.custom_minimum_size = Vector2(24, 12)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		steps.add_child(mark)
		row.append(mark)
	_steps.append(row)
	return line


func _start_sound() -> void:
	_music = AudioStreamPlayer.new()
	_music.bus = &"Music"
	_tick = AudioStreamPlayer.new()
	_tick.stream = TICK
	_tick.bus = &"Effects"
	_tick.volume_db = -6.0
	add_child(_music)
	add_child(_tick)


## Each landscape brings its own music. The same piece is never started again.
func _play_music() -> void:
	var piece := tracks[choice[1]].music
	if piece and _music.stream != piece:
		_music.stream = piece
		_music.play()


func _label(text: String, size: int, color: Color) -> Label:
	var lettering := FontVariation.new()
	lettering.base_font = ThemeDB.fallback_font
	lettering.variation_embolden = 0.2
	lettering.spacing_glyph = 2
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", lettering)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_N:
		profile.muted = not profile.muted
		profile.apply_sound()
		profile.save()
		_refresh()
		return
	if race:
		# The race has the keyboard. Only the way back belongs to this screen.
		if key.keycode == KEY_M and (race.paused or race.finished):
			back_to_selection()
		return
	match key.keycode:
		KEY_G, KEY_F11:
			if key.keycode == KEY_G:
				profile.preset = (profile.preset + 1) % LocalProfile.PRESETS.size()
			else:
				profile.toggle_fullscreen(get_window())
			profile.apply_quality(get_window())
			profile.save()
		KEY_R:
			profile.auto_scale = not profile.auto_scale
			profile.save()
		KEY_UP, KEY_W:
			focus = posmod(focus - 1, ROWS.size() + SOUND_ROWS.size())
		KEY_DOWN, KEY_S:
			focus = posmod(focus + 1, ROWS.size() + SOUND_ROWS.size())
		KEY_LEFT, KEY_A:
			_change(-1)
		KEY_RIGHT, KEY_D:
			_change(1)
		KEY_ENTER, KEY_KP_ENTER:
			start_race()
			get_viewport().set_input_as_handled()
		KEY_ESCAPE:
			QuietExit.leave(get_tree())
	_refresh()


func _change(step: int) -> void:
	if focus >= ROWS.size():
		_change_volume(focus - ROWS.size(), step)
		return
	var options := vehicles.size() if focus == 0 else tracks.size()
	choice[focus] = posmod(choice[focus] + step, options)


## Turn a volume up or down. The effects answer with a sample, the music plays anyway.
func _change_volume(row: int, step: int) -> void:
	if row == 0:
		profile.music = clampi(profile.music + step, 0, LocalProfile.VOLUME_STEPS)
	else:
		profile.effects = clampi(profile.effects + step, 0, LocalProfile.VOLUME_STEPS)
	profile.apply_sound()
	profile.save()
	if row == 1:
		_tick.play()


## Hand the chosen track and car to the race scene and show it in place of this screen.
func start_race() -> bool:
	if not _can_race():
		return false
	var scene := RACE_SCENE.instantiate()
	if not scene.configure(tracks[choice[1]], vehicles, choice[0]):
		scene.free()
		return false
	scene.menu_key = true
	scene.menu_requested.connect(back_to_selection, CONNECT_DEFERRED)
	scene.profile = profile
	scene.read_controls = read_controls
	race = scene
	_screen.visible = false
	add_child(scene)
	race_started.emit(scene)
	return true


## Closing the window leaves as orderly as the Q key.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		QuietExit.leave(get_tree())


func back_to_selection() -> void:
	if race == null:
		return
	# The player may have changed cars with the number keys during the race.
	choice[0] = race.selected
	remove_child(race)
	race.queue_free()
	race = null
	_screen.visible = true
	_refresh()


func _refresh() -> void:
	var vehicle := vehicles[choice[0]]
	var track := tracks[choice[1]]
	_play_music()
	var best := profile.best(track.id, vehicle.id)
	var times := profile.board(track.id)
	_board_title.visible = not times.is_empty()
	_board.show_times(times, 5)
	var mode := "FULLSCREEN" if DisplayRules.is_fullscreen(get_window()) else "WINDOWED"
	var record := "BEST   —" if is_inf(best) else "BEST   " + RaceTime.text(best)
	_settings.text = (
		"G   GRAPHICS   %s       R   RESOLUTION   %s       F11   %s       N   SOUND %s\n%s"
		% [
			LocalProfile.PRESETS[profile.preset],
			"AUTO" if profile.auto_scale else "FULL",
			mode,
			"OFF" if profile.muted else "ON",
			record
		]
	)
	if not profile.saved:
		_settings.text += "     SAVE FAILED"
	_names[0].text = vehicle.display_name.to_upper()
	_swatch.color = vehicle.paint
	_preview.texture = vehicle.preview
	_preview.visible = vehicle.preview != null
	_facts[0].text = (
		"POWER  %d KW     MASS  %d KG     GRIP  %.2f"
		% [roundi(vehicle.power_w / 1000.0), roundi(vehicle.mass_kg), vehicle.grip]
	)
	_names[1].text = track.title().to_upper()
	var length := "%d M" % track.length_m
	if track.length_m >= 2000:
		length = "%.1f KM" % (track.length_m / 1000.0)
	_facts[1].text = "LENGTH  %s     LANES  %d" % [length, track.lane_count]
	var sizes: Array[int] = [vehicles.size(), tracks.size()]
	for row in range(ROWS.size()):
		var more := sizes[row] > 1
		_counts[row].text = (
			"%s %d / %d %s"
			% ["<" if more else " ", choice[row] + 1, sizes[row], ">" if more else " "]
		)
		_bars[row].modulate.a = 1.0 if row == focus else 0.0
		_names[row].add_theme_color_override("font_color", SIGNAL if row == focus else PAPER)
	for row in range(SOUND_ROWS.size()):
		_bars[ROWS.size() + row].modulate.a = 1.0 if focus == ROWS.size() + row else 0.0
		var volume := profile.music if row == 0 else profile.effects
		for step in range(LocalProfile.VOLUME_STEPS):
			var lit := PAPER if not profile.muted else STEEL
			_steps[row][step].color = lit if step < volume else Color(PAPER, 0.18)
