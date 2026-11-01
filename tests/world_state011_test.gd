extends Node
var city: Node2D
var results: Array=[]
func frames(n: int) -> void:
    for index in n:
        await get_tree().physics_frame
        await get_tree().process_frame
func check(value: bool,label: String) -> void:
    results.append(value)
    print(("PASS " if value else "FAIL ")+label)
func _ready() -> void:
    SaveManager.reset_save()
    city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
    add_child(city)
    await frames(12)
    city.room_manager.exit_room()
    var grid:Node2D=city.city_expansion.demolition_grids[0]
    var cell:Node2D=grid.cells[40]
    cell.take_damage(3)
    await frames(2)
    check(cell.broken and cell.collision_layer==0,"Broken cell removes the actual image and collision")
    var prop:RigidBody2D=city.city_expansion.get_node("StreetProp_0")
    prop.freeze=true
    prop.position.x+=140
    prop.take_damage(1)
    var x:=prop.position.x
    SaveManager.save_game()
    check(SaveManager.get_value("world_states",{}).size()>=2,"World deltas enter the shared versioned save")
    city.room_manager.enter_room("tattoo")
    city.room_manager.exit_room()
    check(cell.broken and prop.position.x==x,"Room roundtrip retains destruction and moved props")
    cell.restore_cell()
    prop.position.x-=100
    SaveManager.load_game()
    await frames(3)
    check(cell.broken and is_equal_approx(prop.position.x,x),"Disk reload restores changed cells and moved props")
    var enemy:Node2D=city.get_node("DroneStart")
    enemy.take_damage(1.0)
    SaveManager.save_game()
    var alive_save:=FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
    var enemy_path:=str(city.get_path_to(enemy))
    await frames(9)
    enemy.take_damage(100.0)
    await frames(3)
    check(not is_instance_valid(enemy) and float(SaveManager.get_value("world_states",{}).get(enemy_path,{}).get("health",1))<=0,"Defeated real enemy is recorded as dead")
    var saved_file:=FileAccess.open(SaveManager.SAVE_PATH,FileAccess.WRITE)
    saved_file.store_string(alive_save)
    saved_file.close()
    SaveManager.load_game()
    await frames(3)
    var reloaded_enemy:Node2D=city.get_node_or_null(enemy_path)
    check(is_instance_valid(reloaded_enemy) and is_equal_approx(reloaded_enemy.health,1.0),"Loading an earlier save recreates the real enemy with saved HP")
    city.boss.phase=2
    city.boss.armor=0
    city.boss.health=4
    city.boss.active=true
    SaveManager.save_game()
    city.boss.phase=1
    city.boss.armor=4
    city.boss.health=5
    SaveManager.load_game()
    check(city.boss.phase==2 and city.boss.armor==0 and city.boss.health==4 and city.boss.player==city.player,"Boss armor, phase, HP and AI target are restored together")
    SaveManager.save_game()
    var boss_save:=FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
    city.boss.hurt_lock=0
    city.boss.take_damage(99)
    await frames(3)
    var boss_file:=FileAccess.open(SaveManager.SAVE_PATH,FileAccess.WRITE)
    boss_file.store_string(boss_save)
    boss_file.close()
    SaveManager.load_game()
    await frames(3)
    var boss_sprites:=0
    for child in city.boss.get_children():
        if child is Sprite2D: boss_sprites+=1
    check(is_instance_valid(city.boss) and city.boss.phase==2 and city.boss.health==4 and boss_sprites==1,"Earlier save recreates a defeated boss with one visual and restored phase")
    check(int(SaveManager.get_value("save_schema_version"))==5,"Old format migrates to schema 5 with world state")
    var hero:Player2D=city.player
    hero.global_position=Vector2(455,617)
    hero.velocity=Vector2.ZERO
    await frames(15)
    city.test_room.reload_after_city_exit=false
    city.test_room.enter_test()
    await frames(3)
    var before:=FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
    var another:Node2D=grid.cells[41]
    another.take_damage(3)
    prop.position.x+=100
    SaveManager.save_game()
    check(FileAccess.get_file_as_string(SaveManager.SAVE_PATH)==before,"World destruction during a test cannot write story save")
    city.test_room.leave_test()
    await frames(3)
    check(not another.broken and cell.broken and is_equal_approx(prop.position.x,x),"Test exit restores pre-test world before allowing saves")
    SaveManager.save_game()
    var snapshot:=SaveManager.state.duplicate(true)
    var expected_path:=str(city.get_path_to(cell))
    city.queue_free()
    await frames(3)
    SaveManager.state=snapshot
    city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
    add_child(city)
    await frames(3)
    var reconstructed:Node2D=city.get_node(expected_path)
    check(reconstructed.broken and reconstructed.collision_layer==0,"Fresh city construction restores destruction using stable cell IDs")
    var reconstructed_prop:Node2D=city.city_expansion.get_node("StreetProp_0")
    check(is_equal_approx(reconstructed_prop.position.x,x),"Fresh city construction restores the physical prop position")
    check(get_tree().get_nodes_in_group("player").size()==1,"World reconstruction keeps exactly one Player")
    var failed:=results.count(false)
    print("WORLD_STATE011 RESULTS %d/%d" % [results.size()-failed,results.size()])
    get_tree().quit(1 if failed else 0)
