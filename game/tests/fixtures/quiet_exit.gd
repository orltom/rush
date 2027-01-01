extends RefCounted
## The tests leave the way the game does. Call it once all checks are done.


static func settle(tree: SceneTree) -> void:
	await QuietExit.settle(tree)
