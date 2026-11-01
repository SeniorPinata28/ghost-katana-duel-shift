extends Node
# Ordinary UI/mobile input; does not set hero position, resources, state or call casts.
var checks:Array=[]
var city:Node2D
var hero:Player2D
var mobile:MobileControls
var shots:Array=[]
var output:="user://hero003-input.json"
func frames(n:int)->void:
 for i in n:
  await get_tree().physics_frame
  await get_tree().process_frame
func check(ok:bool,label:String)->void:
 checks.append({"pass":ok,"check":label})
 print(("PASS " if ok else "FAIL ")+label)
func finger(point:Vector2,pressed:bool,index:=8)->void:
 var e:=InputEventScreenTouch.new()
 e.position=point
 e.index=index
 e.pressed=pressed
 get_viewport().push_input(e,true)
func tap_button(b:Button)->void:
 var p:=b.get_global_rect().get_center()
 finger(p,true)
 await frames(2)
 finger(p,false)
 await frames(16)
func action_point(action:String)->Vector2:
 for spec in mobile.button_specs:
  if spec.action==action: return spec.center
 return Vector2(-999,-999)
func tap_action(action:String)->void:
 var p:=action_point(action)
 finger(p,true,9)
 await frames(2)
 finger(p,false,9)
 await frames(8)
func observe_node(n:Node)->void:
 if n is Bullet2D:
  # Capture configured shot data; creation observed without injecting a fixture.
  shots.append({"damage":n.damage,"radius":n.explosion_radius,"explosive":n.explosive})
func _ready()->void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--test-output="): output=arg.trim_prefix("--test-output=")
 SaveManager.reset_save()
 SaveManager.save_game()
 city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
 add_child(city)
 await frames(25)
 hero=city.player
 mobile=city.get_node("MobileControls")
 var instance:=hero.get_instance_id()
 var disk:=FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
 await tap_button(city.test_room.launcher)
 check(city.test_room.active and SaveManager.test_session_active,"Touch entry enables isolated developer test")
 check(get_tree().get_nodes_in_group("player").size()==1 and hero.get_instance_id()==instance,"One original Player")
 var separate_jump:=false
 for spec in mobile.button_specs:
  if spec.action=="jump": separate_jump=true
 check(not separate_jump and action_point("aim_up").x>0,"Up replaces separate jump touch action")
 var down:=action_point("move_down")
 finger(down,true,9)
 await frames(8)
 check(hero.crouch.is_crouching and hero.get_node("CollisionShape2D").shape.height<=40,"Down crouches before choosing any tattoo")
 finger(down,false,9)
 await frames(8)
 check(not hero.crouch.is_crouching,"Releasing down restores standing")
 var floor_y:=hero.global_position.y
 finger(action_point("aim_up"),true,9)
 await frames(5)
 check(hero.global_position.y<floor_y-5 and not hero.is_on_floor(),"Up touch performs ordinary jump")
 finger(action_point("aim_up"),false,9)
 for i in 180:
  await frames(1)
  if hero.is_on_floor(): break
 check(hero.is_on_floor(),"Ordinary jump lands without relocation")
 get_tree().node_added.connect(observe_node)
 var ammo_before:=hero.weapon.ammo
 await tap_action("shoot")
 check(not shots.is_empty(),"Fist touch creates actual energy projectile")
 check(hero.weapon.ammo==ammo_before and hero.weapon.reload_left==0,"Energy attack needs neither ammunition nor reload")
 var base_damage:int=shots[-1].damage if not shots.is_empty() else 0
 var base_radius:float=shots[-1].radius if not shots.is_empty() else 0
 await frames(25)
 await tap_action("neon")
 check(hero.neon.is_flying(),"Neon touch enters flight")
 var flight_start:=hero.global_position
 finger(action_point("aim_up"),true,9)
 await frames(15)
 finger(action_point("aim_up"),false,9)
 check(hero.global_position.y<flight_start.y-20,"Up touch steers flight upward")
 var original:=mobile.joystick_origin
 finger(original,true,10)
 var drag:=InputEventScreenDrag.new()
 drag.index=10
 drag.position=original+Vector2(90,0)
 drag.relative=Vector2(90,0)
 get_viewport().push_input(drag,true)
 await frames(12)
 finger(drag.position,false,10)
 check(hero.velocity.x>0 and hero.global_position.x>flight_start.x+10,"Mobile stick accelerates horizontal flight")
 await frames(20)
 check(absf(hero.velocity.x)<20 and absf(hero.velocity.y)<20,"Released controls brake flight to hover")
 var count:=shots.size()
 await tap_action("shoot")
 check(shots.size()>count and shots[-1].damage>base_damage and shots[-1].radius>base_radius and shots[-1].explosive,"Neon fist has stronger damage and wider explosive area")
 await tap_action("neon")
 check(not hero.neon.is_flying(),"Second Neon touch exits flight")
 var return_button:Button
 for b in city.test_room.buttons:
  if b.text.begins_with("ВЕРНУТЬСЯ В ИГРУ"): return_button=b
 await tap_button(return_button)
 check(not SaveManager.test_session_active and not city.test_room.active,"Return removes test session barrier")
 check(hero.get_instance_id()==instance and get_tree().get_nodes_in_group("player").size()==1,"Return keeps one Player")
 check(FileAccess.get_file_as_string(SaveManager.SAVE_PATH)==disk,"Story disk unchanged after hero mechanics test")
 var failed:int=checks.filter(func(c):return not c.pass).size()
 var f:=FileAccess.open(output,FileAccess.WRITE)
 f.store_string(JSON.stringify({"total":checks.size(),"failed":failed,"checks":checks,"shots":shots,"method":"ScreenTouch/ScreenDrag; no hero state/position assignment or direct cast invocation","limitations":"Linux headless, not real iPad or visual judgement"},"  "))
 get_tree().quit(1 if failed else 0)
