extends Node

enum Context { GAMEPLAY, STORY, NODE_DECISION, LOCKED, ROOM }

signal context_changed(context: Context)

var context := Context.GAMEPLAY

func set_context(value: Context) -> void:
    if context == value:
        return
    context = value
    context_changed.emit(context)

func gameplay_enabled() -> bool:
    return context == Context.GAMEPLAY

func movement_enabled() -> bool:
    return context == Context.GAMEPLAY or context == Context.ROOM

# One interaction per rendered frame, shared with existing street devices.
var interaction_frame := -1

func interaction_available() -> bool:
    return interaction_frame != Engine.get_process_frames()

func consume_interaction() -> bool:
    if not interaction_available():
        return false
    interaction_frame = Engine.get_process_frames()
    return true
