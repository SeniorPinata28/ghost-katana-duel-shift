class_name NeonLine2D
extends Node2D

@export var lifetime := 3.0
@export var damage := 1
@export var slow_factor := 0.45

var points := PackedVector2Array()
var owner_node: Node
var contour := false
var spatial_cut := false
var age:=0.0
var hit_targets: Dictionary = {}

func configure(value: PackedVector2Array, owner_value: Node = null, is_contour := false) -> void:
    points = value
    owner_node = owner_value
    contour = is_contour

func _ready() -> void:
    add_to_group("neon_line")
    _build_visual()
    _build_collision()

func _physics_process(delta: float) -> void:
    age+=delta
    modulate.a=minf(1.0,age/0.08)*minf(1.0,lifetime/0.5) if spatial_cut else 1.0
    lifetime -= delta
    if lifetime <= 0.0:
        queue_free()

func _build_visual() -> void:
    var outline := Line2D.new()
    outline.width=12
    outline.default_color=Color("102331")
    outline.points=points
    add_child(outline)
    var glow := Line2D.new()
    glow.width = 12.0 if contour else 9.0
    glow.default_color = Color(0.0, 0.9, 1.0, 0.18)
    glow.points = points
    add_child(glow)
    var core := Line2D.new()
    core.width = 3.0
    core.default_color = Color("b9fbff")
    core.points = points
    add_child(core)

func _build_collision() -> void:
    for index in range(points.size() - 1):
        var start := points[index]
        var finish := points[index + 1]
        var segment := finish - start
        var area := Area2D.new()
        area.position = (start + finish) * 0.5
        area.rotation = segment.angle()
        var collider := CollisionShape2D.new()
        var shape := RectangleShape2D.new()
        shape.size = Vector2(segment.length(), 18.0 if contour else 12.0)
        collider.shape = shape
        area.add_child(collider)
        area.body_entered.connect(_on_target_entered)
        add_child(area)

func _on_target_entered(target: Node2D) -> void:
    if target == owner_node or hit_targets.has(target.get_instance_id()):
        return
    hit_targets[target.get_instance_id()] = true
    if spatial_cut and target.has_method("receive_spatial_cut"):
        target.receive_spatial_cut(damage, owner_node)
    elif target.has_method("take_damage"):
        target.take_damage(damage, owner_node)
    if spatial_cut and target.has_method("take_damage"):
        var effect := preload("res://scripts/player/combat_impact_vfx.gd").new()
        effect.setup(0,1.0)
        get_parent().add_child(effect)
        effect.global_position=target.global_position+Vector2(0,-30)
    if contour and target is CharacterBody2D and not target.is_in_group("player"):
        target.velocity *= slow_factor
