class_name PassingEngine
extends AudioStreamPlayer3D
## The engine of another car, heard from where it drives. One loop is enough at a distance.

var gearbox: Gearbox


func fit(car: VehicleDefinition) -> void:
	var voice := car.sound if car.sound else CarSounds.FALLBACK
	gearbox = Gearbox.new(voice)
	var middle := voice.loop_rpm.size() / 2
	bus = CarSounds.BUS
	unit_size = 5.0
	max_distance = 70.0
	volume_db = -60.0
	doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	if stream != voice.on_load[middle]:
		stream = voice.on_load[middle]
		play()


func follow(dt: float, car: VehicleController) -> void:
	gearbox.advance(dt, car.speed_mps, 1.0 if car.reset_s == 0.0 else 0.0)
	var voice := gearbox.voice
	pitch_scale = clampf(gearbox.rpm / voice.loop_rpm[voice.loop_rpm.size() / 2], 0.35, 2.2)
	var target := 0.0 if car.reset_s > 0.0 or car.speed_mps < 0.5 else 0.5
	volume_linear = move_toward(volume_linear, target, dt * 2.0)


func rest(dt: float) -> void:
	volume_linear = move_toward(volume_linear, 0.0, dt * 1.5)
