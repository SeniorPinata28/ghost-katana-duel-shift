class_name AuroraCamera
extends Area2D

@export var camera_id := "camera"
@export var network_id := "camera"
@export var circuit_id := "security"
@export var powered := true
@export var local_light_output := 0.0
@export var traversal_anchor := false
@export var surveillance_output := 1.0

var health := 1.0
var player_inside := false
var report_cooldown := 0.0

func _ready() -> void:
    network_id = camera_id
    add_to_group("damageable")
    add_to_group("aurora_camera")
    add_to_group("focus_revealable")
    if AuroraDirector.is_camera_destroyed(camera_id):
        queue_free()
        return
    LightNetworkManager.register_object(self)
    if get_node_or_null("CollisionShape2D") == null:
        var collider := CollisionShape2D.new()
        var shape := CircleShape2D.new()
        shape.radius = 150.0
        collider.shape = shape
        add_child(collider)
    body_entered.connect(_on_body_entered)
    body_exited.connect(_on_body_exited)
    queue_redraw()

func _process(delta: float) -> void:
    report_cooldown = maxf(0.0, report_cooldown - delta)
    if powered and player_inside and report_cooldown <= 0.0:
        AuroraDirector.report_player_seen(0.04)
        report_cooldown = 0.35

func _on_body_entered(body: Node2D) -> void:
    if body.is_in_group("player"):
        player_inside = true

func _on_body_exited(body: Node2D) -> void:
    if body.is_in_group("player"):
        player_inside = false

func take_damage(amount: float, _source: Node = null) -> void:
    health -= amount
    if health <= 0:
        powered = false
        AuroraDirector.report_camera_destroyed(camera_id)
        queue_free()

func apply_grid_state(grid_state: String) -> void:
    powered = grid_state != "dark" and grid_state != "lum_controlled"
    queue_redraw()

func refresh_state() -> void:
    queue_redraw()

func _exit_tree() -> void:
    LightNetworkManager.unregister_object(network_id)

func _draw() -> void:
    var body_color := Color("f6f8ff") if powered else Color("354056")
    draw_circle(Vector2.ZERO, 12.0, body_color)
    draw_line(Vector2.ZERO, Vector2(48.0, 18.0), Color(1.0, 0.1, 0.4, 0.35 if powered else 0.08), 3.0)
    draw_arc(Vector2.ZERO, 55.0, -0.2, 0.7, 16, Color(1.0, 0.15, 0.35, 0.35 if powered else 0.08), 2.0)
