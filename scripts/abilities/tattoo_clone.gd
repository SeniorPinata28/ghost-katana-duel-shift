extends CharacterBody2D
# Uses the existing hero animation library. No fixed lifespan or creation cap.
var source: Node2D
var attack_damage := 2.0
var speed := 155.0
var health := 3.0
var attack_left := 0.0
var life_left := 0.0
var search_left := 0.0
var target: Node2D
var visual: AnimatedSprite2D

func _ready() -> void:
    add_to_group("neon_clones")
    collision_layer=16
    collision_mask=1
    var collision:=CollisionShape2D.new()
    var shape:=CapsuleShape2D.new()
    shape.radius=14
    shape.height=58
    collision.shape=shape
    collision.position=Vector2(0,-29)
    add_child(collision)
    visual=AnimatedSprite2D.new()
    if is_instance_valid(source) and source is Player2D:
        visual.sprite_frames=source.sprite.sprite_frames
        visual.scale=source.sprite.scale
        visual.position=Vector2(0,-37)
        visual.modulate=Color(0.3,0.9,1.0,0.65)
        add_child(visual)
        visual.play("idle")

func take_damage(amount: float, _source: Node=null) -> void:
    health-=maxf(0,amount)
    if health<=0: queue_free()

func _physics_process(delta: float) -> void:
    if not is_instance_valid(source) or not source.is_inside_tree() or source.get("dead"):
        queue_free()
        return
    life_left+=delta
    attack_left=maxf(0,attack_left-delta)
    search_left-=delta
    if search_left<=0:
        search_left=0.2
        target=null
        var best:=720.0*720.0
        for node in get_tree().get_nodes_in_group("enemies"):
            if not node is Node2D or not LumWorldInteraction.active(node) or ("health" in node and float(node.get("health"))<=0): continue
            var distance:=global_position.distance_squared_to(node.global_position)
            if distance<best and LumWorldInteraction.visible_from(global_position+Vector2(0,-28),node,self): best=distance; target=node
    var goal:Node2D=target if is_instance_valid(target) and not target.is_queued_for_deletion() else source
    var difference:=goal.global_position-global_position
    velocity.y=minf(velocity.y+1500*delta,850)
    velocity.x=signf(difference.x)*speed if absf(difference.x)>38 else 0.0
    if is_on_floor() and (is_on_wall() or difference.y<-80): velocity.y=-430
    if is_instance_valid(target) and global_position.distance_to(target.global_position)<60 and attack_left<=0 and LumWorldInteraction.visible_from(global_position+Vector2(0,-28),target,self):
        target.take_damage(attack_damage,source)
        attack_left=0.65
        visual.play("attack_katana")
    elif attack_left<0.3:
        visual.play("run" if absf(velocity.x)>1 else "idle")
    if not is_zero_approx(difference.x): visual.flip_h=difference.x<0
    move_and_slide()
