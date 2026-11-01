extends RigidBody2D
## Reusable physical prop, rendered from the existing tile art.
@export var material_id := "wood"
@export var health := 5.0
@export var size := Vector2(36,36)
var snare_left := 0.0
var impact_left := 0.0
var hit_ids: Dictionary={}
var source: Node

func _ready() -> void:
    for group in ["damageable","lum_interactable","gravity_objects","vortex_small_objects","blast_pushable","world_persistent"]: add_to_group(group)
    mass=3.0 if material_id=="metal" else 1.0
    collision_layer=8
    collision_mask=1
    linear_damp=1.1
    contact_monitor=true
    max_contacts_reported=6
    var collision:=CollisionShape2D.new()
    var shape:=RectangleShape2D.new()
    shape.size=size
    collision.shape=shape
    add_child(collision)
    var sprite:=Sprite2D.new()
    sprite.texture=preload("res://assets/environment/tile_blocks/breakable_block.png")
    sprite.region_enabled=true
    sprite.region_rect=Rect2(188,224,876,790)
    sprite.scale=size/sprite.region_rect.size
    sprite.modulate=Color("91b5cc") if material_id=="metal" else Color("dbb789")
    add_child(sprite)
    body_entered.connect(_impact)

func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
    if snare_left>0: state.linear_velocity=Vector2.ZERO; state.angular_velocity=0
    else: state.linear_velocity.y+=1500*state.step

func _physics_process(delta: float) -> void:
    snare_left=maxf(0,snare_left-delta)
    impact_left=maxf(0,impact_left-delta)

func take_damage(amount: float, attacker: Node=null) -> void:
    if health<=0: return
    health=maxf(0,health-maxf(0,amount)*(0.6 if material_id=="metal" else 1.0))
    source=attacker
    if health<=0: queue_free()

func apply_melee_impulse(origin: Vector2, force: float) -> void:
    source=get_tree().get_first_node_in_group("player")
    hit_ids.clear()
    impact_left=1.0
    sleeping=false
    apply_central_impulse(Vector2(signf(global_position.x-origin.x),-0.25)*force)

func apply_blast_impulse(origin: Vector2, force: float) -> void:
    apply_melee_impulse(origin,force)

func lum_capabilities() -> Array:
    return ["world","movable","damage","impulse","snare","dampen",material_id]

func lum_target_point() -> Vector2: return global_position

func lum_apply(operation: String,data: Dictionary,attacker: Player2D,_direction: float) -> bool:
    match operation:
        "cut": take_damage(float(data.get("damage",1)),attacker)
        "impulse": apply_melee_impulse(attacker.global_position,float(data.impulse))
        "snare": snare_left=float(data.seconds)
        "dampen":
            if linear_velocity.length()<5: return false
            linear_velocity*=maxf(0.0,1.0-float(data.config.power)/3.0)
        _: return false
    return true

func _impact(body: Node) -> void:
    if impact_left<=0 or linear_velocity.length()<100 or not body.has_method("take_damage") or hit_ids.has(body.get_instance_id()): return
    hit_ids[body.get_instance_id()]=true
    body.take_damage(2,source)
