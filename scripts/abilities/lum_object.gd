class_name LumInteractiveObject
extends CharacterBody2D

@export var kind := "crate"
var health := 4.0
var active := false
var repaired := false
var jam_left := 0.0
var snare_left := 0.0
var impulse_x := 0.0
var home := Vector2.ZERO
var hits: Dictionary = {}
var session_id := ""
var feedback_left:=0.0
var feedback_text:=""
var feedback_color:=Color.WHITE
var max_health:=4
var impact_left:=0.0
var impact_source: Player2D
var impact_hit_ids: Dictionary={}
var vortex_held := false

func show_result(text: String, color:=Color("8aeaff")) -> void:
 feedback_text=text
 feedback_left=1.5
 feedback_color=color
 queue_redraw()

func _ready() -> void:
 home=position
 add_to_group("lum_interactable")
 if kind=="crate":
  add_to_group("gravity_objects")
  add_to_group("vortex_small_objects")
  add_to_group("blast_pushable")
 if kind in ["target","crate","guard"]: add_to_group("damageable")
 collision_layer=1
 collision_mask=1
 var collider:=CollisionShape2D.new()
 var shape:=RectangleShape2D.new()
 shape.size=Vector2(30,48) if kind!="gate" else Vector2(24,180)
 collider.shape=shape
 collider.position=Vector2(0,-shape.size.y/2)
 add_child(collider)
 queue_redraw()

func lum_capabilities() -> Array:
 match kind:
  "crate": return ["movable","damage","impulse","snare","dampen"]
  "target","guard": return ["enemy","damage","impulse","snare","dampen"]
  "device": return ["device","toggle","repair","jam"]
  "projectile": return ["projectile","reflect","dampen"]
 return []

func lum_apply(operation: String, data: Dictionary, source: Player2D, direction: float) -> bool:
 match operation:
  "cut":
   if kind not in ["crate","target","guard"]: return false
   health=maxf(0,health-float(data.damage))
   hits["cut"]=true
  "impulse":
   if kind not in ["crate","target","guard"]: return false
   impulse_x=direction*float(data.impulse)
   hits["impulse"]=true
   impact_left=1.0
   impact_source=source
   impact_hit_ids.clear()
  "snare":
   if kind not in ["crate","target","guard"]: return false
   snare_left=maxf(snare_left,float(data.seconds)*(0.5+0.25*float(data.config.power)))
  "toggle":
   if kind!="device" or jam_left>0: return false
   active=not active
   hits["toggle"]=true
  "repair":
   if kind!="device" or repaired: return false
   repaired=true
   active=true
   hits["repair"]=true
  "jam":
   if kind!="device": return false
   jam_left=float(data.seconds)
   hits["jam"]=true
  "dampen":
   if kind not in ["crate","projectile"]: return false
   if absf(impulse_x)<1: return false
   impulse_x*=maxf(0,1-float(data.config.power)/3.0)
   hits["dampen"]=true
  "reflect":
   if kind!="projectile": return false
   impulse_x=direction*float(data.impulse)
   hits["reflect"]=true
  _: return false
 show_result({"cut":"−%d HP" % int(data.damage),"impulse":"ИМПУЛЬС →","snare":"УДЕРЖАНИЕ","toggle":"ВКЛ" if active else "ВЫКЛ","repair":"ПОЧИНЕНО → ВКЛ","jam":"ЗАГЛУШЕНО","dampen":"ТОРМОЖЕНИЕ","reflect":"ВОЗВРАТ ВРАГУ"}.get(operation,operation))
 return true

func take_damage(amount: float, _source: Node=null) -> void:
 if kind not in ["crate","target","guard"]: return
 health=maxf(0,health-amount)
 hits["melee"]=true
 show_result("−%.1f HP" % amount,Color("ffcb72"))

func apply_melee_impulse(origin: Vector2, force: float) -> void:
 impulse_x=signf(global_position.x-origin.x)*force

func _physics_process(delta: float) -> void:
 if kind not in ["crate","guard","projectile","target"]: return
 if vortex_held:
  velocity=Vector2.ZERO
  return
 snare_left=maxf(0,snare_left-delta)
 velocity.x=impulse_x if snare_left<=0 else 0.0
 velocity.y=minf(700,velocity.y+1500*delta)
 move_and_slide()
 impact_left=maxf(0,impact_left-delta)
 if kind=="crate" and impact_left>0 and absf(impulse_x)>120:
  for index in get_slide_collision_count():
   var target:=get_slide_collision(index).get_collider()
   if target!=null and target.has_method("take_damage") and not impact_hit_ids.has(target.get_instance_id()):
    impact_hit_ids[target.get_instance_id()]=true
    target.take_damage(2,impact_source)
    show_result("УДАР ГРУЗОМ",Color("ffce72"))
 if is_on_wall(): impulse_x=0
 impulse_x=move_toward(impulse_x,0,260*delta)
 if position.y>650:
  position=home
  velocity=Vector2.ZERO
 jam_left=maxf(0,jam_left-delta)

func _process(delta: float) -> void:
 if feedback_left>0:
  feedback_left=maxf(0,feedback_left-delta)
  queue_redraw()
 if kind=="device":
  jam_left=maxf(0,jam_left-delta)
  queue_redraw()

func _draw() -> void:
 var color:=Color("db9651")
 if kind=="target": color=Color("ff7790")
 if kind=="guard": color=Color("c75b8c")
 if kind=="device": color=Color("69dacf") if active and jam_left<=0 else Color("747b9c")
 if kind=="projectile": color=Color("fbea79")
 if health<=0: color=Color("505869")
 if snare_left>0: color=Color("b291ff")
 draw_rect(Rect2(-15,-48,30,48),color)
 draw_rect(Rect2(-15,-48,30,48),Color.WHITE,false,2)
 draw_line(Vector2(-12,-43),Vector2(12,-5),Color("202337"),2)
 var font:=ThemeDB.fallback_font
 var hero:=get_tree().get_first_node_in_group("player") as Node2D
 var nearby:=hero!=null and global_position.distance_to(hero.global_position)<180.0
 if nearby:
  var label: String={"crate":"ГРУЗ","target":"МИШЕНЬ","guard":"СТРАЖ","device":"УЗЕЛ","projectile":"СНАРЯД"}.get(kind,kind)
  draw_string(font,Vector2(-32,-58),label,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color(1,1,1,0.78))
 if snare_left>0: draw_arc(Vector2(0,-24),35,0,TAU,24,Color("c4a0ff"),3)
 if feedback_left>0: draw_string(font,Vector2(-38,-76-(1.5-feedback_left)*10),feedback_text,HORIZONTAL_ALIGNMENT_CENTER,76,11,feedback_color)
