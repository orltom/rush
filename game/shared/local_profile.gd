class_name LocalProfile
extends RefCounted
## One versioned offline profile. Unknown catalog IDs survive content changes.

const PRESETS := ["LOW", "MEDIUM", "HIGH"]
const VOLUME_STEPS := 10
## How many times each track keeps.
const BOARD_SIZE := 10
const SAMPLES := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X]

var preset := 2
var fullscreen := false
## Draw the 3D view with fewer pixels when the graphics card cannot keep up.
var auto_scale := true
## Volumes in steps from 0 to VOLUME_STEPS.
var music := 7
var effects := 7
var muted := false
var records := {}
## The best times per track, fastest first. Each entry has a name, the car and seconds.
var boards := {}
## The name that was typed last.
var player_name := NameEntry.NOBODY
var saved := true
var _path: String
## The file on disk could not be used. The next save keeps it as a backup.
var _set_aside := false


func _init(path := "user://profile.json") -> void:
	_path = path
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	var data: Variant = null
	if json.parse(FileAccess.get_file_as_string(path)) == OK:
		data = json.data
	if not data is Dictionary or not data.get("version") is float or data.version != 1.0:
		_set_aside = true
		return
	# Each field stands alone: one bad setting must not cost the personal bests.
	if data.get("fullscreen") is bool:
		fullscreen = data.fullscreen
	if data.get("auto_scale") is bool:
		auto_scale = data.auto_scale
	if data.get("preset") is String and PRESETS.has(data.preset):
		preset = PRESETS.find(data.preset)
	music = _volume(data.get("music"), music)
	effects = _volume(data.get("effects"), effects)
	if data.get("muted") is bool:
		muted = data.muted
	if data.get("name") is String and NameEntry.clean(data.name) != "":
		player_name = NameEntry.clean(data.name)
	if data.get("boards") is Dictionary:
		_read_boards(data.boards)
	if not data.get("records") is Dictionary:
		_set_aside = true
		return
	for key: String in data.records:
		var value: Variant = data.records[key]
		if value is float and is_finite(value) and value > 0:
			records[key] = value
	if not data.has("boards"):
		_boards_from_records()


func _read_boards(raw: Dictionary) -> void:
	for track: String in raw:
		if not raw[track] is Array:
			continue
		for entry: Variant in raw[track]:
			if not entry is Dictionary or not entry.get("seconds") is float:
				continue
			var seconds: float = entry.seconds
			if not is_finite(seconds) or seconds <= 0 or not entry.get("car") is String:
				continue
			var who := NameEntry.clean(str(entry.get("name", "")))
			_insert(track, who if who != "" else NameEntry.NOBODY, entry.car, seconds)


## Profiles from before the lists existed know one time per track and car.
func _boards_from_records() -> void:
	for key: String in records:
		_insert(key.get_slice("/", 0), NameEntry.NOBODY, key.get_slice("/", 1), records[key])


## Returns the place in the list, or -1 if the time is not good enough.
func _insert(track: String, who: String, car: String, seconds: float) -> int:
	var board: Array = boards.get_or_add(track, [])
	var place := 0
	while place < board.size() and board[place].seconds <= seconds:
		place += 1
	if place >= BOARD_SIZE:
		return -1
	board.insert(place, {"name": who, "car": car, "seconds": seconds})
	board.resize(mini(board.size(), BOARD_SIZE))
	return place


func _volume(value: Variant, fallback: int) -> int:
	if value is float and value >= 0 and value <= VOLUME_STEPS and value == floorf(value):
		return int(value)
	return fallback


func save() -> void:
	saved = false
	if _set_aside:
		if not _back_up():
			return
		_set_aside = false
	var file := FileAccess.open(_path + ".tmp", FileAccess.WRITE)
	if not file:
		return
	var data := {
		"version": 1,
		"preset": PRESETS[preset],
		"fullscreen": fullscreen,
		"auto_scale": auto_scale,
		"music": music,
		"effects": effects,
		"muted": muted,
		"records": records,
		"boards": boards,
		"name": player_name
	}
	file.store_string(JSON.stringify(data, "", true, true))
	file.flush()
	var error := file.get_error()
	file.close()
	if error == OK:
		saved = DirAccess.rename_absolute(_path + ".tmp", _path) == OK


## Move the unusable file to a free name, so an earlier backup is never replaced.
func _back_up() -> bool:
	if not FileAccess.file_exists(_path):
		return true
	var target := _path + ".bak"
	var number := 1
	while FileAccess.file_exists(target):
		number += 1
		target = "%s.bak%d" % [_path, number]
	return DirAccess.rename_absolute(_path, target) == OK


func best(track: StringName, vehicle: StringName) -> float:
	return records.get("%s/%s" % [track, vehicle], INF)


## Keep a time if it is good enough, under the last name. Returns its place in the list of
## the track, or -1. It is on disk before anybody types a name.
func finish(track: StringName, vehicle: StringName, seconds: float) -> int:
	if seconds <= 0:
		return -1
	var is_best := seconds < best(track, vehicle)
	if is_best:
		records["%s/%s" % [track, vehicle]] = seconds
	var place := _insert(track, player_name, vehicle, seconds)
	if is_best or place >= 0:
		save()
	return place


## The best times of a track, fastest first.
func board(track: StringName) -> Array:
	return boards.get(String(track), [])


## Put a name to an entry of the list and offer it again next time.
func sign_entry(track: StringName, place: int, who: String) -> void:
	board(track)[place].name = who
	player_name = who
	save()


## Set the buses. A step is heard as an even change, so the scale is squared.
func apply_sound() -> void:
	for part: Array in [[&"Music", music], [&"Effects", effects]]:
		var bus := AudioServer.get_bus_index(part[0])
		var share: float = float(part[1]) / VOLUME_STEPS
		AudioServer.set_bus_volume_linear(bus, share * share)
		AudioServer.set_bus_mute(bus, part[1] == 0)
	AudioServer.set_bus_mute(0, muted)


## Apply the graphics preset. The window mode belongs to the player and stays as it is.
func apply_quality(window: Window) -> void:
	window.min_size = DisplayRules.required(
		window.size, DisplayServer.screen_get_size(window.current_screen)
	)
	window.scaling_3d_scale = 1.0
	window.msaa_3d = SAMPLES[preset]


## Switch between fullscreen and a window, starting from what the window shows now.
func toggle_fullscreen(window: Window) -> void:
	fullscreen = not DisplayRules.is_fullscreen(window)
	window.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
