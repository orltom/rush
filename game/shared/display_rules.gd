class_name DisplayRules
extends RefCounted
## The native resolution every scene has to keep, and what the window shows right now.


static func minimum(size: Vector2i) -> Vector2i:
	return Vector2i(1920, 1200 if size.x * 10 == size.y * 16 else 1080)


## The smallest window for a race, given the current window and its screen.
static func required(window_size: Vector2i, screen: Vector2i) -> Vector2i:
	return minimum(screen).max(minimum(window_size))


static func covers(size: Vector2i, needed: Vector2i) -> bool:
	return size.x >= needed.x and size.y >= needed.y


static func is_fullscreen(window: Window) -> bool:
	return window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
