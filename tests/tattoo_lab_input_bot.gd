extends Node
# Starts from a documented legitimate post-tutorial save fixture.
# After scene creation there is no position assignment, teleport or direct effect execution.
const RULES=preload("res://scripts/abilities/ability_rules.gd")
var city: Node2D
var hero: Player2D
var lab: Node
var checks: Array=[]
var output:="user://tattoo-lab-input-bot.json"
func check(ok: bool,label: String) -> void:
 checks.append({"pass":ok,"check":label})
 print(("PASS " if ok else "FAIL ")+label)
func frames(n: int) -> void:
 for i in n:
  await get_tree().physics_frame
  await get_tree().process_frame
func tap(action: String) -> void:
 await frames(12)
 Input.action_press(action)
 await frames(2)
 Input.action_release(action)
 await frames(16)
func key(code: int) -> void:
 var event:=InputEventKey.new()
 event.physical_keycode=code
 event.pressed=true
 get_viewport().push_input(event,true)
 await frames(2)
 event=InputEventKey.new()
 event.physical_keycode=code
 event.pressed=false
 get_viewport().push_input(event,true)
 await frames(14)
func touch(button: Button) -> void:
 var ancestor:=button.get_parent()
 while ancestor!=null:
  if ancestor is ScrollContainer: ancestor.ensure_control_visible(button)
  ancestor=ancestor.get_parent()
 await frames(14)
 var point:=button.get_global_rect().get_center()
 var event:=InputEventScreenTouch.new()
 event.index=7
 event.position=point
 event.pressed=true
 get_viewport().push_input(event,true)
 await frames(2)
 event=InputEventScreenTouch.new()
 event.index=7
 event.position=point
 event.pressed=false
 get_viewport().push_input(event,true)
 await frames(15)
func touch_ability() -> void:
 var mobile: Node=city.get_node("MobileControls")
 var point:=Vector2.ZERO
 for spec in mobile.button_specs:
  if spec.action=="spatial_cut": point=spec.center
 var event:=InputEventScreenTouch.new()
 event.index=9
 event.position=point
 event.pressed=true
 get_viewport().push_input(event,true)
 await frames(3)
 event=InputEventScreenTouch.new()
 event.index=9
 event.position=point
 event.pressed=false
 get_viewport().push_input(event,true)
 await frames(20)
func find_button(prefix: String) -> Button:
 for button in lab.buttons:
  if button.text.begins_with(prefix): return button
 return null
func walk(local_x: float,max_frames:=600) -> bool:
 var elapsed:=0
 var last_x:=hero.global_position.x
 var stalled:=0
 while elapsed<max_frames:
  var x: float=city.room_manager.room.to_local(hero.global_position).x
  var error:=local_x-x
  if absf(error)<12:
   Input.action_release("move_left")
   Input.action_release("move_right")
   await frames(8)
   return true
  Input.action_release("move_left" if error>0 else "move_right")
  Input.action_press("move_right" if error>0 else "move_left")
  if absf(hero.global_position.x-last_x)<0.3: stalled+=1
  else: stalled=0
  if stalled>18 and hero.is_on_floor():
   Input.action_press("jump")
   await frames(9) # A held ordinary jump clears the physical dummy without treating it as a ledge.
   Input.action_release("jump")
   stalled=0
  last_x=hero.global_position.x
  await frames(1)
  elapsed+=1
 Input.action_release("move_left")
 Input.action_release("move_right")
 return false
func set_field(field: String,value: Variant) -> void:
 for i in 20:
  if lab.config[field]==value: return
  await touch(lab.fields[field])
