class_name PlayerMovement2D
extends Node

const BALANCE: PlayerBalance = preload("res://resources/balance/player_balance.tres")

@export var run_speed := BALANCE.run_speed
@export var ground_accel := BALANCE.ground_accel
@export var air_accel := BALANCE.air_accel
@export var ground_friction := 2350.0
@export var brake_friction := 3300.0
@export var slide_entry_speed := 190.0
@export var slide_duration := 0.20
@export var gravity := BALANCE.gravity
@export var max_fall_speed := BALANCE.max_fall_speed
@export var fast_fall_speed := 1080.0

var crouch_speed_factor:=0.45
var owner_body: Player2D
var facing := 1.0
var input_axis := 0.0
var slide_left := 0.0
var was_moving := false

func setup(body: Player2D) -> void:
    owner_body = body

func tick(delta: float, movement_locked := false) -> void:
    if owner_body == null:
        return
    _apply_gravity(delta)
    slide_left = maxf(0.0, slide_left - delta)
    input_axis = 0.0 if movement_locked or not InputContextManager.movement_enabled() else Input.get_axis("move_left", "move_right")
    var on_floor := owner_body.is_on_floor()
    var target_speed := run_speed * owner_body.get_external_speed_factor() * owner_body.movement_speed_multiplier * (0.55 if InputContextManager.context == InputContextManager.Context.ROOM else 1.0)
    if owner_body.crouch!=null and owner_body.crouch.is_crouching: target_speed*=crouch_speed_factor
    if absf(input_axis) > 0.01:
        if on_floor and was_moving and signf(input_axis) != signf(owner_body.velocity.x) and absf(owner_body.velocity.x) >= slide_entry_speed:
            slide_left = slide_duration
        facing = signf(input_axis)
        var accel := ground_accel if on_floor else air_accel
        owner_body.velocity.x = move_toward(owner_body.velocity.x, input_axis * target_speed, accel * delta)
        was_moving = true
    else:
        var friction := brake_friction if slide_left > 0.0 else ground_friction
        if not on_floor:
            friction = air_accel * 0.35
        owner_body.velocity.x = move_toward(owner_body.velocity.x, 0.0, friction * delta)
        if absf(owner_body.velocity.x) < 8.0:
            was_moving = false

func _apply_gravity(delta: float) -> void:
    if owner_body.is_on_floor():
        return
    var fall_cap := fast_fall_speed if Input.is_action_pressed("move_down") and owner_body.velocity.y > 0.0 else max_fall_speed
    owner_body.velocity.y = minf(owner_body.velocity.y + gravity * delta, fall_cap)

func is_braking_slide() -> bool:
    return slide_left > 0.0 and owner_body != null and owner_body.is_on_floor()
