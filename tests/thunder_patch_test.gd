extends Node
var checks:Array=[]
var city:Node2D
var hero:Player2D
var fixtures:Array=[]
func frames(n:int)->void:
 for i in n:
  await get_tree().physics_frame
  await get_tree().process_frame
func check(ok:bool,label:String)->void:
 checks.append({"pass":ok,"check":label})
 print(("PASS " if ok else "FAIL ")+label)
func clear() -> void:
 hero.thunder.cancel()
 for t in fixtures:
  if is_instance_valid(t):
   t.get_parent().remove_child(t)
   t.queue_free()
 fixtures.clear()
 hero.global_position=city.test_room.room.to_global(Vector2(180,474))
 hero.thunder.cooldown_left=0
func target(x:float)->LumInteractiveObject:
 var t:=preload("res://scripts/abilities/lum_object.gd").new()
 t.kind="guard"
 t.position=Vector2(x,474)
 city.test_room.room.add_child(t)
 t.set_physics_process(false)
 fixtures.append(t)
 return t
func touch(button:Button)->void:
 var e:=InputEventScreenTouch.new()
 e.index=8
 e.position=button.get_global_rect().get_center()
 e.pressed=true
 get_viewport().push_input(e,true)
 await frames(1)
 e=InputEventScreenTouch.new()
 e.index=8
 e.position=button.get_global_rect().get_center()
 e.pressed=false
 get_viewport().push_input(e,true)
 await frames(15)
func _ready()->void:
 SaveManager.reset_save()
 city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
 add_child(city)
 await frames(20)
 hero=city.player
 var disk:String=FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
 check(not hero.thunder.try_activate(),"Story does not auto-grant new developer power")
 city.test_room.enter_test()
 await frames(10)
 city.test_room.palette.show()
 var card:Button
 for b in city.test_room.buttons:
  if b.text.begins_with("ГРОМОВАЯ"): card=b
 check(card!=null,"Thunder card exists in shared palette")
 await frames(3)
 await touch(card)
 check(city.ability_runtime.equipped().get("action")=="thunder_katana","Touch selects Thunder without complex editor")
 check(not hero.thunder.try_activate() and hero.thunder.cooldown_left==0,"No enemy: no activation or cooldown")
 var t1:=target(285)
 var t2:=target(350)
 var t3:=target(410)
 var t4:=target(430)
 await frames(3)
 var hit_ids:Array=[]
 hero.thunder.target_hit.connect(func(t,amount):hit_ids.append([t.get_instance_id(),amount]))
 var charge:float=LumManager.local_charge
 check(city.ability_runtime.request_cast(city.ability_runtime.equipped()),"Runtime activates adapted ability")
 check(not hero.thunder.try_activate(),"Repeat activation rejected during active chain")
 Input.action_press("move_left")
 await frames(12)
 Input.action_release("move_left")
 check(t1.health==0 and t2.health==0 and t3.health==0 and t4.health==4 and hit_ids.size()==3 and hit_ids[0][1]==45 and hit_ids[0][0]!=hit_ids[1][0] and hit_ids[1][0]!=hit_ids[2][0],"Chain hits only three nearest enemies once")
 check(not hero.thunder.is_active and hero.thunder.passed.is_empty(),"Completion unlocks movement and restores collision exceptions")
 check(LumManager.local_charge==charge,"Developer ability does not invent resource cost")
 check(not hero.thunder.try_activate(),"Cooldown rejects immediate repeated use")
 clear()
 await frames(5)
 hero.global_position=city.test_room.room.to_global(Vector2(180,474))
 hero.velocity=Vector2.ZERO
 hero.animation_preview_locked=true
 var blocked:=target(340)
 var wall:=StaticBody2D.new()
 var collider:=CollisionShape2D.new()
 var shape:=RectangleShape2D.new()
 shape.size=Vector2(20,150)
 collider.shape=shape
 wall.add_child(collider)
 city.test_room.room.add_child(wall)
 wall.position=Vector2(260,400)
 fixtures.append(wall)
 await frames(3)
 hero.global_position=city.test_room.room.to_global(Vector2(180,474))
 hero.animation_preview_locked=false
 check(not hero.thunder.try_activate() and blocked.health==4,"Wall blocks target acquisition")
 clear()
 var doomed:=target(400)
 await frames(3)
 check(hero.thunder.try_activate(),"Can start again after reset cooldown")
 doomed.queue_free()
 await frames(5)
 check(not hero.thunder.is_active,"Deleted target cancels safely")
 clear()
 target(400)
 await frames(3)
 hero.thunder.try_activate()
 city.room_manager.enter_room("hero_test")
 await frames(2)
 check(not hero.thunder.is_active,"Room transition cancels chain")
 clear()
 target(400)
 await frames(3)
 hero.thunder.try_activate()
 hero.dead=true
 await frames(2)
 check(not hero.thunder.is_active,"Death stops chain")
 hero.dead=false
 clear()
 target(350)
 await frames(3)
 Input.action_press("spatial_cut")
 await frames(1)
 Input.action_release("spatial_cut")
 await frames(12)
 check(fixtures[0].health==0,"Existing F/ability action triggers Thunder")
 clear()
 await frames(5)
 hero.global_position=city.test_room.room.to_global(Vector2(180,474))
 hero.velocity=Vector2.ZERO
 target(350)
 await frames(3)
 var mobile:MobileControls=city.get_node("MobileControls")
 var point:=Vector2.ZERO
 for spec in mobile.button_specs:
  if spec.action=="spatial_cut": point=spec.center
 var event:=InputEventScreenTouch.new()
 event.index=9
 event.position=point
 event.pressed=true
 get_viewport().push_input(event,true)
 await frames(2)
 event=InputEventScreenTouch.new()
 event.index=9
 event.position=point
 event.pressed=false
 get_viewport().push_input(event,true)
 await frames(12)
 check(fixtures[0].health==0,"Existing on-screen ability button activates Thunder via touch")
 clear()
 city.test_room.choose("impulse")
 check(city.ability_runtime.equipped().get("action")=="impulse" and not hero.thunder.is_active,"Selecting old power works independently")
 city.test_room.leave_test()
 await frames(10)
 check(not SaveManager.test_session_active and not hero.thunder.is_active and city.room_manager.room_id=="bedroom","Exit restores game and stops new ability")
 check(FileAccess.get_file_as_string(SaveManager.SAVE_PATH)==disk,"Developer patch does not change saved story")
 var failures:int=checks.filter(func(c):return not c.pass).size()
 var f:=FileAccess.open("/workspace/thunder-tests.json",FileAccess.WRITE)
 f.store_string(JSON.stringify({"total":checks.size(),"failed":failures,"checks":checks},"  "))
 get_tree().quit(1 if failures else 0)
