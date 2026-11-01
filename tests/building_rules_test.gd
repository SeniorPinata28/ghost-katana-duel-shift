extends Node
class DamageProbe:
    extends StaticBody2D
    var health:=10
    func take_damage(amount: int, _source: Node=null) -> void: health-=amount

var checks: Array[Dictionary]=[]
var city: Node2D
var hero: Player2D
var manager: RoomManager
var output_dir:="user://building-rules"
func check(ok: bool, label: String) -> void:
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
    await frames(15)
func _ready() -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--test-output="): output_dir=arg.trim_prefix("--test-output=")
    DirAccess.make_dir_recursive_absolute(output_dir)
    SaveManager.state={"checkpoint_x":455,"checkpoint_y":617,"lum_charge":47,"lum_state":2,"tattoos":["spatial_cut"],"ink_samples":1,"first_cut_mastered":true,"noodle_power_restored":true}
    SaveManager.save_game()
    SaveManager.load_game()
    check(SaveManager.get_value("current_room_id")=="city", "Legacy 16.7 stays at street checkpoint")
    check(TattooManager.has_tattoo("spatial_cut") and LumManager.local_charge==47 and TattooManager.ink_stock()==1, "Legacy tattoo, charge and ink stock survive")
    SaveManager.state.erase("aurora_event_stage")
    SaveManager.state.erase("aurora_message_read")
    SaveManager.set_value("aurora_anomaly_detected",true)
    SaveManager.save_game()
    SaveManager.load_game()
    check(SaveManager.get_value("aurora_event_stage")=="complete", "Previous prototype detection migrates without replay")
    SaveManager.state=SaveManager.DEFAULT_STATE.duplicate(true)
    SaveManager.save_game()
    SaveManager.load_game()
    InputContextManager.set_context(InputContextManager.Context.GAMEPLAY)
    city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
    add_child(city)
    hero=city.player
    if hero.died.is_connected(city._on_death): hero.died.disconnect(city._on_death)
    for enemy in city.find_children("*","CharacterBody2D",true,false):
        if enemy != hero: enemy.process_mode=Node.PROCESS_MODE_DISABLED
    manager=city.room_manager
    var id:=hero.get_instance_id()
    await frames(20)
    check(manager.room_id=="bedroom" and hero.is_on_floor(), "Fresh game starts safely in bedroom")
    check(not hero.sprite.get_node("TattooArmMark").visible, "No tattoo before application")
    var valid:=true
    for room_id in ["bathroom","tattoo","noodle","bedroom","tattoo","bathroom","noodle","tattoo"]:
        manager.enter_room(room_id)
        await frames(5)
        valid=valid and hero.get_instance_id()==id and get_tree().get_nodes_in_group("player").size()==1 and hero.is_on_floor()
    check(valid, "All room transitions retain one Player and floor")
    hero.set_injured(true)
    manager.enter_room("tattoo")
    check(hero.injured_mode, "Room change preserves actual injured state")
    hero.set_injured(false)
    hero.weapon.ammo=3
    LumManager.set_charge(33)
    manager.enter_room("bedroom")
    manager.enter_room("tattoo")
    check(hero.weapon.ammo==3 and LumManager.local_charge==33, "Room changes preserve ammunition and charge")
    hero.global_position=manager.room.to_global(Vector2(455,474))
    await frames(3)
    Input.action_press("move_left")
    await frames(30)
    Input.action_release("move_left")
    check(manager.room.to_local(hero.global_position).x>=440, "Tattoo chair collision prevents walking through base")
    hero.global_position=manager.room.to_global(Vector2(550,474))
    await frames(15)
    await tap("interact")
    check(city.studio_station.menu_open, "Workbench opens inside TattooRoom")
    await tap("ui_accept")
    check(TattooManager.owned_tattoos().is_empty(), "First drawing is blocked before Lum contact")
    await tap("ui_cancel")
    LumManager.begin_contact()
    LumManager.unlock_basic_connection()
    await tap("interact")
    await tap("ui_accept")
    check(not TattooManager.has_tattoo("spatial_cut"), "Explicit sketch selection is required")
    check(TattooManager.select_sketch("spatial_cut",city.studio_station), "Known first sketch can be selected")
    await frames(12)
    await tap("ui_accept")
    await frames(50)
    check(TattooManager.has_tattoo("spatial_cut") and LumManager.local_charge==60, "First application is free and preserves ability charge")
    check(not TattooManager.apply_tattoo("spatial_cut",city.studio_station), "Duplicate application is rejected")
    LumManager.set_charge(0)
    var ink_touch:=InputEventScreenTouch.new()
    ink_touch.pressed=true
    ink_touch.position=get_viewport().get_screen_transform()*city.studio_station.ink_button.get_global_rect().get_center()
    Input.parse_input_event(ink_touch)
    await frames(12)
    ink_touch=InputEventScreenTouch.new()
    ink_touch.position=get_viewport().get_screen_transform()*city.studio_station.ink_button.get_global_rect().get_center()
    Input.parse_input_event(ink_touch)
    await frames(4)
    check(LumManager.local_charge==60 and TattooManager.ink_stock()==1, "Touch ink stabilization consumes exactly one finite sample")
    await tap("ui_cancel")
    await frames(3)
    check(hero.sprite.get_node("TattooArmMark").visible, "Owned tattoo is visible on hand")
    var anchors_ok:=true
    var mark: Node2D=hero.sprite.get_node("TattooArmMark")
    hero.animation.manual_mode=true
    hero.sprite.stop()
    for clip in hero.animation.CLIP_ORDER:
        hero.sprite.animation=clip
        for frame in hero.sprite.sprite_frames.get_frame_count(clip):
            hero.sprite.frame=frame
            for direction in [-1,1]:
                hero.movement.facing=direction
                await frames(2)
                if not mark.anchors.has(clip) or frame>=mark.anchors[clip].size():
                    anchors_ok=anchors_ok and not mark.visible
                    continue # Newly supplied user frames have no calibrated tattoo anchors yet.
                var entry: Dictionary=mark.anchors[clip][frame]
                var texture:=hero.sprite.sprite_frames.get_frame_texture(clip,frame)
                var expected:=Vector2(entry.point[0],entry.point[1])-texture.get_size()*0.5
                if direction<0: expected.x=-expected.x
                anchors_ok=anchors_ok and mark.visible and mark.position.distance_to(expected)<0.1 and mark.transform.x.x==direction and mark.transform.y.y==1
    hero.animation.manual_mode=false
    hero.animation.update_for_state(hero.current_state,true)
    check(anchors_ok,"Calibrated hand anchors follow facings; unmapped user frames safely hide the mark")
    manager.persist_position()
    SaveManager.load_game()
    await frames(6)
    check(manager.room_id=="tattoo" and hero.get_instance_id()==id and LumManager.local_charge==60, "Load restores current room with same live Player and charge")
    manager.exit_room()
    await frames(8)
    check(InputContextManager.gameplay_enabled() and hero.get_node("Camera2D").is_processing(), "Exit restores street camera and gameplay")
    hero.global_position=Vector2(315,617)
    hero.velocity=Vector2.ZERO
    hero.movement.facing=1
    var probe:=DamageProbe.new()
    var shape:=RectangleShape2D.new()
    shape.size=Vector2(30,64)
    var collider:=CollisionShape2D.new()
    collider.shape=shape
    collider.position=Vector2(0,-32)
    probe.add_child(collider)
    probe.add_to_group("damageable")
    city.add_child(probe)
    probe.global_position=Vector2(420,617)
    await frames(6)
    await tap("attack")
    await frames(15)
    check(probe.health<10 and LumManager.local_charge==60 and NeonLineManager.active_lines.is_empty(), "Ordinary J katana deals damage independently with no ink cost")
    probe.health=10
    var second_probe:=DamageProbe.new()
    var second_collider:=CollisionShape2D.new()
    second_collider.shape=shape
    second_collider.position=Vector2(0,-32)
    second_probe.add_child(second_collider)
    second_probe.add_to_group("damageable")
    city.add_child(second_probe)
    second_probe.global_position=Vector2(500,617)
    await frames(15)
    Input.action_press("spatial_cut")
    await frames(2)
    Input.action_release("spatial_cut")
    check(hero.combat.preparing_spatial, "Dedicated F starts actual preparation")
    await frames(15)
    check(probe.health==8 and LumManager.local_charge==40, "Spatial cast deals line damage 2 only, costs 20 once")
    check(second_probe.health==8, "One cut damages several targets once each")
    check(hero.sprite.get_node("TattooArmMark").activation_left>0, "Successful line triggers arm activation flash")
    var line: NeonLine2D=NeonLineManager.active_lines[0]
    probe.global_position=Vector2(1000,617)
    await frames(3)
    probe.global_position=Vector2(420,617)
    await frames(3)
    check(probe.health==8, "Reentry into same cut does not repeat damage")
    SaveManager.load_game()
    await frames(3)
    check(LumManager.local_charge==40, "Ability spend is persisted and live charge reloads")
    NeonLineManager.clear_lines()
    await frames(3)
    LumManager.set_charge(19)
    await frames(30)
    await tap("spatial_cut")
    check(LumManager.local_charge==19 and NeonLineManager.active_lines.is_empty(), "Insufficient resource causes no line and no spend")
    LumManager.set_charge(100)
    var first:=NeonLineManager.create_spatial_cut(Vector2(500,583),Vector2(720,583),hero)
    var second:=NeonLineManager.create_spatial_cut(Vector2(500,573),Vector2(720,573),hero)
    check(first!=null and second!=null and NeonLineManager.active_lines.size()==2, "Two simultaneous cuts are supported")
    var wall:=StaticBody2D.new()
    var wall_collider:=CollisionShape2D.new()
    var wall_shape:=RectangleShape2D.new()
    wall_shape.size=Vector2(10,70)
    wall_collider.shape=wall_shape
    wall.add_child(wall_collider)
    city.add_child(wall)
    wall.global_position=Vector2(505,583)
    await frames(3)
    var ink:=LumManager.local_charge
    check(NeonLineManager.create_spatial_cut(Vector2(500,583),Vector2(720,583),hero)==null and LumManager.local_charge==ink and is_instance_valid(first) and not first.is_queued_for_deletion(), "Failed third cut neither spends ink nor removes prior trap")
    wall.global_position=Vector2(590,583)
    await frames(3)
    var third:=NeonLineManager.create_spatial_cut(Vector2(500,583),Vector2(900,583),hero)
    check(third!=null and third.points[1].x<590 and NeonLineManager.active_lines.size()==2 and (not is_instance_valid(first) or first.is_queued_for_deletion()), "Successful replacement obeys wall and active limit")
    await frames(185)
    check(NeonLineManager.active_lines.is_empty(), "Cuts expire after three seconds")
    wall.queue_free()
    probe.queue_free()
    second_probe.queue_free()
    LumManager.set_charge(60)
    hero.global_position=Vector2(315,617)
    hero.movement.facing=1
    await frames(15)
    var controls: MobileControls=city.get_node("MobileControls")
    var touch_center:=Vector2.ZERO
    for spec in controls.button_specs:
        if spec.action=="spatial_cut": touch_center=spec.center
    var touch:=InputEventScreenTouch.new()
    touch.index=7
    touch.pressed=true
    touch.position=get_viewport().get_screen_transform()*touch_center
    Input.parse_input_event(touch)
    await frames(2)
    await frames(13)
    touch=InputEventScreenTouch.new()
    touch.index=7
    touch.position=get_viewport().get_screen_transform()*touch_center
    Input.parse_input_event(touch)
    var mouse:=InputEventMouseButton.new()
    mouse.device=InputEvent.DEVICE_ID_EMULATION
    mouse.button_index=MOUSE_BUTTON_LEFT
    mouse.position=get_viewport().get_screen_transform()*touch_center
    Input.parse_input_event(mouse)
    await frames(3)
    check(LumManager.local_charge==40 and NeonLineManager.active_lines.size()==1, "Touch ability button and emulated mouse produce one paid cut")
    NeonLineManager.clear_lines()
    await frames(30)
    LumManager.set_charge(60)
    Input.action_press("spatial_cut")
    await frames(2)
    Input.action_release("spatial_cut")
    manager.enter_room("tattoo")
    await frames(20)
    check(LumManager.local_charge==60 and NeonLineManager.active_lines.is_empty() and not hero.combat.preparing_spatial, "Room change cancels preparation without spending")
    manager.exit_room()
    hero.global_position=Vector2(315,617)
    hero.velocity=Vector2.ZERO
    await frames(30)
    if hero.died.is_connected(city._on_death): hero.died.disconnect(city._on_death)
    Input.action_press("spatial_cut")
    await frames(2)
    Input.action_release("spatial_cut")
    hero.take_hit(1)
    await frames(18)
    check(hero.dead and LumManager.local_charge==60 and NeonLineManager.active_lines.is_empty(), "Death during preparation creates no late cut and no spend")
    hero.restore_at_checkpoint()
    await frames(20)
    LumManager.set_charge(60)
    hero.global_position=Vector2(315,617)
    hero.velocity=Vector2.ZERO
    hero.movement.facing=1
    await frames(30)
    Input.action_press("spatial_cut")
    await frames(2)
    Input.action_release("spatial_cut")
    hero.weapon.shoot()
    await frames(30)
    check(LumManager.local_charge==60 and NeonLineManager.active_lines.is_empty() and not hero.combat.preparing_spatial, "Shooting interrupts spatial preparation without delayed charge or cut")
    var cut:=NeonLineManager.create_spatial_cut(Vector2(500,583),Vector2(720,583),hero)
    manager.enter_room("noodle")
    await frames(4)
    check(NeonLineManager.active_lines.is_empty() and not is_instance_valid(cut), "Room entry clears live cuts instead of freezing them")
    hero.global_position=manager.room.to_global(Vector2(390,474))
    await frames(15)
    await tap("interact")
    check(manager.seated and manager.dialogue_open, "Player sits at noodle counter")
    manager._choose(1)
    await frames(15)
    check(manager.ramen_served and is_instance_valid(manager.bowl), "Ramen order produces visible serving")
    await tap("ui_cancel")
    check(not manager.seated and hero.sprite.visible and InputContextManager.movement_enabled(), "Cancel stands up and restores controls")
    check(not manager.restored, "Fresh noodle sign is not auto-repaired")
    manager.exit_room()
    hero.global_position=Vector2(681,428)
    await frames(3)
    var charge:=LumManager.local_charge
    check(manager.repair_power() and SaveManager.get_value("noodle_power_restored"), "Existing sign repair is preserved")
    check(LumManager.local_charge==charge, "Electrical sign repair never charges Lum")
    hero.global_position=Vector2(315,617)
    hero.velocity=Vector2.ZERO
    hero.movement.facing=-1
    await frames(15)
    city.studio_station.practice_target.take_damage(2,hero)
    check(not SaveManager.get_value("first_cut_mastered",false), "Ordinary target hit does not trigger Aurora")
    await tap("spatial_cut")
    await frames(70)
    check(SaveManager.get_value("first_cut_mastered",false) and SaveManager.get_value("aurora_event_stage")=="message" and hero.is_on_floor() and not hero.dead, "Real cut triggers protected Aurora message without disabling floor")
    var alert:=AuroraDirector.alert_level
    city.studio_station.practice_target.receive_spatial_cut(2,hero)
    check(AuroraDirector.alert_level==alert, "Repeated trial does not repeat detection alert")
    await tap("interact")
    check(SaveManager.get_value("aurora_event_stage")=="complete" and InputContextManager.gameplay_enabled(), "Read message completes event and restores gameplay")
    SaveManager.load_game()
    await frames(10)
    check(SaveManager.get_value("aurora_event_stage")=="complete" and not city.get_node("StoryRoute168").event_panel.visible, "Completed event stays completed after reload")
    check(not TattooManager.can_use("object_animation") and not TattooManager.can_use("portals"), "Future abilities stay unavailable")
    var failed:=0
    for item in checks:
        if not item["pass"]: failed+=1
    var file:=FileAccess.open(output_dir.path_join("BUILDING_RULES_TESTS.json"),FileAccess.WRITE)
    file.store_string(JSON.stringify({"checks":checks,"failed":failed},"  "))
    print("RESULT %d checks; %d failed" % [checks.size(),failed])
    city.queue_free()
    await frames(3)
    get_tree().quit(1 if failed else 0)
