class_name PlayerWeaponController
extends Node

signal ammo_changed(current: int, maximum: int)
const BULLET_SCRIPT=preload("res://scripts/world/bullet_2d.gd")
const IMPACT_VFX_SCRIPT=preload("res://scripts/player/combat_impact_vfx.gd")
const BALANCE: CombatBalance=preload("res://resources/balance/combat_balance.tres")
const MUZZLE_CONTACT_FRAME:=3
const PUNCH_CONTACT_FRAME:=3
const PUNCH_COOLDOWN:=0.19
const PUNCH_ANIMATION_TIME:=0.58
const PUNCH_COMBO_WINDOW:=0.72
const ASSIST_REACH:=520.0
const ASSIST_ANGLE:=0.61
var owner_body: Player2D
var facing_provider: Node
var cooldown:=0.0
var punch_cooldown:=0.0
var reload_left:=0.0
var firing_active:=0.0
var muzzle_flash_active:=0.0
var ammo:=BALANCE.magazine_size # Legacy save fields; energy fists do not consume ammunition.
var magazine_size:=BALANCE.magazine_size
var last_shot_direction:=Vector2.RIGHT
var shoot_pending:=false
var shoot_hold:=0.0
var charged_hold_time:=BALANCE.charged_hold_time
var shot_queued:=false
var queued_explosive:=false
var queued_direction:=Vector2.RIGHT
var release_left:=0.0
var punch_combo_index:=0
var punch_combo_reset:=0.0
var punch_damage:=0.0
var punch_size:=Vector2.ZERO
var punch_forward:=0.0
var punch_buffer_left:=0.0
var punch_contact_pending:=false
var last_action_is_punch:=false
var energy_pose_active: bool:
 get: return firing_active>0

func is_punching() -> bool:
 return firing_active>0 and last_action_is_punch

class EnergyFist:
 extends Node2D
 var age:=0.0
 var aim:=Vector2.RIGHT
 func _process(delta: float) -> void:
  age+=delta
  if age>0.22: queue_free()
  queue_redraw()
 func _draw() -> void:
  var alpha:=1.0-age/0.22
  var hand:=Vector2(0,-34)+aim*(22+sin(minf(age/0.12,1)*PI*0.5)*20)
  draw_line(Vector2(0,-30),hand,Color(0.2,1,0.9,alpha),6,true)
  draw_circle(hand,9,Color(0.4,1,1,alpha))
  draw_arc(hand,14,0,TAU,16,Color(0.2,0.8,1,alpha),2,true)

func setup(body: Player2D, provider: Node) -> void:
 owner_body=body
 facing_provider=provider
 ammo_changed.emit(ammo,magazine_size)

func tick(delta: float) -> void:
 cooldown=maxf(0,cooldown-delta)
 punch_cooldown=maxf(0,punch_cooldown-delta)
 punch_buffer_left=maxf(0,punch_buffer_left-delta)
 firing_active=maxf(0,firing_active-delta)
 muzzle_flash_active=maxf(0,muzzle_flash_active-delta)
 punch_combo_reset=maxf(0,punch_combo_reset-delta)
 if punch_combo_reset<=0: punch_combo_index=0
 if owner_body.injured_mode or owner_body.dead or not InputContextManager.gameplay_enabled():
  shoot_pending=false
  shot_queued=false
  punch_contact_pending=false
  punch_buffer_left=0
  shoot_hold=0
  return
 release_left=maxf(0,release_left-delta)
 _fire_on_muzzle_frame()
 _apply_punch_on_contact_frame()
 if punch_buffer_left>0 and last_action_is_punch and not punch_contact_pending and firing_active<=0.26:
  firing_active=0
  punch_buffer_left=0
  punch()
 if Input.is_action_just_pressed("shoot"): shoot()
 if Input.is_action_just_pressed("punch"): punch()
 # Compatibility only: reloading restores old save values, without blocking energy attacks.
 if Input.is_action_just_pressed("reload"): force_reload()

