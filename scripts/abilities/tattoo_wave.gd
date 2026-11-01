extends Node2D

var hero: Player2D
var direction := 1.0
var radius_scale := 1.0
var damage_scale := 1.0
var front := 0.0
var hit_ids: Dictionary = {}
var lifetime := 0.72

func setup(source: Player2D, facing: float, radius_value: float, damage_value: float) -> void:
    hero = source
    direction = facing
    radius_scale = radius_value
    damage_scale = damage_value
    z_index = 14

func _ready() -> void:
    add_to_group("tattoo_transient")

func _physics_process(delta: float) -> void:
    if not is_instance_valid(hero) or hero.dead:
        queue_free()
        return
    lifetime -= delta
    front += 500.0*radius_scale*delta
    var candidates:=get_tree().get_nodes_in_group("damageable")
    candidates.append_array(get_tree().get_nodes_in_group("gravity_objects"))
    for node in candidates:
        if not node is Node2D or not LumWorldInteraction.active(node) or hit_ids.has(node.get_instance_id()): continue
        var target := node as Node2D
        var offset := target.global_position-global_position
        if offset.x*direction < 0.0 or offset.x*direction > front or absf(offset.y)>64.0*radius_scale: continue
        if not LumWorldInteraction.visible_from(global_position,target,hero): continue
        hit_ids[node.get_instance_id()] = true
        if node.has_method("take_damage"):
            node.take_damage(maxi(1,roundi(2.0*damage_scale)),hero)
        if node.has_method("apply_blast_impulse"):
            node.apply_blast_impulse(global_position,350.0*damage_scale)
        elif node is RigidBody2D:
            node.apply_central_impulse(Vector2(direction*320.0, -80.0))
        elif node is CharacterBody2D and node.has_method("apply_melee_impulse"):
            node.apply_melee_impulse(global_position,320.0)
    if lifetime<=0.0 or front>360.0*radius_scale:
        queue_free()
        return
    queue_redraw()

func _draw() -> void:
    var alpha := clampf(lifetime/0.18,0.0,1.0)
    var x := direction*front
    draw_arc(Vector2(x,0),54.0*radius_scale,-PI*0.48,PI*0.48,24,Color(0.18,0.95,1.0,alpha),7.0,true)
    draw_line(Vector2(x,-48.0*radius_scale),Vector2(x,48.0*radius_scale),Color(0.9,0.3,1.0,alpha*0.8),3.0,true)
