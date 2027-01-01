class_name TrackCatalog
extends RefCounted

# Loaded when a catalog is made: a preload here would pull the data in while the
# definition script that it depends on is still being compiled.
const SOURCES: Array[String] = [
	"res://tracks/pacific_coast/pacific_coast.tres",
	"res://tracks/pacific_coast/pacific_highway.tres",
	"res://tracks/alpine_pass/alpine_pass.tres",
	"res://tracks/red_canyon/red_canyon.tres",
]

var _tracks: Dictionary[StringName, TrackDefinition] = {}


func _init() -> void:
	for path in SOURCES:
		var track := load(path) as TrackDefinition
		if not register(track):
			push_error("%s: %s" % [path, track.validation_error() if track else "no track"])


func register(track: TrackDefinition) -> bool:
	if track == null or not track.validation_error().is_empty() or _tracks.has(track.id):
		return false
	_tracks[track.id] = track
	return true


func find(id: StringName) -> TrackDefinition:
	return _tracks.get(id)


## The tracks a player can choose.
func offered() -> Array[TrackDefinition]:
	return all().filter(func(track: TrackDefinition) -> bool: return not track.for_tests)


## Every track, in the order it was registered.
func all() -> Array[TrackDefinition]:
	var tracks: Array[TrackDefinition] = []
	tracks.assign(_tracks.values())
	return tracks
