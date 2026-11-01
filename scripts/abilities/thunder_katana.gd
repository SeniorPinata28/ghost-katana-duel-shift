class_name ThunderKatana
extends Node2D

signal started
signal finished
signal target_hit(target: Node, amount: int)

# Local tuning: feet-to-feet radius, damage uses this project's integer HP.
@export var damage:=45
@export var cooldown:=1.0
@export var action_duration:=0.2
@export var reach:=260.0
@export var max_targets:=3
var effective_damage:=45
var effective_reach:=260.0
var last_error:=""
var actor: Player2D
var is_active:=false
var cooldown_left:=0.0
var targets:Array[Node2D]=[]
var passed:Array[PhysicsBody2D]=[]
var elapsed:=0.0
var per_target_time:=0.0
var trail:Array[Vector2]=[]
var trail_left:=0.0

func setup(player: Player2D) -> void:
 actor=player
 z_index=20

func _eligible(node) -> bool:
 if not is_instance_valid(node) or node==actor or node.is_queued_for_deletion() or not node is CollisionObject2D or not node.can_process() or not node.has_method("take_damage"): return false
 if node.is_in_group("aurora_camera"): return false
 if node.has_method("lum_capabilities"): return "enemy" in node.lum_capabilities() and float(node.get("health"))>0
 return node.is_in_group("damageable") or node.is_in_group("enemies")

func _find_targets() -> Array[Node2D]:
 var result:Array[Node2D]=[]
 for group in ["damageable","enemies"]:
  for node in get_tree().get_nodes_in_group(group):
   if node in result or not _eligible(node): continue
   if actor.global_position.distance_to(node.global_position)<=reach*_power("radius_multiplier") and _visible(node): result.append(node)
 result.sort_custom(func(a:Node2D,b:Node2D)->bool:return actor.global_position.distance_squared_to(a.global_position)<actor.global_position.distance_squared_to(b.global_position))
 result.resize(mini(result.size(),maxi(0,max_targets)))
 return result

func _visible(target: Node2D) -> bool:
 var query:=PhysicsRayQueryParameters2D.create(actor.global_position+Vector2(0,-30),target.global_position+Vector2(0,-24))
 var excluded:Array[RID]=[actor.get_rid()]
 for group in ["damageable","enemies"]:
  for node in get_tree().get_nodes_in_group(group):
   if node is CollisionObject2D and node.get_rid() not in excluded:
    if node.has_method("lum_capabilities") and "destructible" in node.lum_capabilities(): continue
    excluded.append(node.get_rid())
 query.exclude=excluded
 return actor.get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func try_activate() -> bool:
 last_error=""
 if actor==null: return _reject("Герой ещё не готов")
 if is_active: return _reject("Дождитесь завершения Громовой катаны")
 if cooldown_left>0: return _reject("Громовая катана перезаряжается: %.1f с" % cooldown_left)
 if actor.dead or actor.injured_mode: return _reject("Громовая катана недоступна: герой ранен или погиб")
 if not actor.has_tattoo_ability("thunder"): return _reject("Сначала нанесите татуировку «Громовой клинок»")
 if actor.animation_preview_locked or not InputContextManager.gameplay_enabled(): return _reject("Закройте меню и вернитесь к управлению героем")
 if actor.crouch.is_crouching: return _reject("Встаньте из приседа для Громовой катаны")
 if actor.neon.is_dashing(): return _reject("Дождитесь окончания рывка")
 if actor.combat.attack_active>0 or actor.weapon.firing_active>0: return _reject("Дождитесь окончания обычной атаки или выстрела")
 targets=_find_targets()
 if targets.is_empty(): return _reject("Нет доступных врагов в 260 px: подойдите ближе или проверьте стену на пути")
 effective_damage=roundi(damage*_power("damage_multiplier"))
 effective_reach=reach*_power("radius_multiplier")
 cooldown_left=maxf(0,cooldown)
 is_active=true
 elapsed=0
 per_target_time=maxf(action_duration/float(targets.size()),0.01)
 trail=[actor.global_position+Vector2(0,-30)]
 actor.focus.deactivate()
 actor.velocity=Vector2.ZERO
 started.emit()
 return true

func _power(method: String) -> float:
 if actor.neon.has_method(method): return float(actor.neon.call(method))
 return (4.0 if method=="damage_multiplier" else 2.0) if actor.neon.is_flying() else 1.0

func _reject(reason: String) -> bool:
 last_error=reason
 return false

# Called by the shared Player before its normal controllers. No async coroutine survives transitions.
func tick(delta:float) -> void:
 cooldown_left=maxf(0,cooldown_left-delta)
 trail_left=maxf(0,trail_left-delta)
 if not is_active:
  queue_redraw()
  return
 if actor.dead or actor.injured_mode or actor.animation_preview_locked or not InputContextManager.gameplay_enabled():
  cancel()
  return
 while not targets.is_empty() and not _eligible(targets[0]): targets.pop_front()
 if targets.is_empty():
  cancel()
  return
 var target:=targets[0]
 if not _visible(target):
  cancel()
  return
 var offset:=target.global_position-actor.global_position
 actor.movement.facing=1 if offset.x>=0 else -1
 elapsed+=delta
 var collision:KinematicCollision2D
 if offset.length()>24:
  var distance:=minf(maxf(0,offset.length()-24),maxf(1,effective_reach)/per_target_time*delta)
  collision=actor.move_and_collide(offset.normalized()*distance)
 actor.velocity=Vector2.ZERO
 trail.append(actor.global_position+Vector2(0,-30))
 if trail.size()>24: trail.pop_front()
 if actor.global_position.distance_to(target.global_position)<=56:
  target.call("take_damage",maxi(0,effective_damage),actor)
  target_hit.emit(target,maxi(0,effective_damage))
  if is_instance_valid(target) and target is PhysicsBody2D:
   actor.add_collision_exception_with(target)
   passed.append(target)
  targets.pop_front()
  elapsed=0
 elif collision!=null or elapsed>=per_target_time:
  cancel()
 if targets.is_empty(): cancel()
 queue_redraw()

func cancel() -> void:
 for body in passed:
  if is_instance_valid(body): actor.remove_collision_exception_with(body)
 passed.clear()
 var was_active:=is_active
 is_active=false
 targets.clear()
 trail_left=0.18 if was_active else trail_left
 if actor!=null: actor.velocity=Vector2.ZERO if was_active else actor.velocity
 if was_active: finished.emit()
 queue_redraw()

func _draw() -> void:
 if not is_active and trail_left<=0: return
 var alpha:=1.0 if is_active else trail_left/0.18
 for i in range(1,trail.size()):
  draw_line(to_local(trail[i-1]),to_local(trail[i]),Color(0.4,0.85,1,alpha),4,true)
 if actor!=null: draw_arc(Vector2(0,-30),36,0,TAU,16,Color(0.7,0.95,1,alpha),2,true)
