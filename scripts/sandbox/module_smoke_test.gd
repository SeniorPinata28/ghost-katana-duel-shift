extends Node

func _ready() -> void:
 call_deferred("run")

func run() -> void:
 var city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
 add_child(city)
 for i in range(12): await get_tree().physics_frame
 assert(city.city_expansion.buildings.size()==18)
 assert(city.city_expansion.zones.size()==6)
 city.test_room.reload_after_city_exit=false
 var hero=city.player
 city.sandbox_controller.enter_city()
 for i in range(8): await get_tree().physics_frame
 assert(city.test_room.active and city.test_room.city_mode)
 assert(city.player==hero)
 assert(city.room_manager.room_id=="city")
 assert(city.sandbox_controller.objects.size()==5)
 city.sandbox_controller.toggle_pause()
 for i in range(3): await get_tree().physics_frame
 var actor=city.sandbox_controller.objects[3]
 assert(actor.process_mode==Node.PROCESS_MODE_INHERIT)
 assert(not actor.is_physics_processing())
 var previous_health: int=actor.health
 actor.take_damage(1,hero)
 assert(actor.health==previous_health-1)
 city.sandbox_controller.step_actors()
 assert(city.sandbox_controller.step_left>0)
 city.sandbox_controller.toggle_pause()
 city.sandbox_controller.change_zone(3)
 var gate=city.sandbox_controller.objects[2]
 assert(gate.kind=="gate")
 gate.device.active=true
 for i in range(3): await get_tree().physics_frame
 assert(gate.open)
 city.sandbox_controller.change_zone(5)
 for i in range(8): await get_tree().physics_frame
 assert(is_instance_valid(city.sandbox_controller.sandbox_boss))
 assert(city.sandbox_controller.sandbox_boss.player==hero)
 city.sandbox_controller.launch_projectile()
 assert(city.sandbox_controller.objects.size()>=5)
 city.sandbox_controller.reset_hero()
 city.test_room.leave_test()
 for i in range(5): await get_tree().physics_frame
 assert(not SaveManager.test_session_active)
 assert(not city.test_room.active)
 assert(city.player==hero)
 print("CITY MODULE: pause preserves damage, mechanism gate,  18 buildings,6 zones,developer enter/return,same Player,actors,boss,projectile,save barrier OK")
 get_tree().quit()
