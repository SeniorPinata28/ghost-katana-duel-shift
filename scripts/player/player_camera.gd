class_name PlayerCamera
extends Camera2D

@export var look_ahead := 115.0
@export var vertical_look := 70.0
@export var speed_zoom_threshold := 500.0
@export var parkour_zoom := 1.45
@export var sprint_zoom := 1.30

var player: Player2D
var shake_left := 0.0
var shake_duration := 0.0
var shake_strength := 0.0
var shake_seed := 0

func setup(value: Player2D) -> void:
    player = value

func add_impact_shake(strength: float = 5.0, duration: float = 0.10) -> void:
    shake_strength = maxf(shake_strength, strength)
    shake_duration = maxf(duration, 0.001)
    shake_left = maxf(shake_left, duration)
    shake_seed += 1

func _process(delta: float) -> void:
    if player == null:
        return
    var target_x := player.movement.facing * look_ahead
    var target_y := -70.0
    if not player.is_on_floor():
        target_y += clampf(player.velocity.y * 0.10, -vertical_look, vertical_look)
    var base_position := position.lerp(Vector2(target_x, target_y), clampf(delta * 5.5, 0.0, 1.0))
    if shake_left > 0.0:
        shake_left = maxf(0.0, shake_left - delta)
        var fade := shake_left / shake_duration
        var time_key := float(Time.get_ticks_msec() + shake_seed * 31) * 0.08
        var shake_offset := Vector2(sin(time_key * 1.7), cos(time_key * 2.3)) * shake_strength * fade
        position = base_position + shake_offset
    else:
        shake_strength = 0.0
        position = base_position
    var speed_ratio := clampf(absf(player.velocity.x) / speed_zoom_threshold, 0.0, 1.0)
    var target_zoom := Vector2.ONE * lerpf(parkour_zoom, sprint_zoom, speed_ratio)
    zoom = zoom.lerp(target_zoom, clampf(delta * 3.5, 0.0, 1.0))
