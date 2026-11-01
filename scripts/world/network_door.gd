class_name NetworkDoor
extends StaticBody2D

@export var network_id := "door"
@export var circuit_id := "sector_a"
@export var powered := true
@export var local_light_output := 0.0
@export var traversal_anchor := false
@export var open_when_powered := true
@export var size := Vector2(46.0, 180.0)

var open := false
var collider: CollisionShape2D

func _ready() -> void:
    z_index = 7
    add_to_group("light_network_object")
    LightNetworkManager.register_object(self)
    collider = get_node("CollisionShape2D") as CollisionShape2D
    var shape := collider.shape.duplicate() as RectangleShape2D
    shape.size = size
    collider.shape = shape
    apply_grid_state(DistrictStateManager.grid_state)

func set_power(value: bool) -> void:
    powered = value
    _update_open_state()

func apply_grid_state(grid_state: String) -> void:
    match grid_state:
        "restored":
            powered = true
        "dark":
            powered = false
        "lum_controlled":
            powered = true
        _:
            pass
    _update_open_state()

func refresh_state() -> void:
    _update_open_state()

func _update_open_state() -> void:
    open = powered if open_when_powered else not powered
    if collider != null:
        collider.disabled = open
    queue_redraw()

func _exit_tree() -> void:
    LightNetworkManager.unregister_object(network_id)

func _draw() -> void:
    if open:
        draw_line(Vector2(-size.x * 0.5, -size.y * 0.5), Vector2(-size.x * 0.5, size.y * 0.5), Color("7cff6b"), 6.0)
        draw_line(Vector2(size.x * 0.5, -size.y * 0.5), Vector2(size.x * 0.5, size.y * 0.5), Color("7cff6b"), 6.0)
        draw_line(Vector2(-size.x * 0.5, -size.y * 0.5), Vector2(size.x * 0.5, -size.y * 0.5), Color("00e5ff"), 5.0)
    else:
        draw_rect(Rect2(-size * 0.5, size), Color("15213a"))
        draw_rect(Rect2(-size * 0.5, size), Color("ff2bd6") if powered else Color("536079"), false, 4.0)
        for offset_y in range(-int(size.y * 0.4), int(size.y * 0.4), 22):
            draw_line(Vector2(-size.x * 0.35, float(offset_y)), Vector2(size.x * 0.35, float(offset_y)), Color(0.0, 0.9, 1.0, 0.45), 2.0)
