class_name BestBoard
extends GridContainer
## The best times of a track: place, name, time and car. One line can be open for typing.

const PAPER := Color("f1f3f6")
const SIGNAL := Color("ffc21a")
const STEEL := Color("9aa3ad")
const COLUMNS := 4

var font_size := 26
var _font: Font


func _init(lettering: Font = null, size_px := 26) -> void:
	_font = lettering
	font_size = size_px
	columns = COLUMNS
	add_theme_constant_override("h_separation", 34)
	add_theme_constant_override("v_separation", 2)


## Show the first `lines` entries. `own` is marked, and shown last if it is further down.
func show_times(entries: Array, lines: int, own := -1, typing := false) -> void:
	var shown: Array[int] = []
	for index in range(mini(lines, entries.size())):
		shown.append(index)
	if own >= shown.size() and own < entries.size():
		shown[-1] = own
	while get_child_count() < shown.size() * COLUMNS:
		_add_cell(get_child_count() % COLUMNS)
	for cell in range(get_child_count()):
		var label: Label = get_child(cell)
		var line := cell / COLUMNS
		label.visible = line < shown.size()
		if not label.visible:
			continue
		var entry: Dictionary = entries[shown[line]]
		var is_own := shown[line] == own
		match cell % COLUMNS:
			0:
				label.text = "%d" % (shown[line] + 1)
			1:
				var cursor := "_" if is_own and typing else ""
				label.text = String(entry.name) + cursor
			2:
				label.text = RaceTime.text(entry.seconds)
			3:
				label.text = String(entry.car).to_upper()
		var plain := STEEL if cell % COLUMNS in [0, 3] else PAPER
		label.add_theme_color_override("font_color", SIGNAL if is_own else plain)


func _add_cell(column: int) -> void:
	var label := Label.new()
	if _font:
		label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", font_size)
	# Fixed widths, so nothing moves while a name is typed.
	label.custom_minimum_size.x = font_size * [1.0, 9.6, 4.6, 5.0][column]
	if column == 2:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(label)
