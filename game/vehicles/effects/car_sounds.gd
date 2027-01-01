class_name CarSounds
extends Node
## What the player hears of the own car: engine, exhaust, gears, tyres, brakes, nitro and wind.
## Every level follows the driving state. Nothing here changes it.

const FALLBACK := preload("res://vehicles/definitions/balanced_sound.tres")
const BUS := &"Effects"

## The levels of the last tick from 0 to 1, by sound. For tests and tuning.
var levels := {
	"engine": 0.0, "exhaust": 0.0, "tyres": 0.0, "brakes": 0.0, "nitro": 0.0, "wind": 0.0
}
var gearbox: Gearbox
## How hard the car has been driven over the last seconds, from 0 for gliding to 1 for
## full throttle, late braking and sliding. A calm drive sounds calmer.
var temper := 0.0
## Bangs of the exhaust still to come, as seconds from now.
var pops := PackedFloat32Array()
var _load := 0.0
## How much the engine stands in front. It steps back while the speed is steady.
var _focus := 1.0
var _last_mps := 0.0
var _boosting := false
var _on: Array[AudioStreamPlayer] = []
var _off: Array[AudioStreamPlayer] = []
var _loops := {}
var _exhaust: AudioStreamPlayer
var _pop := _player(null)
var _pop_force := 0.0
var _gas := 0.0
var _shift := _player(null)
var _ignite := _player(preload("res://vehicles/sounds/driving/nitro_start.wav"))


func _init() -> void:
	for key: String in ["tyres", "brakes", "nitro", "wind"]:
		_loops[key] = _player(load("res://vehicles/sounds/driving/%s.wav" % key))


func _ready() -> void:
	for loop: AudioStreamPlayer in _loops.values():
		_start(loop)


## Take over the voice of a car, or the fallback if it has none. The engine starts at idle.
## A restart with the same car keeps its running loops.
func fit(car: VehicleDefinition) -> void:
	var voice := car.sound if car.sound else FALLBACK
	if gearbox == null or gearbox.voice != voice:
		_build(voice)
	gearbox = Gearbox.new(voice)
	pops.clear()
	temper = 0.0
	_gas = 0.0
	_load = 0.0
	_focus = 1.0
	_last_mps = 0.0
	_boosting = false


func _build(voice: VehicleSound) -> void:
	for loop in _on + _off:
		loop.queue_free()
	if _exhaust:
		_exhaust.queue_free()
	_on.clear()
	_off.clear()
	for index in range(voice.loop_rpm.size()):
		_on.append(_player(voice.on_load[index]))
		_off.append(_player(voice.off_load[index]))
	_exhaust = _player(voice.exhaust)
	for loop in _on + _off + [_exhaust]:
		_start(loop)


func drive(dt: float, car: VehicleController, command: DrivingCommand) -> void:
	var wrecked := car.reset_s > 0.0
	var throttle := 0.0 if wrecked else clampf(command.throttle, 0.0, 1.0)
	gearbox.advance(dt, car.speed_mps, throttle)
	if gearbox.shifted != 0 and not wrecked:
		var voice := gearbox.voice
		_shift.stream = voice.shift_up if gearbox.shifted > 0 else voice.shift_down
		_shift.volume_db = -5.0 if gearbox.shifted > 0 else -8.0
		_shift.pitch_scale = randf_range(0.96, 1.04)
		_shift.play()
	var pace := smoothstep(4.0, 60.0, car.speed_mps)
	var stopping := maxf(command.brake, 0.58 if command.handbrake else 0.0)
	var boost := car.boost and not wrecked
	if boost and not _boosting:
		_ignite.volume_db = lerpf(-7.0, -3.0, pace)
		_ignite.play()
	_boosting = boost
	_ease("tyres", _slip(car, command), dt, 14.0)
	_ease("brakes", 0.0 if wrecked else stopping * smoothstep(1.5, 32.0, car.speed_mps), dt, 12.0)
	_ease("nitro", throttle * lerpf(0.7, 1.0, pace) if boost else 0.0, dt, 9.0)
	_ease("wind", smoothstep(18.0, 85.0, car.speed_mps), dt, 6.0)
	_read_style(dt, car, throttle, stopping, wrecked)
	_engine(dt, car, throttle, wrecked)
	_backfire(dt, throttle, wrecked)
	_apply(car)


