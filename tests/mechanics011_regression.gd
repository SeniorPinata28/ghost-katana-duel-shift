extends Node
var city: Node2D
var hero: Player2D
var results: Array=[]
const OBJECT=preload("res://scripts/abilities/lum_object.gd")
func frames(n: int) -> void:
    for i in n:
        await get_tree().physics_frame
        await get_tree().process_frame
func check(value: bool, label: String) -> void:
    results.append(value)
    print(("PASS " if value else "FAIL ")+label)
func target_at(point: Vector2) -> Node2D:
    var object:=OBJECT.new()
    object.kind="target"
    object.health=50.0
    city.test_room.room.add_child(object)
    object.position=point
    object.set_physics_process(false)
    object.add_to_group("enemies")
    return object
func touch(index: int, action: String, pressed: bool) -> void:
    var controls:MobileControls=city.get_node("MobileControls")
    for spec in controls.button_specs:
        if spec.action==action:
            var event:=InputEventScreenTouch.new()
            event.index=index
            event.pressed=pressed
            event.position=spec.center
            controls._handle_touch(event)
            return
func _ready() -> void:
    SaveManager.reset_save()
    city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
    add_child(city)
    hero=city.player
    await frames(15)
    city.test_room.reload_after_city_exit=false
    city.test_room.enter_test()
    await frames(5)
    var controls: MobileControls=city.get_node("MobileControls")
    var actions_ok:=true
    for action in ["attack","punch","shoot","aim_up","move_down","jump","dash","tattoo_activate","tattoo_cycle","spatial_cut"]:
        actions_ok=actions_ok and InputMap.has_action(action)
    check(actions_ok,"All standard and tattoo actions exist outside dynamic input setup")
    hero.position=city.test_room.room.to_global(Vector2(180,474))
    hero.movement.facing=1
    var target:=target_at(Vector2(228,474))
    await frames(4)
    for index in 3:
        Input.action_press("punch")
        await frames(2)
        Input.action_release("punch")
        await frames(12)
    await frames(35)
    check(target.health<=48.6 and target.health>=48.4,"Three buffered fist hits deal 0.3 + 0.3 + 0.9 HP without energy shots")
    check(not hero.acrobatics.ledge_hanging,"Enemies and training targets never become grab ledges")
    check(not hero.weapon.punch_contact_pending,"Fist combo leaves no pending hit")
    target.health=0.4
    check(LumWorldInteraction.supports(target,"cut") and hero.thunder._eligible(target),"Targets with fractional remaining HP remain valid for abilities")
    target.queue_free()
    hero.weapon.firing_active=0
    hero.developer_unlimited=false
    LumManager.set_charge(0)
    hero.neon.dash_cooldown=0
    hero.neon.dash()
    check(hero.neon.dash_left>0 and LumManager.local_charge==0,"Base dash stays available at zero charge after movement tattoo")
    hero.neon.dash_left=0
    hero.neon.dash_cooldown=0
    hero.velocity=Vector2.ZERO
    hero.developer_unlimited=true
    touch(20,"punch",true)
    touch(21,"punch",true)
    touch(20,"punch",false)
    check(Input.is_action_pressed("punch"),"Releasing one of two fingers does not cancel the held action")
    touch(21,"punch",false)
    check(not Input.is_action_pressed("punch"),"Final finger release clears the action")
    touch(22,"move_down",true)
    controls._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
    check(not Input.is_action_pressed("move_down") and controls.touches.is_empty(),"App focus loss releases all held touch actions")
    var layouts_ok:=true
    for size in [Vector2(1280,720),Vector2(1024,768),Vector2(844,390)]:
        for left in [false,true]:
            controls.left_handed=left
            controls.viewport_size=size
            controls.button_specs.clear()
            controls._build_two_hand_layout(size.x,size.y)
            for index in controls.button_specs.size():
                var a:Dictionary=controls.button_specs[index]
                layouts_ok=layouts_ok and a.center.x>=a.radius and a.center.x<=size.x-a.radius and a.center.y>=a.radius and a.center.y<=size.y-a.radius
                for j in range(index+1,controls.button_specs.size()):
                    var b:Dictionary=controls.button_specs[j]
                    layouts_ok=layouts_ok and a.center.distance_to(b.center)>(a.radius+b.radius)*1.08
    check(layouts_ok,"Touch hitboxes stay in bounds and do not overlap at three sizes and both hands")
    controls.left_handed=false
    controls._rebuild_layout()
    controls._open_palette()
    check(controls.ability_palette.visible and get_tree().paused,"Direct tattoo selector pauses the world while reading")
    controls._select_palette("gravity")
    check(not get_tree().paused and hero.tattoo_abilities.current_id()=="gravity" and InputContextManager.gameplay_enabled(),"Direct tattoo choice resumes gameplay with selected ability")
    hero.weapon.firing_active=0
    hero.combat.attack_active=0
    hero.tattoo_abilities.selected_test_id="spatial_cut"
    var event:=InputEventScreenTouch.new()
    event.index=10
    event.pressed=true
    event.position=Vector2(600,210)
    hero.tattoo_abilities._input(event)
    check(hero.tattoo_abilities.drawing_cut,"A free world touch begins drawing a spatial cut")
    event=InputEventScreenTouch.new()
    event.index=11
    hero.tattoo_abilities._input(event)
    check(hero.tattoo_abilities.drawing_cut,"Unrelated finger release cannot finish another finger's cut")
    event.index=10
    hero.tattoo_abilities._input(event)
    check(not hero.tattoo_abilities.drawing_cut,"Drawing ends only with its owning finger")
    var crate:=preload("res://scripts/world/world_prop.gd").new()
    city.test_room.room.add_child(crate)
    crate.position=Vector2(280,452)
    await frames(3)
    var orb:=preload("res://scripts/abilities/tattoo_gravity_orb.gd").new()
    orb.setup(hero,1)
    city.add_child(orb)
    orb.global_position=hero.global_position+Vector2(100,-34)
    hero.tattoo_abilities._spawn_clone()
    check(not get_tree().get_nodes_in_group("neon_clones").is_empty(),"Clone is a real colliding combat body")
    var clone:Node2D=get_tree().get_nodes_in_group("neon_clones")[0]
    var shot:=preload("res://scripts/world/aurora_projectile.gd").new()
    city.add_child(shot)
    shot._on_body_entered(clone)
    check(clone.health==2.0,"Enemy projectile damages a neon clone")
    clone.take_damage(2.0)
    await frames(2)
    check(not is_instance_valid(clone),"Clone dies from enemy damage without a lifespan timeout")
    hero.tattoo_abilities._toggle_berserk()
    hero.died.emit()
    await frames(2)
    check(not hero.tattoo_abilities.berserk and not is_instance_valid(orb),"Death clears modes and transient catalogue effects")
    city.test_room.leave_test()
    await frames(3)
    check(not SaveManager.test_session_active and get_tree().get_nodes_in_group("player").size()==1,"New mechanics preserve test isolation and single Player")
    var failed:=results.count(false)
    print("MECHANICS011 RESULTS %d/%d" % [results.size()-failed,results.size()])
    get_tree().quit(1 if failed else 0)
