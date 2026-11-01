extends Node
# Integration bot: UI ScreenTouch and mobile stick only; no hero relocation/cast calls.
var checks: Array=[]
var output:="user://bots-input-walkthrough.json"
var city: Node2D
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
func tap(b:Button)->void:
 finger(b.get_global_rect().get_center(),true)
 await frames(2)
 finger(b.get_global_rect().get_center(),false)
 await frames(16)
func find_button(prefix:String)->Button:
 for b in city.test_room.buttons:
  if b.text.begins_with(prefix): return b
 return null
func _ready()->void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--test-output="): output=arg.trim_prefix("--test-output=")
 SaveManager.reset_save()
 SaveManager.save_game()
 city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
 add_child(city)
 await frames(25)
 var hero:Player2D=city.player
 var instance:=hero.get_instance_id()
 var disk:=FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
 await tap(city.test_room.launcher)
 check(city.test_room.active and SaveManager.test_session_active,"Touch opens integrated room with save barrier")
 check(hero.get_instance_id()==instance and get_tree().get_nodes_in_group("player").size()==1,"Same single Player after UI entry")
 await tap(find_button("ВЫБРАТЬ СПОСОБНОСТЬ"))
 check(city.test_room.palette.visible,"Touch opens ability palette")
 await tap(find_button("ГРОМОВАЯ"))
 check(city.ability_runtime.equipped().get("action")=="thunder_katana","Touch selects Thunder card")
 await tap(find_button("НАСТРОЙКИ ДВИЖЕНИЯ"))
 await tap(city.sandbox_controller.utility_buttons[0])
 await tap(find_button("ЗАКРЫТЬ НАСТРОЙКИ"))
 check(city.sandbox_controller.objects.size()==2,"Live targets created by on-screen button")
 var target:Node2D=city.sandbox_controller.objects[0]
 var start:=target.global_position
 await frames(20)
 check(target.global_position.distance_to(start)>1 and target.is_physics_processing(),"Live target actually moves before attack")
 var mobile:MobileControls=city.get_node("MobileControls")
 var origin:Vector2=mobile.joystick_origin
 var walking_start:=hero.global_position
 finger(origin,true,10)
 var drag:=InputEventScreenDrag.new()
 drag.index=10
 drag.position=origin+Vector2(90,0)
 drag.relative=Vector2(90,0)
 get_viewport().push_input(drag,true)
 for i in 120:
  await frames(1)
  if hero.global_position.distance_to(target.global_position)<190: break
 finger(drag.position,false,10)
 await frames(8)
 check(hero.global_position.x>walking_start.x+30,"Hero walks toward moving target through mobile stick")
 check(hero.global_position.distance_to(target.global_position)<250,"Ordinary movement reaches ability acquisition range")
 var prior:int=target.health
 var hit_data:Array=[]
 hero.thunder.target_hit.connect(func(t,amount):hit_data.append({"id":t.get_instance_id(),"amount":amount}))
 var ability_point:=Vector2.ZERO
 for spec in mobile.button_specs:
  if spec.action=="spatial_cut": ability_point=spec.center
 finger(ability_point,true,9)
 await frames(2)
 finger(ability_point,false,9)
 await frames(30)
 check(is_instance_valid(target) and target.health<prior and not hit_data.is_empty(),"Mobile ability button deals actual damage to moving target")
 check(not hero.thunder.is_active,"Chain ends and releases hero control")
 check(SaveManager.test_session_active and FileAccess.get_file_as_string(SaveManager.SAVE_PATH)==disk,"Story disk remains unchanged during test")
 await tap(find_button("ВЕРНУТЬСЯ В ИГРУ"))
 check(not city.test_room.active and not SaveManager.test_session_active and city.room_manager.room_id=="bedroom","Return button restores bedroom and removes write barrier")
 check(hero.get_instance_id()==instance and get_tree().get_nodes_in_group("player").size()==1,"Return preserves original single Player")
 check(FileAccess.get_file_as_string(SaveManager.SAVE_PATH)==disk,"Story save unchanged after UI exit")
 var failed:int=checks.filter(func(c):return not c.pass).size()
 var f:=FileAccess.open(output,FileAccess.WRITE)
 f.store_string(JSON.stringify({"total":checks.size(),"failed":failed,"checks":checks,"method":"ScreenTouch UI, mobile stick, moving sandbox actor; no hero position assignment or direct cast call","limitations":"Headless Linux; damage45 against8HP does not establish balance or iPad UX"},"  "))
 get_tree().quit(1 if failed else 0)
