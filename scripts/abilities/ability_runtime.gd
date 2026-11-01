class_name LumAbilityRuntime
extends Node2D

const RULES=preload("res://scripts/abilities/ability_rules.gd")
const EFFECT=preload("res://scripts/abilities/ability_effect.gd")
const BRIDGE=preload("res://scripts/abilities/lum_bridge.gd")
const INTERACTION=preload("res://scripts/abilities/world_interaction.gd")
signal cast_confirmed(config: Dictionary)
signal cast_failed(reason: String)
signal effect_hit(serial: int, target: Node, operation: String)
var city: Node2D
var hero: Player2D
var selected:=-1
var test_config: Dictionary={}
var effects: Array=[]
var pending: Dictionary={}
var preparation:=0.0
var cooldown:=0.0
var dash_left:=0.0
var dash_direction:=1.0
var serial:=0
var trial_charge:=100.0
var message:=""
var message_left:=0.0
var guard_charges:=0

func setup(level: Node2D, player: Player2D) -> void:
 city=level
 hero=player
 process_priority=20
 hero.set_meta("lum_runtime",self)
 city.room_manager.room_transitioned.connect(_on_transition)
 SaveManager.game_loaded.connect(_on_loaded)

func candidates() -> Array[Node2D]:
 var result: Array[Node2D]=[]
 var seen: Dictionary={}
 for group in ["lum_interactable","damageable"]:
  for node in get_tree().get_nodes_in_group(group):
   if node is Node2D and not seen.has(node.get_instance_id()) and node.is_inside_tree() and node.can_process():
    seen[node.get_instance_id()]=true
    result.append(node)
 return result

func sandbox() -> bool:
 return city.room_manager.room_id in ["lab","hero_test"]

func equipped() -> Dictionary:
 return test_config.duplicate(true) if hero!=null and hero.developer_test_mode and not test_config.is_empty() else TattooManager.slot_config(selected)

func _physics_process(delta: float) -> void:
 cooldown=maxf(0,cooldown-delta)
 message_left=maxf(0,message_left-delta)
 for i in range(effects.size()-1,-1,-1):
  if not is_instance_valid(effects[i]) or effects[i].is_queued_for_deletion(): effects.remove_at(i)
 if hero.dead or not InputContextManager.gameplay_enabled():
  cancel_preparation()
  return
 if not pending.is_empty():
  if Input.is_action_just_pressed("shoot") or Input.is_action_just_pressed("attack"):
   cancel_preparation()
   notify("Подготовка отменена; заряд сохранён")
  else:
   preparation-=delta
   if preparation<=0:
    var config:=pending.duplicate(true)
    cancel_preparation()
    execute(config)
 if dash_left>0:
  dash_left-=delta
  hero.velocity.x=dash_direction*float(get_meta("dash_force",680.0))
 var c:=equipped()
 if selected>=0 and not c.is_empty():
  var trigger:=Input.is_action_just_released("spatial_cut") if c.get("activation")=="release" else Input.is_action_just_pressed("spatial_cut")
  if trigger: request_cast(c)
 queue_redraw()

func request_cast(config: Dictionary) -> bool:
 if not InputContextManager.gameplay_enabled() or hero.dead or hero.injured_mode: return fail("Сейчас способность недоступна")
 if config.get("action")=="thunder_katana":
  if hero.thunder.try_activate():
   cast_confirmed.emit(config)
   notify("Громовая катана · до 3 целей · без расхода заряда")
   return true
  return fail(hero.thunder.last_error)
 if hero.thunder.is_active: return fail("Дождитесь завершения Громовой катаны")
 if cooldown>0 or not pending.is_empty() or hero.combat.attack_active>0 or hero.weapon.firing_active>0: return fail("Дождитесь готовности")
 if config.get("action")=="lum_bridge": return _cast_bridge(config)
 var compiled:=RULES.compile(config,TattooManager.lab_principles())
 if not compiled.ok: return fail("; ".join(compiled.errors))
 if not LumManager.has_neon_access(): return fail("Нет связи с Люмом")
 if available_charge()<float(compiled.cost): return fail("Недостаточно заряда: нужно %d" % compiled.cost)
 pending=config.duplicate(true)
 preparation=0.22
 hero.combat.spatial_preparation_changed.emit(true)
 return true

