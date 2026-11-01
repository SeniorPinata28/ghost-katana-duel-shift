class_name LumAbilityEffect
extends Node2D

const INTERACTION=preload("res://scripts/abilities/world_interaction.gd")
var radius_scale:=1.0
var runtime: Node
var data: Dictionary
var config: Dictionary
var hero: Player2D
var direction:=1.0
var end_point:=Vector2.ZERO
var left:=0.0
var delay_left:=0.0
var hit_ids: Dictionary={}
var triggered:=false
var body: StaticBody2D
var action: String
var hit_flash:=0.0
var serial:=0
var durability:=0

func _ready() -> void:
 data=data.duplicate(true)
 if is_instance_valid(hero) and hero.neon.is_flying():
  radius_scale=float(hero.neon.call("radius_multiplier")) if hero.neon.has_method("radius_multiplier") else 2.0
  var power: float=float(hero.neon.call("damage_multiplier")) if hero.neon.has_method("damage_multiplier") else 4.0
  if data.has("damage"): data.damage=roundi(float(data.damage)*power)
  if data.has("impulse"): data.impulse=float(data.impulse)*power
  if data.has("radius"): data.radius=float(data.radius)*radius_scale
 left=float(data.seconds)
 durability=int(config.power)*2
 delay_left=0.8 if config.modifier=="delay" else (0.5 if config.modifier=="trap" else 0.0)
 action=str(config.action)
 if action=="barrier":
  body=StaticBody2D.new()
  body.collision_layer=1
  body.collision_mask=1
  var collider:=CollisionShape2D.new()
  var shape:=RectangleShape2D.new()
  shape.size=Vector2(10*radius_scale,(80+20*int(config.range))*radius_scale)
  collider.shape=shape
  collider.position=Vector2(0,30-shape.size.y/2)
  body.add_child(collider)
  add_child(body)
  body.process_mode=Node.PROCESS_MODE_INHERIT
 z_index=15

func _physics_process(delta: float) -> void:
 if not is_instance_valid(hero) or hero.dead:
  queue_free()
  return
 if not InputContextManager.gameplay_enabled(): return
 if delay_left>0:
  if body!=null: body.get_child(0).set_deferred("disabled",true)
  delay_left-=delta
  queue_redraw()
  return
 if body!=null: body.get_child(0).set_deferred("disabled",false)
 left-=delta
 hit_flash=maxf(0,hit_flash-delta)
 if left<=0:
  if not triggered and action not in ["guard","barrier"] and serial==runtime.serial:
   runtime.notify("Эффект завершён: подходящие цели не пересекли область")
  queue_free()
  return
 if action=="guard": global_position=hero.global_position+Vector2(0,-34)
 if action in ["cut","snare","impulse","reflect","dampen","toggle","repair","jam"]:
  for candidate in runtime.candidates():
   if hit_ids.size()>=64: break
   var destructible:bool=candidate.has_method("lum_capabilities") and "destructible" in candidate.lum_capabilities()
   if not INTERACTION.compatible(candidate,str(config.target),hero) and not (action=="cut" and destructible): continue
   if hit_ids.has(candidate.get_instance_id()) or not INTERACTION.supports(candidate,action): continue
   var target_point:Vector2=INTERACTION.target_point(candidate)
   if not contains_point(target_point): continue
   if not runtime._visible_target(global_position,candidate): continue
   # A trap waits for first compatible contact; each effect touches each target once.
   if INTERACTION.apply(candidate,action,data,hero,direction):
    hit_ids[candidate.get_instance_id()]=true
    triggered=true
    hit_flash=0.12
    runtime.effect_hit.emit(serial,candidate,action)
    runtime.notify("%s → %d целей" % [runtime.RULES.OPERATIONS[action].name,hit_ids.size()])
 if triggered and (config.modifier=="trap" or action in ["impulse","toggle","repair","jam","reflect"]): left=minf(left,0.16)
 queue_redraw()

func contains_point(point: Vector2) -> bool:
 var a:=global_position
 if config.form=="sphere": return point.distance_to(a)<=float(data.radius)
 if config.form=="point": return point.distance_to(a)<=40*radius_scale
 return Geometry2D.get_closest_point_to_segment(point,a,end_point).distance_to(point)<28*radius_scale

func _draw() -> void:
 var colors: Dictionary={"space":Color("8aeaff"),"kinetic":Color("ffce72"),"mechanics":Color("78edb7"),"protection":Color("c4a0ff")}
 var color: Color=colors.get(config.principle,Color.WHITE)
 color.a=clampf(left/0.5,0.15,1) if left<0.5 else 1.0
 if delay_left>0: color.a=0.35+sin(delay_left*20)*0.15
 if hit_flash>0: color=Color.WHITE
 if action=="barrier":
  var height: float=(80+20*int(config.range))*radius_scale
  draw_rect(Rect2(-6,30-height,12,height),Color(color,0.28))
  draw_rect(Rect2(-6,30-height,12,height),color,false,3)
  draw_string(ThemeDB.fallback_font,Vector2(-30,22-height),"БАРЬЕР %d" % durability,HORIZONTAL_ALIGNMENT_LEFT,-1,14,color)
 elif action=="guard":
  draw_arc(Vector2.ZERO,44*radius_scale,0,TAU,32,color,3,true)
  draw_string(ThemeDB.fallback_font,Vector2(-30,-55),"ЩИТ ×%d" % runtime.guard_charges,HORIZONTAL_ALIGNMENT_LEFT,-1,15,color)
 elif config.form=="sphere":
  draw_circle(Vector2.ZERO,float(data.radius),Color(color,0.10))
  draw_arc(Vector2.ZERO,float(data.radius),0,TAU,32,color,3,true)
 elif config.form=="beam":
  draw_line(Vector2.ZERO,end_point-global_position,Color("16273b"),10)
  draw_line(Vector2.ZERO,end_point-global_position,color,3,true)
 else:
  draw_arc(Vector2.ZERO,22*radius_scale,0,TAU,24,color,3,true)
 if action=="snare":
  for x in [-18,0,18]: draw_line(Vector2(x,-24),Vector2(x,24),color,2)
  for y in [-18,0,18]: draw_line(Vector2(-24,y),Vector2(24,y),color,2)
 elif action=="impulse":
  for x in [0,20,40]:
   var p:=Vector2(direction*x,0)
   draw_line(p+Vector2(-direction*12,-14),p,color,3)
   draw_line(p+Vector2(-direction*12,14),p,color,3)
 elif action=="reflect":
  draw_arc(Vector2.ZERO,32,-1.3,1.3,20,color,4)
  draw_line(Vector2(16,-20),Vector2(-10,-20),color,3)
 elif action=="dampen":
  for x in [-20,0,20]: draw_line(Vector2(x,-20),Vector2(x,20),color,4)
 elif action in ["toggle","repair","jam"]:
  draw_line(Vector2(-12,0),Vector2(12,0),color,4)
  if action!="jam": draw_line(Vector2(0,-12),Vector2(0,12),color,4)
  else: draw_line(Vector2(-14,-14),Vector2(14,14),color,4)
 if config.modifier=="trap":
  draw_circle(Vector2.ZERO,5,color)
  draw_string(ThemeDB.fallback_font,Vector2(-45,-40),"ГОТОВИТСЯ" if delay_left>0 else "ЛОВУШКА",HORIZONTAL_ALIGNMENT_LEFT,-1,13,color)
