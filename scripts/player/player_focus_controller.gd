class_name PlayerFocusController
extends Node

signal focus_changed(active: bool)

@export var time_scale := 0.45
@export var charge_drain_per_second := 10.0

var owner_body: Player2D
var active := false
var selected_anchor: Node2D

func setup(body: Player2D) -> void:
    owner_body = body

func tick(delta: float) -> void:
    if owner_body == null or owner_body.dead:
        deactivate()
        return
    var requested := InputContextManager.gameplay_enabled() and Input.is_action_pressed("focus")
    if requested and owner_body.has_tattoo_ability("perception") and owner_body.can_afford_neon(0.01):
        if not active:
            activate()
        if not owner_body.spend_neon_charge(charge_drain_per_second * delta):
            deactivate()
        else:
            selected_anchor = LightNetworkManager.nearest_traversal_anchor(owner_body.global_position, 460.0)
    else:
        deactivate()

func activate() -> void:
    if active:
        return
    active = true
    Engine.time_scale = time_scale
    _set_highlights(true)
    focus_changed.emit(true)

func deactivate() -> void:
    if not active:
        return
    active = false
    selected_anchor = null
    Engine.time_scale = 1.0
    _set_highlights(false)
    focus_changed.emit(false)

func _set_highlights(enabled: bool) -> void:
    for node in owner_body.get_tree().get_nodes_in_group("focus_revealable"):
        if node is CanvasItem:
            node.modulate = Color(1.25, 1.25, 1.25, 1.0) if enabled else Color.WHITE

func _exit_tree() -> void:
    deactivate()