func shoot(explosive:=false) -> void:
 if owner_body==null or cooldown>0 or firing_active>0 or shot_queued or owner_body.dead or owner_body.injured_mode or not InputContextManager.gameplay_enabled(): return
 if owner_body.thunder.is_active: return
 if owner_body.combat.attack_active>0 and not owner_body.combat.preparing_spatial: return
 if owner_body.combat.preparing_spatial:
  owner_body.combat.spatial_preparation_changed.emit(false)
  owner_body.combat.preparing_spatial=false
  owner_body.combat.spatial_cut_pending=false
  owner_body.combat.strike_pending=false
  owner_body.combat.attack_active=0
 var runtime:Node=owner_body.get_meta("lum_runtime",null)
 if runtime!=null: runtime.cancel_preparation()
 cooldown=BALANCE.explosive_shot_cooldown if explosive else BALANCE.normal_shot_cooldown
 firing_active=0.42
 last_action_is_punch=false
 queued_direction=_get_aim_direction()
 queued_explosive=explosive
 last_shot_direction=queued_direction
 release_left=0.055
 shot_queued=true
 var fist:=EnergyFist.new()
 fist.aim=queued_direction
 fist.z_index=12
 owner_body.add_child(fist)

func punch() -> void:
 if owner_body==null or owner_body.dead or owner_body.injured_mode or not InputContextManager.gameplay_enabled(): return
 if firing_active>0 and last_action_is_punch:
  punch_buffer_left=0.3
  return
 if punch_cooldown>0: return
 if owner_body.thunder.is_active or owner_body.combat.attack_active>0: return
 if firing_active>0 and not last_action_is_punch: return
 if owner_body.combat.preparing_spatial:
  owner_body.combat.spatial_preparation_changed.emit(false)
  owner_body.combat.preparing_spatial=false
  owner_body.combat.spatial_cut_pending=false
  owner_body.combat.strike_pending=false
  owner_body.combat.attack_active=0
 var runtime:Node=owner_body.get_meta("lum_runtime",null)
 if runtime!=null: runtime.cancel_preparation()
 if shot_queued: return
 if owner_body.acrobatics.ledge_hanging: owner_body.acrobatics.release_ledge()
 if punch_combo_reset<=0: punch_combo_index=0
 punch_combo_index=(punch_combo_index%3)+1
 punch_combo_reset=PUNCH_COMBO_WINDOW
 punch_cooldown=PUNCH_COOLDOWN
 firing_active=PUNCH_ANIMATION_TIME
 last_action_is_punch=true
 queued_direction=Vector2(float(facing_provider.facing),0)
 last_shot_direction=queued_direction
 punch_contact_pending=true
 var katana_damage:=(3.0 if owner_body.has_tattoo_ability("katana") else 2.0) if punch_combo_index==3 else 1.0
 punch_damage=katana_damage*0.30*_power("damage_multiplier")
 punch_size=Vector2(104,72) if punch_combo_index==3 else Vector2(86,62)
 punch_forward=62.0 if punch_combo_index==3 else 50.0
 var fist:=EnergyFist.new()
 fist.aim=queued_direction
 fist.z_index=12
 owner_body.add_child(fist)
 if owner_body.animation!=null:
  owner_body.animation.update_for_state(Player2D.State.PISTOL_ATTACK,true)

func _apply_punch_on_contact_frame() -> void:
 if not punch_contact_pending or owner_body==null or owner_body.sprite==null: return
 var sprite:=owner_body.sprite
 if sprite.animation!=&"punch":
  punch_contact_pending=false
  return
 if sprite.frame<PUNCH_CONTACT_FRAME: return
 punch_contact_pending=false
 muzzle_flash_active=0.07
 _hit_enemies_and_pushables()

func _hit_enemies_and_pushables() -> void:
 var radius_scale:=_power("radius_multiplier")
 var shape:=RectangleShape2D.new()
 shape.size=punch_size*radius_scale
 var query:=PhysicsShapeQueryParameters2D.new()
 query.shape=shape
 query.transform=Transform2D(0.0,owner_body.global_position+Vector2(float(facing_provider.facing)*punch_forward*radius_scale,-27.0))
 query.exclude=[owner_body.get_rid()]
 query.collide_with_areas=true
 query.collide_with_bodies=true
 var affected:={}
 var hits:=0
 for hit in owner_body.get_world_2d().direct_space_state.intersect_shape(query,24):
  var target:=hit.get("collider") as Node
  if target==null or affected.has(target.get_instance_id()) or not target is Node2D: continue
  affected[target.get_instance_id()]=true
  var hit_target:=false
  if not owner_body.combat._target_visible(target): continue
  var live_enemy:=target.has_method("take_damage")
  if live_enemy:
   target.take_damage(punch_damage,owner_body)
   hits+=1
   hit_target=true
  if target.has_method("apply_melee_impulse"):
   target.apply_melee_impulse(owner_body.global_position,240.0 if punch_combo_index<3 else 360.0)
   if not live_enemy: hits+=1
   hit_target=true
  if target.has_method("reflect_from_player"):
   target.reflect_from_player(owner_body,float(facing_provider.facing))
   hits+=1
   hit_target=true
  if hit_target: _spawn_punch_impact(target.global_position,false)
 if hits==0:
  _spawn_punch_impact(owner_body.global_position+Vector2(float(facing_provider.facing)*punch_forward,-27),true)

