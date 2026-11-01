class_name PlayerAcrobatics
extends Node

const BALANCE: PlayerBalance = preload("res://resources/balance/player_balance.tres")

@export var jump_velocity := BALANCE.jump_velocity
@export var double_jump_velocity := BALANCE.double_jump_velocity
@export var triple_jump_velocity := BALANCE.triple_jump_velocity
@export var wall_jump_x := BALANCE.wall_jump_x
@export var wall_slide_speed := 155.0
@export var coyote_time := 0.10
@export var jump_buffer := 0.12
@export var jump_cut_multiplier := 0.52
@export var ledge_reach := 34.0
@export var ledge_hang_offset := Vector2(20.0, 84.0)

var owner_body: CharacterBody2D
var coyote_left := 0.0
var buffer_left := 0.0
var air_jumps_remaining := 0
var flipping := false
var flip_left := 0.0
var jumped_this_frame := false
var wall_jump_left := 0.0
var ledge_hanging := false
var ledge_position := Vector2.ZERO
var ledge_facing := 1.0
var ledge_surface:=Vector2.ZERO
var ledge_release_left:=0.0
var ledge_support: CollisionObject2D

func setup(body: CharacterBody2D) -> void:
    owner_body = body

func tick(delta: float) -> void:
    if owner_body == null:
        return
    jumped_this_frame = false
    ledge_release_left=maxf(0,ledge_release_left-delta)
    if ledge_hanging:
        _tick_ledge_hang()
        return
    wall_jump_left = maxf(0.0, wall_jump_left - delta)
    flip_left = maxf(0.0, flip_left - delta)
    flipping = flip_left > 0.0
    if owner_body.is_on_floor():
        coyote_left = coyote_time
        air_jumps_remaining = 2 if (owner_body as Player2D).has_tattoo_ability("movement") else 1
        if flip_left <= 0.0:
            flipping = false
    else:
        coyote_left = maxf(0.0, coyote_left - delta)
    if InputContextManager.movement_enabled() and _up_just_pressed():
        buffer_left = jump_buffer
    else:
        buffer_left = maxf(0.0, buffer_left - delta)
    _resolve_wall_slide()
    _try_grab_ledge()
    if ledge_hanging:
        return
    _consume_jump_buffer()
    _apply_variable_jump_height()

func _resolve_wall_slide() -> void:
    if owner_body.is_on_wall_only() and owner_body.velocity.y > 0.0:
        owner_body.velocity.y = minf(owner_body.velocity.y, wall_slide_speed)

func _consume_jump_buffer() -> void:
    if buffer_left <= 0.0:
        return
    if owner_body.is_on_wall_only() and not owner_body.is_on_floor():
        var wall_normal := owner_body.get_wall_normal()
        owner_body.velocity = Vector2(wall_normal.x * wall_jump_x, jump_velocity)
        buffer_left = 0.0
        start_flip(0.32)
        wall_jump_left = 0.16
        jumped_this_frame = true
        return
    if coyote_left > 0.0:
        owner_body.velocity.y = jump_velocity
        buffer_left = 0.0
        coyote_left = 0.0
        jumped_this_frame = true
        return
    if air_jumps_remaining > 0:
        var bonus_jump := (owner_body as Player2D).has_tattoo_ability("movement") and air_jumps_remaining == 1
        owner_body.velocity.y = triple_jump_velocity if bonus_jump else double_jump_velocity
        buffer_left = 0.0
        air_jumps_remaining -= 1
        start_flip(0.38)
        jumped_this_frame = true

func _apply_variable_jump_height() -> void:
    if ((Input.is_action_just_released("jump") or Input.is_action_just_released("aim_up")) and not Input.is_action_pressed("jump") and not Input.is_action_pressed("aim_up")) and owner_body.velocity.y < 0.0:
        owner_body.velocity.y *= jump_cut_multiplier

