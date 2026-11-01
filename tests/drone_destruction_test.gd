extends Node
var failures:=0
func check(ok:bool,label:String)->void:
 print(("PASS " if ok else "FAIL ")+label)
 if not ok: failures+=1
func frames(n:int)->void:
 for i in n: await get_tree().physics_frame
func _ready()->void:
 SaveManager.reset_save()
 var city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
 add_child(city)
 await frames(30)
 city.test_room.reload_after_city_exit=false
 city.sandbox_controller.enter_city()
 await frames(10)
 var hero:Player2D=city.player
 city.sandbox_controller.clear_targets()
 var host:=Node2D.new()
 city.city_expansion.add_child(host)
 host.set_physics_process(true)
 host.global_position=hero.global_position+Vector2(100,-100)
 var beam=preload("res://scripts/world/drone_slow_beam.gd").new()
 host.add_child(beam)
 beam.hero=hero
 await frames(20)
 check(beam.locked,"Beam locks only after short warmup")
 check(hero.get_external_speed_factor()<0.5,"Beam actually applies external slow")
 var block=preload("res://scripts/sandbox/destructible_block.gd").new()
 block.tile_size=Vector2(30,140)
 city.city_expansion.add_child(block)
 block.global_position=hero.global_position+Vector2(50,-70)
 await frames(8)
 check(not beam.locked,"Wall interrupts lock")
 check(is_equal_approx(hero.get_external_speed_factor(),1.0),"Wall releases slow")
 block.take_damage(3,hero)
 await frames(20)
 check(block.broken and block.collision_layer==0 and block.collider.disabled,"Damage removes real collision")
 check(beam.locked,"Destroyed wall permits reacquisition")
 hero.global_position.x-=400
 await frames(8)
 check(not beam.locked and is_equal_approx(hero.get_external_speed_factor(),1.0),"Out of range releases slow")
 host.set_physics_process(false)
 await frames(3)
 check(not beam.locked,"Paused actor releases beam")
 host.queue_free()
 block.queue_free()
 city.sandbox_controller.change_zone(3)
 await frames(8)
 var tiles=get_tree().get_nodes_in_group("sandbox_destructible")
 check(tiles.size()>500,"Zone four and city facades contain hundreds of real demolition cells")
 tiles[0].take_damage(999,hero)
 city.sandbox_controller.reset_targets()
 await frames(8)
 var restored:=0
 for tile in get_tree().get_nodes_in_group("sandbox_destructible"):
  if not tile.broken and tile.collision_layer==1: restored+=1
 check(restored==tiles.size(),"Zone reset rebuilds collision and health for all cells")
 var drone=preload("res://scenes/enemies/Drone.tscn").instantiate()
 city.city_expansion.add_child(drone)
 drone.global_position=hero.global_position+Vector2(100,-100)
 drone.player=hero
 await frames(30)
 check(drone.slow_beam.locked,"Actual AuroraDrone acquires nearby hero")
 drone.take_damage(99,hero)
 await frames(10)
 check(is_equal_approx(hero.get_external_speed_factor(),1.0),"Drone death releases slow")
 city.test_room.leave_test()
 await frames(5)
 print("DRONE_DESTRUCTION_FAILURES=",failures)
 get_tree().quit(0 if failures==0 else 1)