func _spawn_punch_impact(at: Vector2, missed: bool) -> void:
 var effect:=IMPACT_VFX_SCRIPT.new() as CombatImpactVFX
 effect.setup(CombatImpactVFX.Kind.MISS if missed else CombatImpactVFX.Kind.HIT,float(facing_provider.facing))
 owner_body.get_tree().current_scene.add_child(effect)
 effect.global_position=at
 if not missed:
  var camera:=owner_body.get_node_or_null("Camera2D") as PlayerCamera
  if camera!=null: camera.add_impact_shake(3.0,0.07)

func _fire_on_muzzle_frame() -> void:
 if not shot_queued or owner_body==null or release_left>0: return
 shot_queued=false
 muzzle_flash_active=0.07
 var bullet:=BULLET_SCRIPT.new() as Bullet2D
 bullet.direction=queued_direction
 bullet.owner_player=owner_body
 bullet.explosive=queued_explosive or owner_body.neon.is_flying()
 var damage_scale:=_power("damage_multiplier")
 var radius_scale:=_power("radius_multiplier")
 bullet.damage=maxi(1,roundi(damage_scale))
 bullet.explosion_damage=maxi(2,roundi(2*damage_scale))
 bullet.explosion_radius*=radius_scale
 owner_body.get_parent().add_child(bullet)
 bullet.global_position=_muzzle_global_position(queued_direction)

func _muzzle_global_position(_aim_direction: Vector2) -> Vector2:
 # Start at the body/hand, never beyond a nearby wall.
 return owner_body.global_position+Vector2(float(facing_provider.facing)*12,-34)

func _power(method: String) -> float:
 if owner_body.neon.has_method(method): return float(owner_body.neon.call(method))
 return (4.0 if method=="damage_multiplier" else 2.0) if owner_body.neon.is_flying() else 1.0

func _get_aim_direction() -> Vector2:
 var facing:=float(facing_provider.facing)
 var vertical:=float(Input.is_action_pressed("move_down"))-float(Input.is_action_pressed("aim_up"))
 if not is_zero_approx(vertical):
  var horizontal:=Input.get_axis("move_left","move_right")
  return Vector2(horizontal,vertical).normalized()
 var origin:=_muzzle_global_position(Vector2.RIGHT)
 var forward:=Vector2(facing,0)
 var best: Node2D
 var best_angle:=ASSIST_ANGLE
 var best_distance:=INF
 for group in ["damageable","enemies"]:
  for candidate in owner_body.get_tree().get_nodes_in_group(group):
   if not candidate is Node2D or candidate==owner_body or not candidate.has_method("take_damage") or not candidate.can_process() or candidate.is_queued_for_deletion(): continue
   if candidate.has_method("lum_capabilities") and "enemy" not in candidate.lum_capabilities(): continue
   var health: Variant=candidate.get("health")
   if (health is int or health is float) and float(health)<=0: continue
   var point: Vector2=candidate.global_position+Vector2(0,-24)
   var offset:=point-origin
   var distance:=offset.length()
   if offset.x*facing<=0 or distance>ASSIST_REACH: continue
   var angle:=absf(forward.angle_to(offset))
   if angle>best_angle or (is_equal_approx(angle,best_angle) and distance>=best_distance): continue
   if not _visible(candidate,origin,point): continue
   best=candidate
   best_angle=angle
   best_distance=distance
 return (best.global_position+Vector2(0,-24)-origin).normalized() if best!=null else forward

func _visible(target: Node2D, origin: Vector2, point: Vector2) -> bool:
 var query:=PhysicsRayQueryParameters2D.create(origin,point)
 query.exclude=[owner_body.get_rid()]
 query.collide_with_areas=true
 var hit:=owner_body.get_world_2d().direct_space_state.intersect_ray(query)
 return hit.is_empty() or hit.collider==target

func start_reload() -> void:
 force_reload()
func force_reload() -> void:
 reload_left=0
 ammo=magazine_size
 ammo_changed.emit(ammo,magazine_size)
