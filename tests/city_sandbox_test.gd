extends Node
var checks:Array=[]
func frames(n:int) -> void:
 for i in n:
  await get_tree().physics_frame
  await get_tree().process_frame
func check(value:bool,label:String) -> void:
 checks.append({"pass":value,"check":label})
 print(("PASS " if value else "FAIL ")+label)
func _ready() -> void:
 SaveManager.reset_save()
 SaveManager.save_game()
 var city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
 add_child(city)
 await frames(30)
 var hero:Player2D=city.player
 var controller=city.test_room
 controller.reload_after_city_exit=false
 var original:Vector2=hero.global_position
 var id:int=hero.get_instance_id()
 var old_alert:float=AuroraDirector.alert_level
 check(city.city_expansion.buildings.size()==18,"18 editable building instances")
 check(city.city_expansion.zones.size()==6,"Six connected district zones")
 check(city.sandbox_controller.launcher.is_visible_in_tree(),"City launcher works from starting bedroom")
 city.sandbox_controller.enter_city()
 await frames(30)
 check(controller.active and controller.city_mode and not city.room_manager.inside,"Developer city mode enters street")
 check(hero.get_instance_id()==id and get_tree().get_nodes_in_group("player").size()==1,"One shared Player in city mode")
 check(hero.is_on_floor() and hero.global_position.x>5000,"New street supports Player")
 check(SaveManager.test_session_active and hero.developer_unlimited,"City test has save isolation and free powers")
 var disk:=FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
 SaveManager.set_value("sandbox_test_leak",true,true)
 check(FileAccess.get_file_as_string(SaveManager.SAVE_PATH)==disk,"City test cannot overwrite story save")
 var actor:Node2D
 for item in city.sandbox_controller.objects:
  if item.get_script()==preload("res://scripts/sandbox/sandbox_actor.gd"):
   actor=item
   break
 var actor_x:float=actor.global_position.x
 await frames(35)
 check(absf(actor.global_position.x-actor_x)>5,"Active target actually patrols")
 city.sandbox_controller.toggle_pause()
 await frames(5)
 var paused_x:float=actor.global_position.x
 await frames(20)
 check(absf(actor.global_position.x-paused_x)<0.1,"Pause stops target movement")
 check(actor.collision_layer!=0 and actor.process_mode!=Node.PROCESS_MODE_DISABLED,"Paused target keeps physics collision")
 city.sandbox_controller.step_actors()
 await frames(20)
 check(absf(actor.global_position.x-paused_x)>1,"Step advances paused targets")
 city.sandbox_controller.toggle_pause()
 controller.choose("impulse")
 check(city.ability_runtime.equipped().action=="impulse","Quick selector exposes kinetic power in city")
 city.sandbox_controller.change_zone(5)
 await frames(25)
 var boss:IsolationOverseer=city.sandbox_controller.sandbox_boss
 check(boss!=null and boss.visual!=null and boss.visual.texture!=null,"Boss uses supplied Aurora sprite asset")
 hero.global_position.x=boss.global_position.x-420
 await frames(10)
 var boss_x:float=boss.global_position.x
 await frames(100)
 check(absf(boss.global_position.x-boss_x)>5,"Boss moves during phase one")
 check(boss.telegraph_left>0 or boss.fire_left>0,"Boss attack cycle is active")
 boss._fire_burst(1)
 var aimed:bool=false
 for shot in city.city_expansion.get_children():
  if shot is AuroraProjectile:
   var expected:Vector2=(hero.global_position+Vector2(0,-30)-shot.global_position).normalized()
   if shot.direction.dot(expected)>0.999: aimed=true
 check(aimed,"Boss aims from projectile muzzle toward hero body")
 boss.take_damage(20,hero)
 await frames(8)
 check(boss.phase==2,"Boss armor break transitions to phase two")
 var projectile:=preload("res://scripts/world/aurora_projectile.gd").new()
 city.city_expansion.add_child(projectile)
 projectile.global_position=hero.global_position+Vector2(100,-30)
 check(projectile.is_in_group("lum_interactable"),"Real enemy projectile is visible to ability targeting")
 projectile.reflect_from_player(hero,1)
 check(projectile.reflected and projectile.direction.x>0,"Enemy projectile can be reflected")
 projectile.queue_free()
 controller.leave_test()
 await frames(15)
 check(not controller.active and not controller.city_mode and not SaveManager.test_session_active,"Leaving city restores normal save writes")
 check(city.room_manager.room_id=="bedroom" and hero.global_position.distance_to(original)<2,"City exit returns to original bedroom and position")
 check(not SaveManager.state.has("sandbox_test_leak") and not hero.developer_test_mode,"City testing does not grant permanent story progress")
 check(AuroraDirector.alert_level<=old_alert+0.01 and not AuroraDirector.lockdown,"Boss alert state restored")
 controller.enter_test()
 await frames(12)
 city.sandbox_controller.spawn_live_targets()
 await frames(15)
 check(city.sandbox_controller.objects.size()==2,"Small test room also has live targets")
 var room_actor:Node2D=city.sandbox_controller.objects[0]
 var room_actor_x:float=room_actor.global_position.x
 await frames(30)
 check(absf(room_actor.global_position.x-room_actor_x)>5,"Small-room target actually moves")
 controller.leave_test()
 await frames(10)
 city.room_manager.exit_room()
 await frames(15)
 city.room_manager.sandbox_return_position=Vector2(6000,617)
 city.room_manager.enter_room("tattoo")
 await frames(10)
 city.room_manager.exit_room()
 await frames(10)
 check(absf(hero.global_position.x-6000)<2,"Building exit returns to its own street door")
 var failures:=checks.filter(func(item):return not item.pass).size()
 var f:=FileAccess.open("/workspace/city4-targeted.json",FileAccess.WRITE)
 f.store_string(JSON.stringify({"checks":checks,"failed":failures},"  "))
 get_tree().quit(1 if failures else 0)
