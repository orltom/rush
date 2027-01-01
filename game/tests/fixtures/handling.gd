extends CourseView


func _init() -> void:
	road = TestCourse.new()


func build(finish_line := true) -> void:
	add_child(route)
	route.build(road, true, finish_line)