func _ready() -> void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--test-output="): output=arg.trim_prefix("--test-output=")
 SaveManager.state=SaveManager.DEFAULT_STATE.duplicate(true)
 # Fixture reflects completed old story route, independently covered by original bot.
 SaveManager.state.merge({"lum_state":2,"lum_charge":100,"tattoos":["spatial_cut"],"first_cut_mastered":true,"aurora_event_stage":"complete","aurora_message_read":true,"aurora_anomaly_detected":true},true)
 SaveManager.save_game()
 SaveManager.load_game()
 city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
 add_child(city)
 hero=city.player
 lab=city.tattoo_lab
 await frames(15)
 check(await walk(880),"Ordinary movement from bedroom to door")
 await tap("interact")
 # First room option: salon.
 var rm: RoomManager=city.room_manager
 if rm.option_buttons.size()>0:
  await touch(rm.option_buttons[0])
 check(rm.room_id=="tattoo","Touch chooses normal bedroom-to-salon transition")
 if rm.room_id!="tattoo":
  get_tree().quit(1)
  return
 await walk(550)
 await key(KEY_T)
 check(lab.lab_open,"Keyboard T opens Tattoo Lab at bench")
 var initial_action: Variant=lab.config.action
 var down:=InputEventScreenTouch.new()
 down.index=8
 down.position=lab.fields.action.get_global_rect().get_center()
 down.pressed=true
 get_viewport().push_input(down,true)
 var drag:=InputEventScreenDrag.new()
 drag.index=8
 drag.position=down.position+Vector2(0,-180)
 drag.relative=Vector2(0,-180)
 get_viewport().push_input(drag,true)
 down.pressed=false
 down.position=drag.position
 get_viewport().push_input(down,true)
 await frames(20)
 check(lab.scroll.scroll_vertical>0 and lab.config.action==initial_action,"Touch drag scrolls editor without changing configuration")
 await touch(find_button("ИССЛЕДОВАТЬ"))
 check(TattooManager.lab_principles().size()==4,"Touch research unlocks four principles")
 # Build a mechanical solution with the same parameter pool as other routes.
 await set_field("principle","mechanics")
 await set_field("action","toggle")
 await set_field("range",3)
 await touch(find_button("НОВЫЙ ЧЕРТЁЖ"))
 await touch(find_button("НАНЕСТИ СОХРАНЁННУЮ"))
 check(TattooManager.slot_config(0).get("action")=="toggle","Touch editor creates and installs actual custom scheme")
 # Use free lab to test configuration before spending world charge.
 await touch(find_button("ПОЛИГОН"))
 check(rm.room_id=="lab","Touch enters physical training room")
 await key(KEY_1)
 await walk(310)
 await touch_ability()
 await frames(30)
 check(rm.room.gate_open and rm.room.solution=="mechanics","Ordinary F applies equipped mechanism tattoo")
 check(LumManager.local_charge==100,"Ordinary training keeps real charge intact")
 check(city.ability_runtime.trial_charge==82,"One touch activation spends exactly one cost")
 check(await walk(880),"Bot walks through opened gate to objective")
 await tap("interact")
 check(rm.room.completed,"E collects objective after physically reaching it")
 await tap("interact")
 await walk(100)
 await tap("interact")
 check(rm.room_id=="tattoo","Ordinary exit returns same Player to salon")
 # Back to street and into service yard through the actual facade interaction.
 await walk(880)
 await tap("interact")
 if rm.option_buttons.size()>0: await touch(rm.option_buttons[0])
 check(rm.room_id=="city","Normal salon door returns to city")
 Input.action_press("move_right")
 for i in 100:
  if hero.global_position.x>=925: break
  await frames(1)
 Input.action_release("move_right")
 await frames(10)
 await tap("interact")
 check(rm.room_id=="yard","Ordinary street interaction enters service yard")
 if rm.room_id=="yard":
  await walk(310)
  await key(KEY_1)
  await tap("spatial_cut")
  await frames(30)
  check(rm.room.gate_open and rm.room.solution=="mechanics","Same tattoo solves real city episode")
  check(LumManager.local_charge<100,"City application spends saved real charge")
  await walk(880)
  await tap("interact")
  check(SaveManager.get_value("lab_yard_complete",false),"Ordinary city objective persists completion")
 check(not hero.dead and get_tree().get_nodes_in_group("player").size()==1,"Input route finishes alive with one Player")
 var failed:=0
 for item in checks:
  if not item.pass: failed+=1
 var file:=FileAccess.open(output,FileAccess.WRITE)
 file.store_string(JSON.stringify({"checks":checks,"total":checks.size(),"failed":failed,"fixture":"post-tutorial save; no teleports after scene load","charge":LumManager.local_charge},"  "))
 print("RESULT %d checks; %d failed" % [checks.size(),failed])
 get_tree().quit(1 if failed else 0)
