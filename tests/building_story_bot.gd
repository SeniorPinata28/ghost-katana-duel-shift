extends "res://tests/level_builder_bot.gd"

func tap(action: String) -> void:
    await tick(12)
    Input.action_press(action)
    await tick(2)
    Input.action_release(action)
    await tick(12)

func key(number: int) -> void:
    await tick(12)
    var event:=InputEventKey.new()
    event.physical_keycode=KEY_1+number-1
    event.pressed=true
    Input.parse_input_event(event)
    await tick(2)
    event=InputEventKey.new()
    event.physical_keycode=KEY_1+number-1
    Input.parse_input_event(event)
    await tick(12)

func room_walk(x: float) -> bool:
    return await walk_to(manager.room.to_global(Vector2(x,474)).x,300)

func _run_episode() -> void:
    original_player_id=hero.get_instance_id()
    probe="story_cautious"
    accident=city.get_node("GameplayObjects/AccidentSequence")
    if hero.died.is_connected(city._on_death): hero.died.disconnect(city._on_death)
    observations["start_bedroom"]=manager.room_id=="bedroom"
    phase("Спальня → ванная → зеркало → спальня")
    await tick(18)
    await room_walk(900)
    await tap("interact")
    await key(2)
    observations["bathroom"]=manager.room_id=="bathroom"
    await room_walk(610)
    await tap("interact")
    await key(1)
    observations["mirror_preview"]=manager.dialogue_open
    await tap("ui_cancel")
    await room_walk(700)
    await tap("interact")
    await room_walk(900)
    await tap("interact")
    await key(1)
    observations["tattoo_room"]=manager.room_id=="tattoo"
    phase("Салон до контакта: кресло и закрытый рисунок")
    await room_walk(455)
    await tap("interact")
    observations["chair_ui"]=city.studio_station.menu_open
    await tap("ui_accept")
    observations["no_early_tattoo"]=TattooManager.owned_tattoos().is_empty()
    await tap("ui_cancel")
    await room_walk(900)
    await tap("interact")
    await key(3)
    observations["noodle_room"]=manager.room_id=="noodle"
    phase("Лапшичная: сесть, поговорить, заказать рамен и встать")
    await room_walk(390)
    await tap("interact")
    observations["seated"]=manager.seated
    await key(1)
    await key(1)
    await key(2)
    observations["ramen_served"]=manager.ramen_served and is_instance_valid(manager.bowl)
    await key(3)
    observations["stood_up"]=not manager.seated and InputContextManager.movement_enabled()
    await room_walk(126)
    await tap("interact")
    # Exit target authored on the left; move into it.
    if manager.inside:
        await room_walk(75)
        await tap("interact")
    phase("Улица → помощь при аварии → контакт с Люмом")
    await _ground_traverse(1615,900)
    if not accident.core_reached: await _ground_traverse(accident.global_position.x+accident.crawl_distance,180)
    Input.action_press("neon")
    await tick(100)
    Input.action_release("neon")
    await tick(4)
    observations["contact_complete"]=accident.completed
    if not accident.completed or hero.dead:
        failures.append("Contact failed")
        await finish()
        return
    phase("Правая дверь → салон → выбрать и нанести")
    await walk_to(689,400)
    await tap("interact")
    await room_walk(550)
    await tap("interact")
    await key(4) # Current catalogue: spatial_cut is entry 04.
    await tap("ui_accept")
    await tick(50) # Wait for the real application animation.
    observations["tattoo_applied"]=TattooManager.has_tattoo("spatial_cut")
    await tap("ui_cancel")
    await room_walk(900)
    await tap("interact")
    await key(1)
    phase("Мишень: отдельное действие разреза, реакция Авроры")
    await walk_to(315,300)
    Input.action_press("move_left")
    await tick(2)
    Input.action_release("move_left")
    await tick(4)
    observations["ink_before_cut"]=LumManager.local_charge
    await tap("spatial_cut")
    observations["ink_after_cut"]=LumManager.local_charge
    await tick(70)
    observations["message_safe"]=SaveManager.get_value("aurora_event_stage","")=="message" and not hero.dead
    await tap("interact")
    observations["event_complete"]=SaveManager.get_value("aurora_event_stage","")=="complete"
    phase("Исследовать источник записи у салона")
    await walk_to(790,300)
    await tap("interact")
    observations["archive_read"]=SaveManager.get_value("object_animation_sketch_found",false)
    await tap("ui_cancel")
    phase("Вернуться через правую дверь и изучить второй эскиз")
    await walk_to(689,150)
    await tap("interact")
    observations["returned_salon"]=manager.room_id=="tattoo"
    await room_walk(550)
    await tap("interact")
    observations["second_sketch_locked"]=not TattooManager.can_use("object_animation") and TattooManager.CATALOG.size()==10
    await tap("ui_cancel")
    observations["one_player"]=get_tree().get_nodes_in_group("player").size()==1 and hero.get_instance_id()==original_player_id
    observations["arm_mark"]=hero.sprite.get_node("TattooArmMark").visible
    observations["ink"]=LumManager.local_charge
    observations["teleports"]=0
    for name in ["start_bedroom","bathroom","mirror_preview","tattoo_room","chair_ui","no_early_tattoo","noodle_room","seated","ramen_served","stood_up","contact_complete","tattoo_applied","message_safe","event_complete","archive_read","one_player","arm_mark","returned_salon","second_sketch_locked"]:
        if not observations.get(name,false): failures.append(name)
    await finish()

func finish() -> void:
    release_all()
    observations["frames"]=frames
    observations["dead"]=hero.dead
    note("building_bot_finished",{"observations":observations,"failures":failures})
    var file:=FileAccess.open(output_dir.path_join("BUILDING_STORY_BOT.json"),FileAccess.WRITE)
    file.store_string(JSON.stringify({"observations":observations,"failures":failures,"events":events,"path":path_samples},"  "))
    city.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame
    get_tree().quit(0 if failures.is_empty() else 1)