func _try_grab_ledge() -> void:
    if ledge_release_left>0 or Input.is_action_pressed("move_down") or not InputContextManager.movement_enabled() or owner_body.is_on_floor() or owner_body.velocity.y < 0.0:
        return
    var player := owner_body as Player2D
    var facing := float(player.movement.facing)
    var space := owner_body.get_world_2d().direct_space_state
    var wall_query := PhysicsRayQueryParameters2D.create(
        owner_body.global_position + Vector2(0.0, -42.0),
        owner_body.global_position + Vector2(facing * ledge_reach, -42.0)
    )
    wall_query.exclude = [owner_body.get_rid()]
    var wall_hit := space.intersect_ray(wall_query)
    if wall_hit.is_empty():
        return
    if not wall_hit.collider is StaticBody2D: return
    if wall_hit.collider.is_in_group("damageable") and "destructible" not in LumWorldInteraction.capabilities(wall_hit.collider): return
    var wall_normal: Vector2=wall_hit.normal
    if wall_normal.x*facing>-0.7 or absf(wall_normal.y)>0.3: return
    var clearance_query := PhysicsRayQueryParameters2D.create(
        owner_body.global_position + Vector2(0.0, -76.0),
        owner_body.global_position + Vector2(facing * ledge_reach, -76.0)
    )
    clearance_query.exclude = [owner_body.get_rid()]
    if not space.intersect_ray(clearance_query).is_empty():
        return
    var surface_x := float((wall_hit["position"] as Vector2).x) + facing * 4.0
    var surface_query := PhysicsRayQueryParameters2D.create(
        Vector2(surface_x, owner_body.global_position.y - 100.0),
        Vector2(surface_x, owner_body.global_position.y - 20.0)
    )
    surface_query.exclude = [owner_body.get_rid()]
    var surface_hit := space.intersect_ray(surface_query)
    if surface_hit.is_empty() or float((surface_hit["normal"] as Vector2).y) > -0.7:
        return
    if surface_hit.collider!=wall_hit.collider: return
    var surface_y: float=float((surface_hit.position as Vector2).y)
    if surface_y<owner_body.global_position.y-76.0 or surface_y>owner_body.global_position.y-42.0: return
    ledge_facing = facing
    var surface_position := surface_hit["position"] as Vector2
    ledge_surface=Vector2(float((wall_hit.position as Vector2).x),surface_position.y)
    ledge_support=wall_hit.collider as CollisionObject2D
    ledge_position = ledge_surface + Vector2(-facing * ledge_hang_offset.x, ledge_hang_offset.y)
    player.movement.facing=ledge_facing
    ledge_hanging = true
    owner_body.global_position = ledge_position
    owner_body.velocity = Vector2.ZERO

func _tick_ledge_hang() -> void:
    if not InputContextManager.movement_enabled():
        return
    if not is_instance_valid(ledge_support) or ledge_support.is_queued_for_deletion():
        release_ledge()
        return
    (owner_body as Player2D).movement.facing=ledge_facing
    owner_body.global_position = ledge_position
    owner_body.velocity = Vector2.ZERO
    if Input.is_action_just_pressed("move_down"):
        release_ledge()
        owner_body.global_position.y += 8.0
        return
    if _up_just_pressed():
        var destination:=ledge_surface+Vector2(ledge_facing*28.0,-6.0)
        var shape:=CapsuleShape2D.new()
        shape.radius=18
        shape.height=68
        var query:=PhysicsShapeQueryParameters2D.new()
        query.shape=shape
        query.transform=Transform2D(0,destination+Vector2(0,-34))
        query.exclude=[owner_body.get_rid()]
        query.collision_mask=owner_body.collision_mask
        if not owner_body.get_world_2d().direct_space_state.intersect_shape(query,1).is_empty(): return
        release_ledge()
        owner_body.global_position=destination
        owner_body.velocity=Vector2(ledge_facing*115.0,jump_velocity*0.55)
        air_jumps_remaining=2 if (owner_body as Player2D).has_tattoo_ability("movement") else 1
        jumped_this_frame=true

func release_ledge() -> void:
    ledge_hanging=false
    ledge_support=null
    ledge_release_left=0.30
    buffer_left=0.0

func start_flip(duration := 0.35) -> void:
    flip_left = maxf(flip_left, duration)
    flipping = true

func is_wall_sliding() -> bool:
    return owner_body != null and owner_body.is_on_wall_only() and owner_body.velocity.y > 0.0

func _up_just_pressed() -> bool:
    return Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("aim_up")
