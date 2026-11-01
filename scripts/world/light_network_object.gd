class_name LightNetworkObject
extends StaticBody2D

enum ObjectType { LIGHT, PANEL, GENERATOR, TRANSFORMER, SIGN, BARRIER, ANCHOR }

@export var network_id := "node"
@export var circuit_id := "sector_a"
@export var object_type: ObjectType = ObjectType.LIGHT
@export var powered := true
@export var aurora_connected := true
@export var lum_connected := false
@export var overloaded := false
@export var destructible := true
@export var local_light_output := 1.0
@export var surveillance_output := 0.0
@export var traversal_anchor := false
@export var health := 2.0
@export var size := Vector2(62.0, 62.0)

var base_powered := true

func _ready() -> void:
    base_powered = powered
    add_to_group("damageable")
    add_to_group("light_network_object")
    add_to_group("focus_revealable")
    LightNetworkManager.register_object(self)
    if _was_destroyed():
        queue_free()
        return
    var collider := get_node_or_null("CollisionShape2D") as CollisionShape2D
    if collider == null:
        collider = CollisionShape2D.new()
        var shape := RectangleShape2D.new()
        shape.size = size
        collider.shape = shape
        add_child(collider)
    apply_grid_state(DistrictStateManager.grid_state)
    queue_redraw()

func take_damage(amount: float, _source: Node = null) -> void:
    if not destructible:
        return
    health -= amount
    if health <= 0:
        powered = false
        _persist_destroyed()
        LightNetworkManager.network_changed.emit(network_id)
        queue_free()
        return
    queue_redraw()

func set_power(value: bool) -> void:
    powered = value
    refresh_state()

func apply_grid_state(grid_state: String) -> void:
    match grid_state:
        "restored":
            powered = true
            aurora_connected = true
            lum_connected = false
        "dark":
            powered = false
            aurora_connected = false
            lum_connected = false
        "lum_controlled":
            powered = true
            aurora_connected = false
            lum_connected = true
        _:
            powered = base_powered
    refresh_state()

func refresh_state() -> void:
    queue_redraw()

func _persist_destroyed() -> void:
    var destroyed: Array = SaveManager.get_value("destroyed_network_objects", []).duplicate()
    if network_id not in destroyed:
        destroyed.append(network_id)
        SaveManager.set_value("destroyed_network_objects", destroyed, true)

func _was_destroyed() -> bool:
    var destroyed: Array = SaveManager.get_value("destroyed_network_objects", [])
    return network_id in destroyed

func _exit_tree() -> void:
    LightNetworkManager.unregister_object(network_id)

func _draw() -> void:
    var color := Color("00e5ff") if powered else Color("253047")
    if lum_connected:
        color = Color("7cff6b")
    if overloaded:
        color = Color("ff2bd6")
    draw_rect(Rect2(-size * 0.5, size), Color("111a2e"))
    draw_rect(Rect2(-size * 0.5, size), color, false, 3.0)
    draw_circle(Vector2.ZERO, 8.0, color)
    if powered and local_light_output > 0.0:
        draw_circle(Vector2.ZERO, 28.0, Color(color.r, color.g, color.b, 0.10))
