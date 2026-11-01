@tool
extends Node2D

var active := false
var player_inside := false

func _ready() -> void:
    visible = Engine.is_editor_hint()

func _draw() -> void:
    var color := Color("7cff6b") if active else Color("00e5ff")
    draw_circle(Vector2.ZERO, 19.0, Color(color.r, color.g, color.b, 0.18))
    draw_arc(Vector2.ZERO, 18.0, 0.0, TAU, 24, color, 3.0)
    if player_inside:
        draw_string(
            ThemeDB.fallback_font,
            Vector2(-75.0, -58.0),
            "E — ТЕРМИНАЛ",
            HORIZONTAL_ALIGNMENT_CENTER,
            150.0,
            15,
            color
        )
