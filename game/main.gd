extends Node
## Opens the selection screen. With `--slice` the game then plays itself from menu to exit.


func _ready() -> void:
	if "--slice" in OS.get_cmdline_user_args():
		get_tree().root.add_child.call_deferred(SliceReplay.new())
	get_tree().change_scene_to_file.call_deferred("res://ui/race_select.tscn")
