extends Node

signal checkpoint_changed(position: Vector2)
signal player_died
signal level_completed

var checkpoint := Vector2(455.0, 617.0)
var level_complete := false
var level_session_started := false

func _ready() -> void:
    checkpoint = SaveManager.get_checkpoint()

func set_checkpoint(value: Vector2) -> void:
    checkpoint = value
    SaveManager.set_checkpoint(value)
    checkpoint_changed.emit(value)

func reset_run(reset_checkpoint := false) -> void:
    level_complete = false
    if reset_checkpoint:
        checkpoint = Vector2(455.0, 617.0)
        SaveManager.set_checkpoint(checkpoint)
    else:
        checkpoint = SaveManager.get_checkpoint()

func start_level_session() -> void:
    if level_session_started:
        reset_run(false)
        return
    level_session_started = true
    reset_run(false)

func report_player_death() -> void:
    player_died.emit()

func complete_level() -> void:
    level_complete = true
    level_completed.emit()