## Fade everything while the race is paused or over.
func rest(dt: float) -> void:
	for key: String in levels:
		_ease(key, 0.0, dt, 7.0)
	for index in range(_on.size()):
		_on[index].volume_linear = move_toward(_on[index].volume_linear, 0.0, dt * 2.5)
		_off[index].volume_linear = move_toward(_off[index].volume_linear, 0.0, dt * 2.5)
	_exhaust.volume_linear = minf(_exhaust.volume_linear, levels["exhaust"])
	pops.clear()
	for key: String in _loops:
		_loops[key].volume_linear = minf(_loops[key].volume_linear, levels[key])


## Hard driving builds up within two seconds and is forgotten more slowly.
func _read_style(
	dt: float, car: VehicleController, throttle: float, stopping: float, wrecked: bool
) -> void:
	var effort := maxf(throttle * 0.75, stopping * smoothstep(8.0, 35.0, car.speed_mps))
	effort = maxf(effort, levels["tyres"])
	if car.boost:
		effort = 1.0
	if wrecked:
		effort = 0.0
	temper = lerpf(temper, effort, 1.0 - exp(-dt * (1.2 if effort > temper else 0.35)))


## The tyres speak before they let go, so the ear finds the limit. Hard braking adds to it.
func _slip(car: VehicleController, command: DrivingCommand) -> float:
	if car.reset_s > 0.0:
		return 0.0
	var sliding := command.handbrake or car.drift_amount > VehicleController.DRIFT_FROM
	var turn := smoothstep(0.24, 1.0, absf(car.steer))
	var turning := turn * (0.42 + 0.45 * car.steering_hold + 0.13 * car.drift_amount)
	if sliding:
		turning = maxf(turning, 0.85 + 0.15 * turn)
	turning *= smoothstep(3.0, 19.0, car.speed_mps)
	var braking := 0.4 * command.brake * smoothstep(14.0, 40.0, car.speed_mps)
	return clampf(maxf(smoothstep(0.22, 0.95, turning), braking), 0.0, 1.0)


func _engine(dt: float, car: VehicleController, throttle: float, wrecked: bool) -> void:
	var pull := (car.speed_mps - _last_mps) / dt
	_last_mps = car.speed_mps
	var steady := (
		throttle * smoothstep(35.0, 60.0, car.speed_mps) * smoothstep(4.0, 1.5, absf(pull))
	)
	var forward := 1.0 if gearbox.shift_s > 0.0 else 1.0 - 0.4 * steady
	_focus = lerpf(_focus, forward, 1.0 - exp(-dt * (12.0 if forward > _focus else 0.8)))
	var drive_load := 0.0 if gearbox.shift_s > 0.0 else throttle
	_load = move_toward(_load, drive_load, dt * 9.0)
	var target := 0.12 if wrecked else lerpf(0.45, 1.0, _load) * _focus
	_ease("engine", target, dt, 16.0)
	# The harder the car pulls, the more of the pipe is heard.
	_ease("exhaust", _load * smoothstep(0.5, 11.0, pull), dt, 10.0)
	var rpm := gearbox.rpm
	var body := gearbox.voice.engine_gain * lerpf(0.82, 1.08, temper)
	var shares := _shares(rpm, gearbox.voice.loop_rpm)
	for index in range(_on.size()):
		var pitch := clampf(rpm / gearbox.voice.loop_rpm[index], 0.35, 2.2)
		var gain: float = shares[index] * levels["engine"]
		_on[index].pitch_scale = pitch
		_off[index].pitch_scale = pitch
		_on[index].volume_linear = gain * sqrt(_load) * 0.62 * body
		_off[index].volume_linear = gain * sqrt(1.0 - _load) * 0.62 * body


