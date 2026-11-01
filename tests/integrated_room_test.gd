extends Node
var checks: Array=[]
var city: Node2D
var hero: Player2D
var controller: Node
var output:="user://integrated-room-tests.json"
func frames(n: int) -> void:
 for i in n:
  await get_tree().physics_frame
  await get_tree().process_frame
func check(ok: bool,label: String) -> void:
 checks.append({"pass":ok,"check":label})
 print(("PASS " if ok else "FAIL ")+label)
func touch(button: Button) -> void:
 var point:=button.get_global_rect().get_center()
 var event:=InputEventScreenTouch.new()
 event.index=8
 event.position=point
 event.pressed=true
 get_viewport().push_input(event,true)
 await frames(2)
 event=InputEventScreenTouch.new()
 event.index=8
 event.position=point
 event.pressed=false
 get_viewport().push_input(event,true)
 await frames(15)
func _ready() -> void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--test-output="): output=arg.trim_prefix("--test-output=")
 SaveManager.reset_save()
 SaveManager.save_game()
 city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
 add_child(city)
 hero=city.player
 controller=city.test_room
 await frames(15)
 check(city.room_manager.room_id=="bedroom" and not controller.active,"Full game starts in bedroom, not detached test scene")
 check(not LumManager.has_neon_access() and not TattooManager.has_tattoo("spatial_cut"),"Fresh story progress stays locked outside testing")
 var id:=hero.get_instance_id()
 var original_pos:=hero.global_position
 var original_speed:=hero.movement.run_speed
 var before: Dictionary=SaveManager.state.duplicate(true)
 var disk_before:=FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
 await touch(controller.launcher)
 check(controller.active and city.room_manager.room_id=="hero_test","Touch launcher enters integrated test room without quest")
 check(hero.get_instance_id()==id and get_tree().get_nodes_in_group("player").size()==1,"Entry preserves exactly one existing Player")
 check(hero.developer_test_mode and hero.has_tattoo_ability("movement"),"Developer access temporarily enables implemented actions")
 check(TattooManager.lab_principles().size()==4,"All four executable principles available inside room")
 check(SaveManager.test_session_active,"Save write barrier active during testing")
 SaveManager.set_value("story_beat","TEST_MUST_NOT_LEAK",true)
 await frames(140)
 check(FileAccess.get_file_as_string(SaveManager.SAVE_PATH)==disk_before,"Autosave and direct writes cannot alter story disk state")
 SaveManager.reset_save()
 check(FileAccess.file_exists(SaveManager.SAVE_PATH) and FileAccess.get_file_as_string(SaveManager.SAVE_PATH)==disk_before,"Reset cannot delete story save during testing")
 check(not SaveManager.load_game() and controller.active,"Load cannot tear down active test session")
 controller.adjust_tuning("run_speed",1)
 var changed_speed: float=hero.movement.run_speed
 check(changed_speed>original_speed,"Movement tuning changes actual shared Player component")
 controller.choose("impulse")
 controller.open_feedback()
 var frozen:=hero.global_position
 controller.feedback_text.text="При приседании хочу более плавную остановку"
 await frames(12)
 check(hero.global_position==frozen and hero.animation_preview_locked,"Feedback freezes exact player context while typing")
 controller.capture_feedback()
 var feedback: Variant=JSON.parse_string(controller.latest_feedback)
 check(feedback is Dictionary and feedback.comment.contains("приседании") and feedback.config.action=="impulse" and feedback.tuning.run_speed==changed_speed,"Builder report contains comment, ability and live tuning")
 check(FileAccess.file_exists("user://builder_feedback_latest.json"),"Builder report is saved locally")
 controller.close_feedback()
 check(not hero.animation_preview_locked and InputContextManager.gameplay_enabled(),"Closing feedback resumes test control")
 hero.weapon.ammo=1
 controller.toggle_damage()
 hero.take_hit(1)
 await frames(55)
 check(controller.active and not hero.dead and SaveManager.test_session_active,"Test death respawns without losing session snapshot")
 controller.leave_test()
 await frames(12)
 check(city.room_manager.room_id=="bedroom" and not controller.active,"Exit returns to original game room")
 check(hero.get_instance_id()==id and hero.global_position.distance_to(original_pos)<1,"Exit restores original Player and position")
 check(SaveManager.state.get("story_beat")==before.get("story_beat") and not LumManager.has_neon_access(),"Story and Lum contact restored; test changes do not leak")
 check(not hero.developer_test_mode and hero.weapon.ammo==int(before.player_ammo),"Developer overrides and ammunition restored")
 check(hero.movement.run_speed==original_speed,"Experimental movement settings do not silently change story balance")
 check(not SaveManager.test_session_active and SaveManager.save_game(),"Save writes resume normally after exit")
 check(city.hud.visible and city.objective.visible and city.tattoo_lab.is_processing(),"Game UI and Tattoo Lab processing restored")
 controller.enter_test()
 await frames(8)
 check(controller.chosen=="Исходный порез" and city.ability_runtime.test_config.is_empty(),"Repeated entry has consistent selected-ability label")
 check(controller.unlimited_button.text=="РАСХОД: ВЫКЛ" and controller.damage_button.text=="УРОН ГЕРОЮ: ВЫКЛ" and controller.firing_button.text=="СНАРЯДЫ: ВЫКЛ","Repeated entry labels match reset developer flags")
 check(hero.movement.run_speed==changed_speed,"Saved test tuning is restored inside the test room")
 controller.leave_test()
 city.room_manager.enter_room("tattoo")
 await frames(6)
 hero.global_position=city.room_manager.room.to_global(Vector2(900,474))
 city.room_manager.show_options("TEST",["ТЕСТОВАЯ КОМНАТА"],[func(): controller.enter_test()])
 await frames(15)
 await touch(city.room_manager.option_buttons[0])
 check(controller.active,"Salon door menu can enter test room")
 controller.leave_test()
 await frames(8)
 check(city.room_manager.room_id=="tattoo","Salon entry returns to same salon")
 city.room_manager.exit_room()
 await frames(8)
 var street_pos:=hero.global_position
 controller.enter_test()
 await frames(6)
 controller.leave_test()
 await frames(8)
 check(city.room_manager.room_id=="city" and hero.global_position.distance_to(street_pos)<1,"Street quick entry restores street position and camera")
 controller.enter_test()
 await frames(6)
 city.queue_free()
 await frames(4)
 check(not SaveManager.test_session_active and SaveManager.state.story_beat==before.story_beat,"Scene disposal restores state and removes save barrier")
 var failed:=0
 for item in checks:
  if not item.pass: failed+=1
 var file:=FileAccess.open(output,FileAccess.WRITE)
 file.store_string(JSON.stringify({"total":checks.size(),"failed":failed,"checks":checks},"  "))
 print("RESULT %d checks; %d failed" % [checks.size(),failed])
 get_tree().quit(1 if failed else 0)
