class_name Bullet2D
extends Area2D

const BLAST_VFX_SCRIPT := preload("res://scripts/world/neon_blast_vfx.gd")

var explosion_damage:=2
var spent:=false
var created_room:=""
var runtime: Node
var direction := Vector2.RIGHT
var damage := 1
var owner_player: Node2D
var life := 1.2
var speed := 780.0
var explosive := false
var explosion_radius := 92.0

func _ready() -> void:
    add_to_group("blast_pushable")
    if owner_player!=null:
        runtime=owner_player.get_meta("lum_runtime",null)
        if runtime!=null: created_room=runtime.city.room_manager.room_id
    monitoring = true
    monitorable = true
    var collider := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = Vector2(20.0, 7.0)
    collider.shape = shape
    add_child(collider)
    body_entered.connect(_on_body_entered)
    area_entered.connect(_on_area_entered)
    rotation = direction.angle()
    queue_redraw()

func apply_blast_impulse(origin: Vector2, force: float) -> void:
    var away := global_position - origin
    if away.is_zero_approx():
        away = Vector2.RIGHT
    direction = away.normalized()
    speed = maxf(speed, force * 1.45)
    rotation = direction.angle()

func _physics_process(delta: float) -> void:
    if spent: return
    if is_instance_valid(owner_player) and (owner_player.dead or (is_instance_valid(runtime) and runtime.city.room_manager.room_id!=created_room)):
        queue_free()
        return
    var next:=global_position+direction.normalized()*speed*delta
    var query:=PhysicsRayQueryParameters2D.create(global_position,next)
    var excluded: Array[RID]=[get_rid()]
    if owner_player is CollisionObject2D: excluded.append(owner_player.get_rid())
    query.exclude=excluded
    query.collide_with_areas=true
    var hit:=get_world_2d().direct_space_state.intersect_ray(query)
    if not hit.is_empty():
        global_position=hit.position
        _hit_target(hit.collider)
        return
    global_position=next
    life -= delta
    if life <= 0.0:
        queue_free()

func _on_body_entered(body: Node2D) -> void:
    _hit_target(body)

func _on_area_entered(area: Area2D) -> void:
    _hit_target(area)

func _hit_target(target: Node) -> void:
    if target == owner_player or spent:
        return
    spent=true
    if explosive:
        _explode()
        queue_free()
        return
    if target.has_method("take_damage"):
        target.take_damage(damage, owner_player)
    queue_free()

func _explode() -> void:
    var effect := BLAST_VFX_SCRIPT.new() as NeonBlastVFX
    effect.radius = explosion_radius
    get_parent().add_child(effect)
    effect.global_position = global_position
    for candidate in get_tree().get_nodes_in_group("damageable"):
        if not (candidate is Node2D) or not candidate.has_method("take_damage"):
            continue
        var candidate_node := candidate as Node2D
        if candidate_node.global_position.distance_to(global_position) <= explosion_radius:
            if not _blast_visible(candidate_node): continue
            candidate_node.take_damage(explosion_damage, owner_player)
    for candidate in get_tree().get_nodes_in_group("blast_pushable"):
        if candidate == self or not (candidate is Node2D) or not candidate.has_method("apply_blast_impulse"):
            continue
        var candidate_node := candidate as Node2D
        if candidate_node.global_position.distance_to(global_position) <= explosion_radius:
            if _blast_visible(candidate_node): candidate_node.apply_blast_impulse(global_position, 390.0)

func _blast_visible(target: Node2D) -> bool:
    var endpoint:=target.global_position+Vector2(0,-24)
    var origin:=global_position-direction.normalized()*3
    var query:=PhysicsRayQueryParameters2D.create(origin,endpoint)
    var excluded: Array[RID]=[get_rid()]
    if owner_player is CollisionObject2D: excluded.append(owner_player.get_rid())
    query.exclude=excluded
    for candidate in get_tree().get_nodes_in_group("damageable"):
        if candidate==target or not candidate is CollisionObject2D: continue
        if candidate.has_method("lum_capabilities") and ("world" in candidate.lum_capabilities() or "destructible" in candidate.lum_capabilities()): continue
        excluded.append(candidate.get_rid())
    query.exclude=excluded
    var hit:=get_world_2d().direct_space_state.intersect_ray(query)
    return hit.is_empty() or hit.collider==target

func _draw() -> void:
    var half_size := Vector2(14.0, 5.0) if explosive else Vector2(10.0, 3.5)
    var bullet_color := Color("ff2bd6") if explosive else Color("e7f6ff")
    draw_circle(Vector2.ZERO,half_size.x,Color(bullet_color,0.25))
    draw_arc(Vector2.ZERO,half_size.y+2,0,TAU,18,bullet_color,3,true)
    draw_line(Vector2(-24.0 if explosive else -20.0, 0.0), Vector2(-5.0, 0.0), Color("00e5ff"), 4.0 if explosive else 3.0)
    if explosive:
        draw_circle(Vector2.ZERO, 13.0, Color(1.0, 0.12, 0.72, 0.18))