## Lifting at high engine speed, or changing up under power, sets off a few bangs.
func _backfire(dt: float, throttle: float, wrecked: bool) -> void:
	var share := gearbox.rpm / gearbox.voice.redline_rpm
	var lifted := _gas > 0.6 and throttle < 0.2
	if not wrecked and share > 0.55 and (lifted or (gearbox.shifted > 0 and throttle > 0.6)):
		_pop_force = share if lifted else share * 0.6
		pops.clear()
		var at := randf_range(0.05, 0.10)
		for bang in range(1 + int(share * temper * 4.0) if lifted else 1):
			pops.append(at)
			at += randf_range(0.06, 0.17)
	_gas = throttle
	for index in range(pops.size()):
		pops[index] -= dt
	if not pops.is_empty() and pops[0] <= 0.0:
		pops.remove_at(0)
		_pop.stream = gearbox.voice.pops.pick_random()
		_pop.volume_db = lerpf(-20.0, -6.0, smoothstep(0.3, 1.0, _pop_force)) + randf_range(-3, 0)
		_pop.volume_db += linear_to_db(maxf(gearbox.voice.pop_gain, 0.01))
		_pop.pitch_scale = randf_range(0.9, 1.12)
		_pop.play()


## Equal power between the two loops around the engine speed.
static func _shares(rpm: float, speeds: PackedFloat32Array) -> PackedFloat32Array:
	var shares := PackedFloat32Array()
	shares.resize(speeds.size())
	if rpm <= speeds[0]:
		shares[0] = 1.0
		return shares
	for index in range(1, speeds.size()):
		if rpm <= speeds[index]:
			var way := log(rpm / speeds[index - 1]) / log(speeds[index] / speeds[index - 1])
			shares[index - 1] = cos(way * PI * 0.5)
			shares[index] = sin(way * PI * 0.5)
			return shares
	shares[speeds.size() - 1] = 1.0
	return shares


func _apply(car: VehicleController) -> void:
	var pace := clampf(car.speed_mps / 70.0, 0.0, 1.4)
	var speeds := gearbox.voice.loop_rpm
	_exhaust.volume_linear = (
		levels["exhaust"] * 0.55 * gearbox.voice.exhaust_gain * lerpf(0.7, 1.15, temper)
	)
	_exhaust.pitch_scale = clampf(gearbox.rpm / speeds[speeds.size() / 2], 0.35, 2.2)
	# A heavier car sits lower on its tyres and brakes.
	var weight := sqrt(1440.0 / car.profile.mass_kg)
	_set_loop("tyres", 0.50 * gearbox.voice.tyre_gain, lerpf(0.82, 1.12, pace) * weight)
	_set_loop("brakes", 0.42, lerpf(0.7, 1.15, pace) * weight)
	# The jet climbs as the tank empties, so a boost never stands still.
	var used := 1.0 - car.nitro_s / VehicleController.CAPACITY_S
	_set_loop("nitro", 0.60, 0.88 + 0.38 * used)
	_set_loop("wind", 0.42, lerpf(0.75, 1.3, pace))


func _set_loop(key: String, gain: float, pitch: float) -> void:
	_loops[key].volume_linear = levels[key] * gain
	_loops[key].pitch_scale = pitch


func _ease(key: String, target: float, dt: float, rate: float) -> void:
	levels[key] = lerpf(levels[key], target, 1.0 - exp(-dt * rate))
	if levels[key] < 0.001 and target == 0.0:
		levels[key] = 0.0


func _player(stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = BUS
	add_child(player)
	return player


func _start(loop: AudioStreamPlayer) -> void:
	loop.volume_linear = 0.0
	if is_inside_tree():
		loop.play()
