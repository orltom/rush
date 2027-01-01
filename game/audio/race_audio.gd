class_name RaceAudio
extends Node3D
## Turns the race state into sound. It reads the race and never changes it.

const ECHO_WET := 0.32

var mix := SoundMix.new()
var music := AudioStreamPlayer.new()
var car := CarSounds.new()
var impacts := ImpactSounds.new()
var calls := RaceCalls.new()
var _phase := RaceDirector.Phase.COUNTDOWN


func _init() -> void:
	music.bus = &"Music"
	for part: Node in [music, car, impacts, calls]:
		add_child(part)


func _ready() -> void:
	mix.apply()


## The same piece runs from the menu into the race and is never started again.
func play_music(piece: AudioStream) -> void:
	if piece == null or (music.stream == piece and music.playing):
		return
	music.stream = piece
	music.play()


func start(race: RaceDirector) -> void:
	car.fit(race.player.vehicle.profile)
	impacts.clear()
	calls.reset()
	calls.stop()
	_echo(race)


func before_step(race: RaceDirector) -> void:
	_phase = race.phase
	if _phase == RaceDirector.Phase.COUNTDOWN:
		calls.count(ceili(race.countdown_s))


func after_step(delta: float, race: RaceDirector, command: DrivingCommand) -> void:
	impacts.advance(delta)
	if race.phase != _phase:
		if race.phase == RaceDirector.Phase.RACING:
			calls.go()
		else:
			calls.finish()
	if race.phase == RaceDirector.Phase.FINISHED:
		car.rest(delta)
	else:
		car.drive(delta, race.player.vehicle, command)
	_echo(race)


func hit(vehicle: VehicleController, road: TrackQuery, place: Vector3) -> void:
	# The reset timer is only full in the tick of the crash.
	impacts.hit(vehicle, road, place, vehicle.reset_s == VehicleController.RESET_S)


## The tunnel answers. The echo swells at the portals instead of switching on.
func _echo(race: RaceDirector) -> void:
	var at := race.player.vehicle.distance_m
	var depth := 0.0
	for tunnel in race.road.tunnels:
		var into := smoothstep(tunnel.x - 6.0, tunnel.x + 14.0, at)
		depth = maxf(depth, into * (1.0 - smoothstep(tunnel.y - 14.0, tunnel.y + 6.0, at)))
	var bus := AudioServer.get_bus_index(CarSounds.BUS)
	var reverb := AudioServer.get_bus_effect(bus, 0) as AudioEffectReverb
	reverb.wet = ECHO_WET * depth
	AudioServer.set_bus_effect_enabled(bus, 0, depth > 0.0)
