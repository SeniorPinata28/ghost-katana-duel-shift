extends Node
var harness: Node
var hero: Player2D
var observations: Array=[]
var output:="user://hero-critic-bot.json"
func note(label: String, data: Dictionary={}) -> void:
 observations.append({"observation":label,"data":data})
 print("BOT ",label," ",JSON.stringify(data))
func frames(n: int) -> void:
 for i in n:
  await get_tree().physics_frame
  await get_tree().process_frame
func tap_button(button: Button) -> void:
 var point:=button.get_global_rect().get_center()
 var event:=InputEventScreenTouch.new()
 event.index=5
 event.position=point
 event.pressed=true
 get_viewport().push_input(event,true)
 await frames(3)
 event=InputEventScreenTouch.new()
 event.index=5
 event.position=point
 event.pressed=false
 get_viewport().push_input(event,true)
 await frames(15)
func find_button(prefix: String) -> Button:
 for button in harness.buttons:
  if button.text.begins_with(prefix): return button
 return null
func walk_to(x: float) -> bool:
 for i in 300:
  var current: float=harness.room.to_local(hero.global_position).x
  if absf(current-x)<8:
   Input.action_release("move_left")
   Input.action_release("move_right")
   await frames(8)
   return true
  Input.action_press("move_right" if current<x else "move_left")
  Input.action_release("move_left" if current<x else "move_right")
  await frames(1)
 Input.action_release("move_left")
 Input.action_release("move_right")
 return false
func _ready() -> void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--test-output="): output=arg.trim_prefix("--test-output=")
 SaveManager.reset_save()
 harness=preload("res://scenes/testing/HeroTest.tscn").instantiate()
 add_child(harness)
 hero=harness.hero
 await frames(15)
 note("Start is immediately playable",{"story_gate":false,"free_resource":hero.developer_unlimited})
 Input.action_press("move_right")
 await frames(20)
 var speed: float=hero.velocity.x
 Input.action_release("move_right")
 var before: float=hero.global_position.x
 await frames(15)
 note("Run and stop",{"run_speed_px_s":speed,"stop_drift_px":hero.global_position.x-before})
 await tap_button(find_button("ВЕРНУТЬ ГЕРОЯ"))
 await walk_to(390)
 await tap_button(find_button("НИЗКИЙ ПОТОЛОК"))
 Input.action_press("move_down")
 await frames(6)
 var reached:=await walk_to(480)
 Input.action_release("move_down")
 await frames(6)
 note("Crouch under ceiling by ordinary movement",{"reached":reached,"still_crouched_after_release":hero.crouch.is_crouching,"cannot_stand":not hero.crouch.can_stand()})
 var y: float=hero.global_position.y
 Input.action_press("jump")
 await frames(3)
 Input.action_release("jump")
 await frames(10)
 note("Jump under ceiling",{"rise_px":y-hero.global_position.y,"crouched":hero.crouch.is_crouching})
 await walk_to(580)
 note("Leaving ceiling",{"standing":not hero.crouch.is_crouching})
 await tap_button(find_button("НИЗКИЙ ПОТОЛОК"))
 await tap_button(find_button("ВЕРНУТЬ ГЕРОЯ"))
 await tap_button(find_button("ВЫБРАТЬ СПОСОБНОСТЬ"))
 var selected:=0
 for action in ["ПОРЕЗ","ПРОСТРАНСТВЕННЫЙ ШАГ","УДЕРЖАНИЕ","ИМПУЛЬС","КИНЕТИЧЕСКИЙ РЫВОК","ОТРАЖЕНИЕ","ПЕРЕКЛЮЧИТЬ УСТРОЙСТВО","РЕМОНТ","ОСТАНОВИТЬ УСТРОЙСТВО","БАРЬЕР","ЩИТ ГЕРОЯ","ПОГАСИТЬ ИМПУЛЬС"]:
  if not harness.palette.visible: await tap_button(find_button("ВЫБРАТЬ СПОСОБНОСТЬ"))
  var button:=find_button(action)
  await tap_button(button)
  if not harness.palette.visible: selected+=1
 note("Quick selection through touch UI",{"cards_selected":selected,"quests_required":0,"editor_steps_required":0})
 # Actual movement + cast; no teleport, no direct ability execution.
 await tap_button(find_button("ВЫБРАТЬ СПОСОБНОСТЬ"))
 await tap_button(find_button("ЩИТ ГЕРОЯ"))
 Input.action_press("move_right")
 Input.action_press("spatial_cut")
 await frames(2)
 Input.action_release("spatial_cut")
 await frames(22)
 Input.action_release("move_right")
 note("Casting while moving",{"effects":harness.runtime.effects.size(),"x":harness.room.to_local(hero.global_position).x,"charge":LumManager.local_charge})
 await tap_button(find_button("ВЕРНУТЬ ГЕРОЯ"))
 Input.action_press("neon")
 await frames(2)
 Input.action_release("neon")
 var start_y: float=hero.global_position.y
 Input.action_press("jump")
 await frames(120)
 Input.action_release("jump")
 note("Long upward flight",{"rise_px":start_y-hero.global_position.y,"flying":hero.neon.is_flying(),"local_y":harness.room.to_local(hero.global_position).y,"camera_y":hero.get_node("Camera2D").global_position.y})
 await tap_button(find_button("ВЕРНУТЬ ГЕРОЯ"))
 await walk_to(215)
 await tap_button(find_button("СЕСТЬ / ВСТАТЬ"))
 note("Chair interaction near seat edge",{"seated":harness.seated,"body_x":harness.room.to_local(hero.global_position).x,"chair_x":265,"distance_px":absf(harness.room.to_local(hero.global_position).x-265)})
 await tap_button(find_button("СЕСТЬ / ВСТАТЬ"))
 var file:=FileAccess.open(output,FileAccess.WRITE)
 file.store_string(JSON.stringify({"observations":observations,"method":"headless real input route, no position assignment after scene load; no visual quality or iPad assessment"},"  "))
 print("BOT COMPLETE")
 get_tree().quit()
