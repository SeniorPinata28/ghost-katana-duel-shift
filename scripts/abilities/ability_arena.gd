class_name LumAbilityArena
extends Node2D

const OBJECT=preload("res://scripts/abilities/lum_object.gd")
@export var room_id:="lab"
var objects: Dictionary={}
var gate: StaticBody2D
var gate_open:=false
var completed:=false
var solution:=""
var shot_left:=2.5
var bolts: Array=[]
var active_area:=false
var runtime: LumAbilityRuntime

func _ready() -> void:
 var marker:=Marker2D.new()
 marker.name="EntrySpawn"
 marker.position=Vector2(120,474)
 add_child(marker)
 _solid(Vector2(490,490),Vector2(980,32))
 _solid(Vector2(10,290),Vector2(20,400))
 _solid(Vector2(970,290),Vector2(20,400))
 reset_arena()

func _solid(point: Vector2,size_value: Vector2) -> StaticBody2D:
 var solid:=StaticBody2D.new()
 var collider:=CollisionShape2D.new()
 var shape:=RectangleShape2D.new()
 shape.size=size_value
 collider.shape=shape
 solid.position=point
 solid.add_child(collider)
 add_child(solid)
 return solid

func reset_arena() -> void:
 for object in objects.values():
  if is_instance_valid(object):
   remove_child(object)
   object.queue_free()
 objects.clear()
 if is_instance_valid(gate):
  remove_child(gate)
  gate.queue_free()
 gate=_solid(Vector2(680,384),Vector2(20,180))
 gate_open=false
 completed=false
 solution=""
 for spec in [["crate",350],["device",560],["guard",610],["target",230]]:
  var object:=OBJECT.new()
  object.kind=spec[0]
  object.name="Lab_"+str(spec[0])
  object.position=Vector2(spec[1],474)
  add_child(object)
  objects[spec[0]]=object
 if is_instance_valid(runtime):
  runtime.clear_effects()
  if room_id=="lab": runtime.trial_charge=100
 for bolt in bolts:
  if is_instance_valid(bolt): bolt.queue_free()
 bolts.clear()
 queue_redraw()

func interaction_at(hero: Player2D) -> String:
 var point:=to_local(hero.global_position)
 if point.distance_to(Vector2(100,474))<66: return "lab_exit"
 if point.distance_to(Vector2(880,474))<65: return "lab_record"
 return ""

func _physics_process(delta: float) -> void:
 if not active_area or runtime==null: return
 if objects.is_empty(): return
 var device: Node=objects.device
 var crate: Node=objects.crate
 var guard: Node=objects.guard
 if not gate_open:
  if device.active and device.jam_left<=0:
   open_gate("mechanics")
  elif absf(crate.position.x-480)<42:
   open_gate("kinetic")
  elif guard.health<=0:
   open_gate("space" if guard.hits.has("cut") else "katana")
 if InputContextManager.gameplay_enabled():
  shot_left-=delta
  if shot_left<=0 and guard.health>0 and device.jam_left<=0:
   shot_left=2.5
   var bolt:=OBJECT.new()
   bolt.kind="projectile"
   bolt.position=Vector2(605,445)
   add_child(bolt)
   bolt.collision_layer=0
   bolt.collision_mask=1
   bolt.impulse_x=-240
   bolt.set_meta("ttl",4.0)
   bolts.append(bolt)
 for i in range(bolts.size()-1,-1,-1):
  var bolt: Node2D=bolts[i]
  if not is_instance_valid(bolt):
   bolts.remove_at(i)
   continue
  var ttl: float=bolt.get_meta("ttl",4.0)-delta
  bolt.set_meta("ttl",ttl)
  if bolt.is_on_wall():
   for effect in runtime.effects:
    if is_instance_valid(effect) and effect.action=="barrier" and effect.global_position.distance_to(bolt.global_position+Vector2(0,-24))<90:
     effect.durability-=1
     if effect.durability<=0: effect.queue_free()
   bolt.impulse_x=0
  if ttl<0 or absf(bolt.impulse_x)<1:
   bolt.queue_free()
   bolts.remove_at(i)
   continue
  if bolt.global_position.distance_to(runtime.hero.global_position+Vector2(0,-28))<28:
   # Training pulses do not kill; yard pulses are real incoming attacks.
   if room_id=="lab":
    if not runtime.absorb_hit(): runtime.notify("Попадание учебного импульса; попробуйте защиту или отражение")
   else: runtime.hero.take_hit(-1)
   bolt.queue_free()
   bolts.remove_at(i)
 queue_redraw()

func open_gate(route: String) -> void:
 gate_open=true
 solution=route
 gate.get_child(0).set_deferred("disabled",true)
 queue_redraw()

func collect_record() -> bool:
 if not gate_open: return false
 completed=true
 if room_id=="yard":
  SaveManager.set_value("lab_yard_complete",true)
  var routes: Array=SaveManager.get_value("lab_yard_routes",[]).duplicate()
  if solution not in routes: routes.append(solution)
  SaveManager.set_value("lab_yard_routes",routes,true)
 queue_redraw()
 return true

func _draw() -> void:
 draw_rect(Rect2(0,80,981,410),Color("121c30"))
 var font:=ThemeDB.fallback_font
 for x in range(40,970,80): draw_line(Vector2(x,210),Vector2(x,474),Color("24324a"),1)
 draw_rect(Rect2(0,474,981,16),Color("465a70"))
 draw_rect(Rect2(438,470,84,4),Color("ffce72"))
 if not gate_open: draw_rect(Rect2(670,294,20,180),Color("cb6f9c"))
 else: draw_rect(Rect2(670,294,20,180),Color("294b53"),false,2)
 draw_circle(Vector2(880,425),18,Color("6ef0cb") if completed else Color("f1d889"))
 draw_string(font,Vector2(844,395),"E",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHITE)
 draw_string(font,Vector2(42,420),"E",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHITE)
 if completed: draw_string(font,Vector2(700,235),"✓",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("6ef0cb"))
