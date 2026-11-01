class_name RooftopTerminal
extends Area2D

signal activated(active: bool)

var player_inside := false
var active := false

func _ready() -> void:
    add_to_group("focus_revealable")
    body_entered.connect(_on_body_entered)
    body_exited.connect(_on_body_exited)
    queue_redraw()

func _process(_delta: float) -> void:
    if player_inside and InputContextManager.gameplay_enabled() and Input.is_action_just_pressed("interact") and InputContextManager.consume_interaction():
        active = not active
        activated.emit(active)
        queue_redraw()

func _on_body_entered(body: Node2D) -> void:
    if body.is_in_group("player"):
        player_inside = true
        queue_redraw()

func _on_body_exited(body: Node2D) -> void:
    if body.is_in_group("player"):
        player_inside = false
        queue_redraw()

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
