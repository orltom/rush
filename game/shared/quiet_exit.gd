class_name QuietExit
extends RefCounted
## Stopped sounds fade out on the audio thread. Give it a moment before the engine quits,
## otherwise the engine reports them as leaked.


static func settle(tree: SceneTree) -> void:
	for scene in tree.root.get_children():
		scene.queue_free()
	for wait in range(15):
		OS.delay_msec(20)
		await tree.process_frame
