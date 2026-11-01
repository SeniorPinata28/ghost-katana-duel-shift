extends AnimatableBody2D

@export var block_jump_height: float = 90.0
@export var block_jump_up_time: float = 0.12
@export var block_return_time: float = 0.32

# Сила, с которой подбрасываем героя.
@export var player_launch_velocity: float = 650.0

var start_position: Vector2
var activated := false

@onready var trigger: Area2D = $Area2D


func _ready() -> void:
	start_position = position
	trigger.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if activated:
		return

	if body is Player2D:
		activate(body as Player2D)


func activate(player: Player2D) -> void:
	if activated:
		return

	activated = true

	# Сразу подбрасываем героя вверх.
	player.velocity.y = -player_launch_velocity

	# Одновременно блок резко подлетает вверх.
	var up_position := start_position + Vector2(0.0, -block_jump_height)

	var tween := create_tween()

	tween.tween_property(
		self,
		"position",
		up_position,
		block_jump_up_time
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	tween.tween_property(
		self,
		"position",
		start_position,
		block_return_time
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	await tween.finished

	activated = false