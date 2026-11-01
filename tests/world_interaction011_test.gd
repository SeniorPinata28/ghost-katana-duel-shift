extends Node
var city: Node2D
var hero: Player2D
var results: Array=[]
func frames(n: int) -> void:
    for index in n:
        await get_tree().physics_frame
        await get_tree().process_frame
func check(value: bool,label: String) -> void:
    results.append(value)
    print(("PASS " if value else "FAIL ")+label)
func wall_at(point: Vector2) -> StaticBody2D:
    var body:=StaticBody2D.new()
    var collision:=CollisionShape2D.new()
    var shape:=RectangleShape2D.new()
    shape.size=Vector2(30,150)
    collision.shape=shape
    body.add_child(collision)
    city.test_room.room.add_child(body)
    body.position=point
    return body
func _ready() -> void:
    SaveManager.reset_save()
    city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
    add_child(city)
    await frames(15)
    city.test_room.reload_after_city_exit=false
    city.test_room.enter_test()
    await frames(5)
    hero=city.player
    var room:Node2D=city.test_room.room
    hero.position=room.to_global(Vector2(180,474))
    hero.movement.facing=1
    var target:=preload("res://scripts/abilities/lum_object.gd").new()
    target.kind="target"
    target.health=20
    room.add_child(target)
    target.position=Vector2(360,474)
    target.set_physics_process(false)
    target.add_to_group("enemies")
    var wall:=wall_at(Vector2(275,426))
    await frames(3)
    hero.tattoo_abilities.activate_id("neon_wave")
    await frames(50)
    check(target.health==20,"Energy wave cannot damage an enemy behind an intact wall")
    hero.tattoo_abilities.activate_id("gravity")
    await frames(40)
    check(target.health==20,"Gravity sphere stops before a wall and cannot pull or damage through it")
    wall.queue_free()
    await frames(5)
    hero.tattoo_abilities.cooldowns["neon_wave"]=0
    hero.tattoo_abilities.activate_id("neon_wave")
    await frames(50)
    check(target.health<20,"Removing the blocking wall makes the same wave damage the target")
    target.queue_free()
    await frames(4)
    var orbit_prop:=preload("res://scripts/world/world_prop.gd").new()
    room.add_child(orbit_prop)
    orbit_prop.position=Vector2(240,450)
    hero.position=room.to_global(Vector2(210,474))
    wall=wall_at(Vector2(275,426))
    await frames(3)
    hero.tattoo_abilities._toggle_vortex()
    var orbit_safe:=true
    for index in range(25):
        await frames(1)
        var local:=room.to_local(orbit_prop.global_position)
        orbit_safe=orbit_safe and local.y<=458.0 and (local.x<=244.0 or local.x>=306.0)
    if not orbit_safe: print("ORBIT_DIAGNOSTIC final=",room.to_local(orbit_prop.global_position)," frozen=",orbit_prop.freeze)
    check(orbit_safe,"Orbiting physical props stop at floor and wall instead of clipping through them")
    hero.tattoo_abilities._toggle_vortex()
    orbit_prop.queue_free()
    wall.queue_free()
    await frames(3)
    var prop:=preload("res://scripts/world/world_prop.gd").new()
    room.add_child(prop)
    prop.position=Vector2(180,450)
    var controller:TattooAbilityController=hero.tattoo_abilities
    controller.portals=[room.to_global(Vector2(180,450)),room.to_global(Vector2(580,450))]
    hero.position=room.to_global(Vector2(850,474))
    prop.linear_velocity=Vector2(200,0)
    controller._portal_tick()
    check(prop.position.x>500 and prop.linear_velocity.length()<=201,"Portals transport a moving physical prop without amplifying momentum")
    var destination:=prop.position
    controller._portal_tick()
    check(prop.position==destination,"Per-body portal cooldown prevents an immediate portal loop")
    prop.queue_free()
    controller.portals.clear()
    controller.portal_body_cooldowns.clear()
    var corpse:=preload("res://scripts/world/enemy_corpse.gd").new()
    room.add_child(corpse)
    corpse.position=Vector2(820,465)
    check((corpse.collision_layer & hero.collision_mask)==0,"Corpses cannot support or trap the Player capsule")
    check(LumWorldInteraction.supports(corpse,"impulse") and corpse.is_in_group("gravity_objects"),"Corpses participate in world impulse, gravity and levitation")
    corpse.apply_melee_impulse(hero.global_position,300)
    check(corpse.linear_velocity.length()>1,"Corpse responds to actual physical impulse")
    corpse.queue_free()
    city.test_room.leave_test()
    await frames(3)
    SaveManager.set_value("mechanics_backup_probe",1)
    SaveManager.save_game()
    SaveManager.set_value("mechanics_backup_probe",2)
    SaveManager.save_game()
    var file:=FileAccess.open(SaveManager.SAVE_PATH,FileAccess.WRITE)
    file.store_string("{broken")
    file.close()
    check(SaveManager.load_game() and SaveManager.get_value("mechanics_backup_probe")==1,"Interrupted or corrupt main save recovers the previous atomic backup")
    var legacy_dir:=OS.get_user_data_dir().get_base_dir().path_join("Ghost Katana- Neon Lum — HERO-003-PROTOTYPE")
    DirAccess.make_dir_recursive_absolute(legacy_dir)
    var legacy:=FileAccess.open(legacy_dir.path_join(SaveManager.SAVE_PATH.get_file()),FileAccess.WRITE)
    legacy.store_string(JSON.stringify({"tattoos":["spatial_cut"],"lum_charge":35.0,"current_room_id":"city"}))
    legacy.close()
    SaveManager.reset_save()
    SaveManager._migrate_legacy_save()
    check(SaveManager.load_game() and TattooManager.has_tattoo("spatial_cut") and LumManager.local_charge==35,"Previous build save namespace migrates without modifying the original")
    var failed:=results.count(false)
    print("WORLD_INTERACTION011 RESULTS %d/%d" % [results.size()-failed,results.size()])
    get_tree().quit(1 if failed else 0)
