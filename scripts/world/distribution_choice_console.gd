class_name DistributionChoiceConsole
extends Area2D

signal chosen(decision: String)

@export var decision := "restore"
@export var display_text := "ВОССТАНОВИТЬ"
@export var hold_time := 1.0

var player_inside := false
var progress := 0.0
var disabled := false

func _ready() -> void:
    add_to_group("focus_revealable")
    add_to_group("distribution_console")
    if get_node_or_null("CollisionShape2D") == null:
        var collider := CollisionShape2D.new()
        var shape := RectangleShape2D.new()
        shape.size = Vector2(105.0, 95.0)
        collider.shape = shape
        add_child(collider)
    body_entered.connect(_on_body_entered)
    body_exited.connect(_on_body_exited)
    queue_redraw()

func _process(delta: float) -> void:
    if disabled:
        return
    var interacting := player_inside and InputContextManager.gameplay_enabled() and InputContextManager.interaction_available() and (Input.is_action_pressed("interact") or Input.is_action_pressed("neon"))
    if interacting:
        progress = minf(hold_time, progress + delta)
    else:
        progress = maxf(0.0, progress - delta * 1.8)
    if progress >= hold_time:
        disabled = true
        chosen.emit(decision)
    queue_redraw()

func set_disabled(value: bool) -> void:
    disabled = value
    monitoring = not value
    queue_redraw()

func _on_body_entered(body: Node2D) -> void:
    if body.is_in_group("player"):
        player_inside = true

func _on_body_exited(body: Node2D) -> void:
    if body.is_in_group("player"):
        player_inside = false

func _draw() -> void:
    var color := _decision_color()
    draw_rect(Rect2(-48.0, -42.0, 96.0, 84.0), Color("0e1830"))
    draw_rect(Rect2(-48.0, -42.0, 96.0, 84.0), color, false, 3.0)
    draw_string(ThemeDB.fallback_font, Vector2(-42.0, 4.0), display_text, HORIZONTAL_ALIGNMENT_CENTER, 84.0, 12, color)
    if player_inside and not disabled:
        draw_arc(Vector2.ZERO, 56.0, -PI * 0.5, -PI * 0.5 + TAU * (progress / hold_time), 28, color, 5.0)

func _decision_color() -> Color:
    match decision:
        "restore":
            return Color("f6f8ff")
        "shutdown":
            return Color("536079")
        "lum":
            return Color("7cff6b")
        _:
            return Color("00e5ff")
