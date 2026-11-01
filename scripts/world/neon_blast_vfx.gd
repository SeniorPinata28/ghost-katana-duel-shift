class_name NeonBlastVFX
extends Node2D

var duration := 0.46
var radius := 150.0
var age := 0.0

func _ready() -> void:
    z_index = 8
    queue_redraw()

func _process(delta: float) -> void:
    age += delta
    if age >= duration:
        queue_free()
        return
    queue_redraw()

func _draw() -> void:
    var progress := clampf(age / duration, 0.0, 1.0)
    var eased := 1.0 - pow(1.0 - progress, 3.0)
    var current_radius := lerpf(12.0, radius, eased)
    var fade := 1.0 - progress
    draw_circle(Vector2.ZERO, lerpf(34.0, 5.0, progress), Color(0.75, 1.0, 1.0, 0.34 * fade))
    draw_arc(Vector2.ZERO, current_radius, 0.0, TAU, 64, Color(0.0, 0.95, 1.0, 0.92 * fade), lerpf(10.0, 2.0, progress))
    draw_arc(Vector2.ZERO, current_radius * 0.72, 0.0, TAU, 48, Color(1.0, 0.12, 0.72, 0.66 * fade), lerpf(7.0, 1.0, progress))
    for index in range(12):
        var angle := TAU * float(index) / 12.0 + 0.18
        var direction := Vector2.from_angle(angle)
        var inner := current_radius * 0.55
        var outer := current_radius * (0.76 + float(index % 3) * 0.08)
        draw_line(direction * inner, direction * outer, Color(0.55, 0.96, 1.0, 0.75 * fade), 3.0)
