extends Node2D
## Shared short-range, line-of-sight tractor beam. Never damages or stuns.
@export var lock_radius := 220.0
@export var warmup_seconds := 0.2
@export var slow_factor := 0.45
var hero: Node2D
var enabled := true
var locked := false
var charge := 0.0
var endpoint := Vector2.ZERO

func _physics_process(delta: float) -> void:
 var valid := enabled and is_instance_valid(hero) and get_parent().can_process() and get_parent().is_physics_processing()
 if valid:
  valid = not hero.get("dead") and InputContextManager.gameplay_enabled()
 if valid:
  endpoint = hero.global_position + Vector2(0,-32)
  valid = global_position.distance_to(endpoint) <= lock_radius
 if valid:
  var query := PhysicsRayQueryParameters2D.create(global_position,endpoint,1)
  if get_parent() is CollisionObject2D: query.exclude=[get_parent().get_rid()]
  var hit := get_world_2d().direct_space_state.intersect_ray(query)
  valid = hit.is_empty() or hit.collider == hero
 if not valid:
  release()
  return
 charge += delta
 locked = charge >= warmup_seconds
 if locked and hero.has_method("apply_external_slow"):
  hero.call("apply_external_slow",get_instance_id(),slow_factor,0.12)
 queue_redraw()

func release() -> void:
 if is_instance_valid(hero) and hero.has_method("clear_external_slow"):
  hero.call("clear_external_slow",get_instance_id())
 charge=0
 locked=false
 queue_redraw()

func _exit_tree() -> void:
 release()

func _draw() -> void:
 if charge<=0: return
 var target := to_local(endpoint)
 var color := Color(0.55,0.4,1.0,0.8 if locked else 0.35)
 draw_line(Vector2.ZERO,target,Color(0.45,0.2,1.0,0.15),16 if locked else 5)
 draw_line(Vector2.ZERO,target,color,3 if locked else 1)
 draw_arc(target,18,0,TAU,24,color,2)
