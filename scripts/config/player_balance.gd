class_name PlayerBalance
extends Resource

@export_group("Movement")
@export var run_speed := 270.0
@export var ground_accel := 2100.0
@export var air_accel := 900.0
@export var gravity := 1850.0
@export var max_fall_speed := 820.0

@export_group("Jump")
@export var jump_velocity := -575.0
@export var double_jump_velocity := -535.0
@export var triple_jump_velocity := -505.0
@export var wall_jump_x := 390.0

@export_group("Abilities")
@export var flight_duration := 10.0
@export var flight_speed := 360.0
@export var dash_speed := 720.0
@export var dash_cooldown := 0.70
