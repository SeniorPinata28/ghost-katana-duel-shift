extends Node
const RULES=preload("res://scripts/abilities/ability_rules.gd")
var checks: Array=[]
var harness: Node
var hero: Player2D
var room: Node2D
var output:="user://hero-test-2-results.json"
func check(ok: bool,label: String) -> void:
 checks.append({"pass":ok,"check":label})
 print(("PASS " if ok else "FAIL ")+label)
func frames(n: int) -> void:
 for i in n:
  await get_tree().physics_frame
  await get_tree().process_frame
func touch_action(action: String,hold_frames: int) -> void:
 var mobile: Node=harness.city.get_node("MobileControls")
 var point:=Vector2.ZERO
 for spec in mobile.button_specs:
  if spec.action==action: point=spec.center
 var event:=InputEventScreenTouch.new()
 event.index=6
 event.position=point
 event.pressed=true
 get_viewport().push_input(event,true)
 await frames(hold_frames)
 event=InputEventScreenTouch.new()
 event.index=6
 event.position=point
 event.pressed=false
 get_viewport().push_input(event,true)
 await frames(20)
func _ready() -> void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--test-output="): output=arg.trim_prefix("--test-output=")
 SaveManager.reset_save()
 harness=preload("res://scenes/testing/HeroTest.tscn").instantiate()
 add_child(harness)
 hero=harness.hero
 room=harness.room
 await frames(15)
 check(harness.city.room_manager.room_id=="hero_test" and hero.is_on_floor(),"Build starts directly on hero test floor")
 check(hero.developer_test_mode and hero.developer_unlimited and hero.developer_invulnerable,"Developer testing is enabled without quests")
 check(get_tree().get_nodes_in_group("player").size()==1,"Exactly one Player in developer scene")
 check(TattooManager.lab_principles().size()==4,"All executable principles already unlocked")
 Input.action_press("move_down")
 await frames(8)
 check(hero.crouch.is_crouching and hero.current_state==Player2D.State.CROUCH,"Keyboard down enters crouch")
 check(hero.get_node("CollisionShape2D").shape.height==40,"Crouch shrinks actual collision to 40")
 var frame:=hero.sprite.frame
 await frames(35)
 check(hero.sprite.frame==frame and not hero.sprite.is_playing(),"Crouch holds stable crouching pose")
 Input.action_release("move_down")
 await frames(8)
 check(not hero.crouch.is_crouching and hero.get_node("CollisionShape2D").shape.height==68,"Release stands with full collision")
 var standing_speed: float=0
 Input.action_press("move_right")
 await frames(20)
 standing_speed=absf(hero.velocity.x)
 Input.action_press("move_down")
 await frames(20)
 check(absf(hero.velocity.x)<standing_speed*0.6 and hero.crouch.is_crouching,"Crouched walking is slower")
 Input.action_release("move_right")
 Input.action_release("move_down")
 harness.reset_hero()
 await frames(10)
 # Explicit fixture for headroom collision, not a claim of ordinary level traversal.
 Input.action_press("move_down")
 await frames(4)
 room.toggle_obstacles()
 hero.global_position=room.to_global(Vector2(480,474))
 await frames(5)
 Input.action_release("move_down")
 await frames(6)
 check(hero.crouch.is_crouching and not hero.crouch.can_stand(),"Cannot stand inside low ceiling")
 Input.action_press("move_left")
 await frames(45)
 Input.action_release("move_left")
 await frames(8)
 check(not hero.crouch.is_crouching,"Automatically stands after leaving ceiling")
 room.toggle_obstacles()
 harness.reset_hero()
 await frames(12)
 var mobile: Node=harness.city.get_node("MobileControls")
 var point:=Vector2.ZERO
 for spec in mobile.button_specs:
  if spec.action=="move_down": point=spec.center
 var event:=InputEventScreenTouch.new()
 event.index=6
 event.position=point
 event.pressed=true
 get_viewport().push_input(event,true)
 await frames(8)
 check(hero.crouch.is_crouching,"Dedicated touch button enters crouch")
 event=InputEventScreenTouch.new()
 event.index=6
 event.position=point
 event.pressed=false
 get_viewport().push_input(event,true)
 await frames(8)
 check(not hero.crouch.is_crouching,"Touch release exits crouch")
 Input.action_press("jump")
 await frames(4)
 Input.action_release("jump")
 check(hero.velocity.y<0 and not hero.is_on_floor(),"Ordinary jump still works")
 await frames(90)
 harness.reset_hero()
 await frames(10)
 Input.action_press("dash")
 await frames(2)
 Input.action_release("dash")
 check(hero.neon.is_dashing(),"Dash available without story or application")
 await frames(20)
 harness.reset_hero()
 await frames(10)
 Input.action_press("neon")
 await frames(3)
 Input.action_release("neon")
 check(hero.neon.is_flying(),"Flight available without story or application")
 hero.neon.cancel_flight()
 harness.reset_hero()
 await frames(10)
 var all_available:=true
 for action in RULES.OPERATIONS:
  harness.choose(action)
  all_available=all_available and harness.runtime.equipped().action==action and RULES.compile(harness.runtime.equipped(),TattooManager.lab_principles()).ok
 check(all_available,"Every one of twelve actions selected in one step without blueprint menu")
 harness.choose("guard")
 harness.runtime.cooldown=0
 await touch_action("spatial_cut",3)
 check(harness.runtime.effects.size()>0 and LumManager.local_charge==100,"Touch ability works with unlimited resource")
 harness.runtime.clear_effects()
 harness.toggle_resource()
 harness.runtime.cooldown=0
 harness.choose("guard")
 Input.action_press("spatial_cut")
 await frames(2)
 Input.action_release("spatial_cut")
 await frames(20)
 check(harness.runtime.available_charge()<100,"Resource accounting can be enabled for tests")
 harness.toggle_resource()
 hero.take_hit(1)
 check(not hero.dead,"Default test mode prevents accidental damage death")
 hero.global_position=room.to_global(Vector2(265,474))
 await frames(8)
 harness.toggle_seat()
 check(harness.seated and not hero.sprite.visible,"Tester can sit on chair")
 harness.toggle_seat()
 check(not harness.seated and hero.sprite.visible and InputContextManager.gameplay_enabled(),"Standing restores control")
 harness.reset_hero()
 await frames(10)
 var controls: Node=harness.city.get_node("MobileControls")
 var down_point:=Vector2.ZERO
 for spec in controls.button_specs:
  if spec.action=="move_down": down_point=spec.center
 var down:=InputEventScreenTouch.new()
 down.index=20
 down.position=down_point
 down.pressed=true
 get_viewport().push_input(down,true)
 var stick:=InputEventScreenTouch.new()
 stick.index=21
 stick.position=controls.joystick_origin
 stick.pressed=true
 get_viewport().push_input(stick,true)
 var drag:=InputEventScreenDrag.new()
 drag.index=21
 drag.position=stick.position+Vector2(60,0)
 drag.relative=Vector2(60,0)
 get_viewport().push_input(drag,true)
 await frames(10)
 check(hero.crouch.is_crouching and hero.velocity.x>0,"Two fingers: crouch button survives horizontal joystick movement")
 down.pressed=false
 get_viewport().push_input(down,true)
 stick.pressed=false
 stick.position=drag.position
 get_viewport().push_input(stick,true)
 await frames(10)
 check(not hero.crouch.is_crouching,"Two-finger release clears crouch without stuck input")
 down=InputEventScreenTouch.new()
 down.index=20
 down.position=down_point
 down.pressed=true
 get_viewport().push_input(down,true)
 stick=InputEventScreenTouch.new()
 stick.index=21
 stick.position=controls.joystick_origin
 stick.pressed=true
 get_viewport().push_input(stick,true)
 drag=InputEventScreenDrag.new()
 drag.index=21
 drag.position=stick.position+Vector2(0,95)
 drag.relative=Vector2(0,95)
 get_viewport().push_input(drag,true)
 await frames(4)
 stick.pressed=false
 stick.position=drag.position
 get_viewport().push_input(stick,true)
 await frames(6)
 check(hero.crouch.is_crouching,"Releasing downward joystick preserves held crouch button")
 down.pressed=false
 get_viewport().push_input(down,true)
 await frames(6)
 check(not hero.crouch.is_crouching,"Releasing final down-input owner restores standing")
 harness.reset_hero()
 harness.choose("barrier")
 check(harness.runtime.execute(harness.runtime.equipped()),"Barrier placed for combination test")
 var existing: Node=harness.runtime.effects.back()
 harness.choose("impulse")
 check(is_instance_valid(existing) and not existing.is_queued_for_deletion(),"Selecting another ability preserves active effect")
 harness.runtime.clear_effects()
 check(hero.has_tattoo_ability("reality_distortion"),"Existing blast prototype is unlocked for developer")
 harness.choose("reflect")
 harness.launch_projectile()
 var projectile: Node2D=harness.room.objects.back()
 await frames(4)
 var old_x: float=projectile.global_position.x
 await frames(5)
 check(projectile.global_position.x<old_x,"Test projectile actually flies toward hero")
 harness.runtime.execute(harness.runtime.equipped())
 await frames(8)
 check(is_instance_valid(projectile) and projectile.hits.has("reflect") and projectile.impulse_x>0,"Reflection reverses a real moving projectile")
 check(not harness.runtime.message.contains("−"),"Unlimited mode message does not claim charge was spent")
 harness.reset_targets()
 var sequence:=preload("res://scripts/world/accident_sequence.gd").new()
 sequence.crawl_distance=0
 room.add_child(sequence)
 sequence.global_position=hero.global_position-Vector2(0,20)
 sequence.completed=false
 sequence._on_trigger_entered(hero)
 await frames(45)
 check(not hero.injured_mode,"Accident reaction ends after 0.65 seconds")
 await frames(75)
 check(sequence.completed and not sequence.active and not hero.injured_mode,"Contact completes near core without indefinite button hold")
 check(not hero.sprite.sprite_frames.get_animation_loop("injured"),"Injury animation is not looped")
 var failed:=0
 for item in checks:
  if not item.pass: failed+=1
 var file:=FileAccess.open(output,FileAccess.WRITE)
 file.store_string(JSON.stringify({"checks":checks,"total":checks.size(),"failed":failed},"  "))
 print("RESULT %d checks; %d failed" % [checks.size(),failed])
 get_tree().quit(1 if failed else 0)
