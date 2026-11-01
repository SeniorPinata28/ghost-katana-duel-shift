class_name CheckpointArea
extends Area2D

@export var checkpoint_id := "checkpoint"
@export var spawn_offset := Vector2(0.0, 0.0)
var activated := false

func _ready() -> void:
    body_entered.connect(_on_body_entered)
    queue_redraw()

func _on_body_entered(body: Node2D) -> void:
    if activated or not body.is_in_group("player"):
        return
    activated = true
    GameManager.set_checkpoint(global_position + spawn_offset)
    queue_redraw()

func _draw() -> void:
    var color := Color("7cff6b") if activated else Color("00e5ff")
    draw_line(Vector2(0.0, -54.0), Vector2(0.0, 36.0), color, 5.0)
    draw_circle(Vector2(0.0, -54.0), 12.0, color)
