class_name PlayerVFXController
extends Node

var body: Player2D

func setup(value: Player2D) -> void:
    body = value

func get_tint() -> Color:
    if body == null:
        return Color.WHITE
    if body.neon.neon_body:
        return Color("64f7ff")
    if LumManager.state == LumManager.LumState.UNSTABLE:
        return Color("d6fbff")
    return Color.WHITE
