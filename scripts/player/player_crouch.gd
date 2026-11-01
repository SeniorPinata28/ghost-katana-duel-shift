class_name PlayerCrouch
extends Node

var hero: Player2D
var collider: CollisionShape2D
var is_crouching:=false

func setup(player: Player2D) -> void:
 hero=player
 collider=hero.get_node("CollisionShape2D")
 collider.shape=collider.shape.duplicate()

func can_stand() -> bool:
 var shape:=CapsuleShape2D.new()
 shape.radius=17.5
 shape.height=66
 var query:=PhysicsShapeQueryParameters2D.new()
 query.shape=shape
 query.transform=Transform2D(0,hero.global_position+Vector2(0,-34))
 query.exclude=[hero.get_rid()]
 query.collision_mask=hero.collision_mask
 return hero.get_world_2d().direct_space_state.intersect_shape(query).is_empty()

func tick() -> void:
 var request:=InputContextManager.movement_enabled() and hero.is_on_floor() and Input.is_action_pressed("move_down") and not hero.neon.is_flying() and not hero.acrobatics.ledge_hanging
 if Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("aim_up"): request=false
 if request and not is_crouching:
  is_crouching=true
  collider.shape.height=40
  collider.position.y=-20
 elif not request and is_crouching and can_stand():
  is_crouching=false
  collider.shape.height=68
  collider.position.y=-34
