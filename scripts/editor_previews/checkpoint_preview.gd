@tool
extends Node2D

var activated := false

func _ready() -> void:
    visible = Engine.is_editor_hint()

func _draw() -> void:
    var color := Color("7cff6b") if activated else Color("00e5ff")
    draw_line(Vector2(0.0, -54.0), Vector2(0.0, 36.0), color, 5.0)
    draw_circle(Vector2(0.0, -54.0), 12.0, color)