func _cast_bridge(config: Dictionary) -> bool:
 if not hero.developer_test_mode: return fail("Люм-мост пока доступен только в тестовом режиме")
 var previous: Node
 for effect in effects:
  if is_instance_valid(effect) and not effect.is_queued_for_deletion() and effect.action=="bridge": previous=effect
 if effects.size()-(1 if is_instance_valid(previous) else 0)>=4: return fail("Уже поддерживаются четыре эффекта; заряд сохранён")
 var checked: Dictionary=BRIDGE.placement(hero,previous)
 if not checked.ok: return fail(str(checked.reason))
 if available_charge()<BRIDGE.COST: return fail("Недостаточно заряда: нужно 20; заряд сохранён")
 if hero.developer_unlimited: pass
 elif sandbox(): trial_charge-=BRIDGE.COST
 else:
  if not LumManager.spend_charge(BRIDGE.COST): return fail("Недостаточно заряда; заряд сохранён")
  SaveManager.save_game()
 var bridge:=BRIDGE.new()
 bridge.hero=hero
 add_child(bridge)
 bridge.global_position=checked.center
 effects.append(bridge)
 if is_instance_valid(previous):
  effects.erase(previous)
  previous.queue_free()
 cooldown=0.4
 cast_confirmed.emit(config)
 notify("Люм-мост · ПРОТОТИП · 4 секунды · прыгните на опору · "+("без расхода" if hero.developer_unlimited else "−20 заряда"))
 return true

func execute(config: Dictionary) -> bool:
 var checked:=RULES.compile(config,TattooManager.lab_principles())
 if not checked.ok or hero.dead or not InputContextManager.gameplay_enabled(): return fail("Сборка недоступна")
 if effects.size()>=4: return fail("Уже поддерживаются четыре эффекта")
 checked.reach=float(checked.reach)*hero.neon.radius_multiplier()
 var action:=str(config.action)
 var direction:=float(hero.movement.facing)
 var start:=hero.global_position+Vector2(direction*18,-32)
 var finish:=start+Vector2(direction*float(checked.reach),0)
 var ray:=PhysicsRayQueryParameters2D.create(start,finish)
 var exclude: Array[RID]=[hero.get_rid()]
 for candidate in candidates():
  if candidate is CollisionObject2D:
   if candidate.has_method("lum_capabilities") and "destructible" in candidate.lum_capabilities(): continue
   exclude.append(candidate.get_rid())
 ray.exclude=exclude
 ray.hit_from_inside=true
 var hit:=hero.get_world_2d().direct_space_state.intersect_ray(ray)
 if not hit.is_empty(): finish=hit.position-Vector2(direction*3,0)
 if action=="step":
  var origin:=hero.global_position
  var distance:=float(checked.reach)
  var found:=Vector2.ZERO
  for offset in range(int(distance),29,-8):
   var destination:=origin+Vector2(direction*offset,0)
   if not _body_path_clear(origin,destination): continue
   found=destination
   break
  if found==Vector2.ZERO: return fail("Нет свободного места для шага; заряд сохранён")
  finish=found
 elif config.form=="beam" and action!="cut" and start.distance_to(finish)<8:
  return fail("Стена слишком близко; заряд сохранён")
 var center:=start
 if action=="barrier": center=hero.global_position+Vector2(direction*76,-32)
 if action=="barrier" and not _barrier_clear(center,config): return fail("Барьер пересекает препятствие")
 if config.target=="self": center=hero.global_position+Vector2(0,-34)
 if config.form=="point" and config.target!="self" and config.target!="world":
  var nearest: Node2D=null
  var best:=float(checked.reach)
  for candidate in candidates():
   if not INTERACTION.compatible(candidate,str(config.target),hero) or not INTERACTION.supports(candidate,action): continue
   var offset:=candidate.global_position-hero.global_position
   if offset.x*direction < -15 or absf(offset.y)>100*hero.neon.radius_multiplier(): continue
   var dist:=offset.length()
   if dist<best and _visible_target(start,candidate):
    nearest=candidate
    best=dist
  if nearest!=null and action=="repair" and "repaired" in nearest and bool(nearest.get("repaired")): return fail("Механизм уже исправен; заряд сохранён")
  if nearest!=null and action=="toggle" and "jam_left" in nearest and float(nearest.get("jam_left"))>0: return fail("Механизм временно остановлен; заряд сохранён")
  if nearest==null and config.modifier!="trap": return fail("Нет подходящей цели перед героем; заряд сохранён")
  center=INTERACTION.target_point(nearest) if nearest!=null else hero.global_position+Vector2(direction*120,-32)
 elif config.form=="sphere" and config.target!="self": center=start+Vector2(direction*minf(70,start.distance_to(finish)),0)
 if available_charge()<float(checked.cost): return fail("Недостаточно заряда")
 if hero.developer_test_mode and hero.developer_unlimited: pass
 elif sandbox(): trial_charge-=float(checked.cost)
 else:
  if not LumManager.spend_charge(float(checked.cost)): return fail("Недостаточно заряда")
  SaveManager.save_game()
 if action in ["step","dash"]:
  var trace:=preload("res://scripts/abilities/ability_motion_trace.gd").new()
  trace.set_meta("lum_visual",true)
  trace.from_point=hero.global_position+Vector2(0,-34)
  trace.to_point=finish+Vector2(0,-34)
  trace.hero=hero
  trace.dash=action=="dash"
  add_child(trace)
 if action=="step":
  hero.acrobatics.release_ledge()
  hero.global_position=finish
 elif action=="dash":
  dash_left=0.12+0.04*float(config.duration)
  set_meta("dash_force",(350.0+80.0*float(config.range)+50.0*float(config.power))*hero.neon.radius_multiplier())
  dash_direction=direction
  hero.velocity.x=direction*680
 else:
  var effect:=EFFECT.new()
  effect.runtime=self
  effect.hero=hero
  effect.config=config.duplicate(true)
  effect.data=checked
  effect.direction=direction
  serial+=1
  effect.serial=serial
  add_child(effect)
  effect.global_position=center
  effect.end_point=finish
  effects.append(effect)
  if action=="guard": guard_charges=int(config.power)
 cooldown=0.45
 cast_confirmed.emit(config)
 notify("%s · %s" % [str(RULES.OPERATIONS[action].name)+(" · ожидает цель" if action in ["cut","snare","reflect","dampen"] else ""),"без расхода" if hero.developer_test_mode and hero.developer_unlimited else "−%d заряда" % checked.cost])
 return true

