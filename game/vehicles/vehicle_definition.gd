class_name VehicleDefinition
extends Resource

@export var mass_kg := 1440.0
@export var power_w := 306000.0
@export var launch_n := 13750.0
@export var brake_n := 16400.0
@export var grip := 1.24
@export var response_s := 0.19
@export var steer_limit := 0.23
@export var tail_slide := 1.0
@export var ride_stiffness := 1.0
## A car without a voice of its own borrows one, see CarSounds.
@export var sound: VehicleSound
