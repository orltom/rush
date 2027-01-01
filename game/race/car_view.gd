class_name CarView
extends Node3D
## One car in the picture: its body, springs, wheels and, for a rival, its engine.

var engine: PassingEngine
var _spring := Suspension.new()
var _wheels: ShaderMaterial


func wear(definition: VehicleDefinition, look := {}) -> void:
	_wheels = SportsCar.dress(self, definition, look)
	_spring.rest()


func wear_everyday(index: int) -> void:
	_wheels = EverydayCar.build(self, index)


func give_engine(definition: VehicleDefinition) -> void:
	if engine == null:
		engine = PassingEngine.new()
		add_child(engine)
	engine.fit(definition)


func follow(delta: float, car: VehicleController, road: TrackQuery, lighting: Dictionary) -> void:
	_spring.advance(delta, car, road.curvature(car.distance_m))
	if car.hit_mps > 0.0:
		_spring.hit(car.hit_mps, car.hit_at, car.yaw)
	var pose := road.pose(car.distance_m, car.offset_m)
	transform = pose.rotated_local(Vector3.UP, -car.yaw) * _spring.body()
	_spring.set_wheels(self, -car.steer * car.profile.steer_limit)
	_wheels.set_shader_parameter("travel", car.distance_m)
	_wheels.set_shader_parameter("pace", car.speed_mps)
	var paint := ($Body as MeshInstance3D).material_override as ShaderMaterial
	for key: String in lighting:
		paint.set_shader_parameter(key, lighting[key])
	paint.set_shader_parameter("station", car.distance_m)
	paint.set_shader_parameter("lateral", car.offset_m)