func _visible_target(start: Vector2, target: Node2D) -> bool:
 var target_point:Vector2=INTERACTION.target_point(target)
 var query:=PhysicsRayQueryParameters2D.create(start,target_point)
 var excluded: Array[RID]=[hero.get_rid()]
 for candidate in candidates():
  if candidate is CollisionObject2D:
   if candidate.has_method("lum_capabilities") and "destructible" in candidate.lum_capabilities(): continue
   excluded.append(candidate.get_rid())
 query.exclude=excluded
 var result:=hero.get_world_2d().direct_space_state.intersect_ray(query)
 return result.is_empty() or result.collider==target

func _body_path_clear(from: Vector2,to: Vector2) -> bool:
 var query:=PhysicsShapeQueryParameters2D.new()
 var shape:=CapsuleShape2D.new()
 shape.radius=18
 shape.height=66
 query.shape=shape
 query.transform=Transform2D(0,from+Vector2(0,-35))
 query.motion=to-from
 query.exclude=[hero.get_rid()]
 var fractions:=hero.get_world_2d().direct_space_state.cast_motion(query)
 return fractions[0]>=0.999

func _barrier_clear(point: Vector2, config: Dictionary={}) -> bool:
 var query:=PhysicsShapeQueryParameters2D.new()
 var shape:=RectangleShape2D.new()
 var height:float=(80+20*int(config.range)) if config.has("range") else 140.0
 shape.size=Vector2(12,height)*hero.neon.radius_multiplier()
 query.shape=shape
 query.transform=Transform2D(0,point+Vector2(0,30-shape.size.y*0.5))
 query.exclude=[hero.get_rid()]
 return hero.get_world_2d().direct_space_state.intersect_shape(query).is_empty()

func available_charge() -> float:
 if hero.developer_test_mode and hero.developer_unlimited: return 100.0
 return trial_charge if sandbox() else LumManager.local_charge

func absorb_hit() -> bool:
 for effect in effects:
  if is_instance_valid(effect) and effect.action=="guard" and effect.delay_left<=0 and guard_charges>0:
   guard_charges-=1
   if guard_charges==0: effect.queue_free()
   notify("Защита поглотила удар")
   return true
 return false

func fail(reason: String) -> bool:
 notify(reason)
 cast_failed.emit(reason)
 return false

func notify(text: String) -> void:
 message=text
 message_left=3.0

func cancel_preparation() -> void:
 if not pending.is_empty(): hero.combat.spatial_preparation_changed.emit(false)
 pending={}
 preparation=0

func clear_effects() -> void:
 for child in get_children():
  if child.has_meta("lum_visual"): child.queue_free()
 if is_instance_valid(hero) and hero.thunder!=null: hero.thunder.cancel()
 cancel_preparation()
 for effect in effects:
  if is_instance_valid(effect): effect.queue_free()
 effects.clear()
 guard_charges=0
 dash_left=0

func _on_transition(_from: String,to: String) -> void:
 clear_effects()
 if to=="lab": trial_charge=100

func _on_loaded() -> void:
 clear_effects()
 selected=-1

func _draw() -> void:
 if city!=null and city.room_manager.room_id=="city" and SaveManager.get_value("first_cut_mastered",false):
  draw_rect(Rect2(912,535,36,82),Color("71b3ac"),false,2)
  draw_string(ThemeDB.fallback_font,Vector2(860,525),"СЛУЖЕБНЫЙ ДВОР · E",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("a0e5de"))
 if pending.is_empty() or not is_instance_valid(hero): return
 var point:=to_local(hero.global_position+Vector2(0,-36))
 draw_arc(point,48,-PI,PI,24,Color("9cddff"),2,true)
 draw_line(point,point+Vector2(hero.movement.facing*90,0),Color("9cddff"),2)
