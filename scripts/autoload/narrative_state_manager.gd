extends Node

signal beat_changed(beat: String)

var beat := "tattoo_artist_day"

func _ready() -> void:
    SaveManager.game_loaded.connect(_load_saved_state)
    _load_saved_state()

func _load_saved_state() -> void:
    beat = str(SaveManager.get_value("story_beat", "tattoo_artist_day"))
    beat_changed.emit(beat)

func set_beat(value: String, persist := true) -> void:
    if beat == value:
        return
    beat = value
    SaveManager.set_value("story_beat", beat, persist)
    beat_changed.emit(beat)
