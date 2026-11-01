@tool
extends Node2D

var open := false
var powered := true
var size := Vector2(46, 180)

func _ready() -> void:
    visible = Engine.is_editor_hint()

func _draw() -> void:
    if open:
        draw_line(Vector2(-size.x * 0.5, -size.y * 0.5), Vector2(-size.x * 0.5, size.y * 0.5), Color("7cff6b"), 6.0)
        draw_line(Vector2(size.x * 0.5, -size.y * 0.5), Vector2(size.x * 0.5, size.y * 0.5), Color("7cff6b"), 6.0)
        draw_line(Vector2(-size.x * 0.5, -size.y * 0.5), Vector2(size.x * 0.5, -size.y * 0.5), Color("00e5ff"), 5.0)
    else:
        draw_rect(Rect2(-size * 0.5, size), Color("15213a"))
        draw_rect(Rect2(-size * 0.5, size), Color("ff2bd6") if powered else Color("536079"), false, 4.0)
        for offset_y in range(-int(size.y * 0.4), int(size.y * 0.4), 22):
            draw_line(Vector2(-size.x * 0.35, float(offset_y)), Vector2(size.x * 0.35, float(offset_y)), Color(0.0, 0.9, 1.0, 0.45), 2.0)
