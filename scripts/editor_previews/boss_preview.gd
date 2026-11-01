@tool
extends Node2D

var phase := 1

func _ready() -> void:
    visible = Engine.is_editor_hint()

func _draw() -> void:
    var shell := Color("ffffff") if phase == 1 else Color("e8fbff")
    var energy := Color("ff2bd6") if phase == 1 else Color("00e5ff")
    draw_colored_polygon(PackedVector2Array([
        Vector2(-42.0, -88.0), Vector2(-28.0, -112.0), Vector2(28.0, -112.0),
        Vector2(42.0, -88.0), Vector2(32.0, -18.0), Vector2(18.0, 0.0),
        Vector2(-18.0, 0.0), Vector2(-32.0, -18.0)
    ]), Color("17243a"))
    draw_circle(Vector2(0.0, -104.0), 25.0, Color("0b1224"))
    draw_arc(Vector2(0.0, -104.0), 25.0, 0.0, TAU, 24, shell, 5.0)
    draw_line(Vector2(-18.0, -105.0), Vector2(18.0, -105.0), energy, 6.0)
    draw_circle(Vector2(0.0, -62.0), 17.0, energy)
    draw_arc(Vector2(0.0, -62.0), 25.0, 0.0, TAU, 24, shell, 4.0)
    draw_line(Vector2(-30.0, -72.0), Vector2(-58.0, -46.0), shell, 8.0)
    draw_line(Vector2(30.0, -72.0), Vector2(58.0, -46.0), shell, 8.0)
    draw_line(Vector2(-17.0, -18.0), Vector2(-25.0, 0.0), shell, 9.0)
    draw_line(Vector2(17.0, -18.0), Vector2(25.0, 0.0), shell, 9.0)
    if phase == 2:
        draw_circle(Vector2(0.0, -56.0), 72.0, Color(0.0, 0.9, 1.0, 0.12))
