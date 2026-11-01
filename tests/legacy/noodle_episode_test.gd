extends Node

const CITY := preload("res://scenes/levels/CitySector01.tscn")
var checks: Array[Dictionary] = []
var city: Node2D
var hero: Player2D
var manager: RoomManager
var frames := 0

func check(ok: bool, title: String, detail := "") -> void:
    checks.append({"pass": ok, "check": title, "detail": detail})
    print(("PASS " if ok else "FAIL ") + title + (" | " + detail if not detail.is_empty() else ""))

func wait_frames(count: int) -> void:
    for i in count:
        await get_tree().physics_frame
        await get_tree().process_frame
        frames += 1

func tap_interact() -> void:
    Input.action_press("interact")
    await wait_frames(2)
    Input.action_release("interact")
    await wait_frames(12)

func _ready() -> void:
    await wait_frames(1)
    # Isolated prototype save directory; never touch the working project's save.
    SaveManager.state = SaveManager.DEFAULT_STATE.duplicate(true)
    SaveManager.state.erase("noodle_owner_met")
    SaveManager.state.erase("noodle_power_restored")
    SaveManager.save_game()
    SaveManager.load_game()
    check(not SaveManager.get_value("noodle_owner_met") and not SaveManager.get_value("noodle_power_restored"), "Legacy save supplies defaults")
    city = CITY.instantiate()
    add_child(city)
    hero = city.player
    manager = city.room_manager
    await wait_frames(12)
    var hero_id := hero.get_instance_id()
    var checkpoint := GameManager.checkpoint
    hero.global_position = Vector2(564.75, 617)
    hero.velocity = Vector2.ZERO
    await wait_frames(8)
    check(manager.target_at_player() == "entry", "Street door reachable from ground")
    check(not manager.inside, "Crossing entry does not auto-teleport")
    var enemy := city.get_node("ShooterGround")
    enemy.health = 1
    var enemy_id := enemy.get_instance_id()
    var jump := city.get_node("JumpBlock")
    var jump_id := jump.get_instance_id()
    var camera: Camera2D = hero.get_node("Camera2D")
    var original_limits := Vector4(camera.limit_left, camera.limit_top, camera.limit_right, camera.limit_bottom)
    var original_scale := hero.sprite.scale
    await tap_interact()
    check(manager.inside, "Keyboard E opens room")
    check(get_tree().get_nodes_in_group("player").size() == 1 and hero.get_instance_id() == hero_id, "Exactly the original Player inside room")
    check(hero.sprite.scale == original_scale, "Player sprite scale preserved")
    check(hero.is_on_floor() and absf(hero.global_position.y - 474) < 1, "Room floor holds Player")
    var frozen_enemy_position: Vector2 = enemy.global_position
    var frozen_jump_position: Vector2 = jump.position
    var frozen_enemy_timer: float = enemy.reload_left
    await wait_frames(45)
    check(enemy.global_position == frozen_enemy_position and enemy.reload_left == frozen_enemy_timer, "Street enemy freezes without resetting health")
    check(jump.position == frozen_jump_position, "JumpBlock does not advance while room is active")
    check(GameManager.checkpoint == checkpoint, "Room does not overwrite street checkpoint")
    # Walk to the owner with actual movement, not a teleport.
    Input.action_press("move_right")
    for i in 120:
        await wait_frames(1)
        if hero.global_position.x >= 6400 + 465:
            break
    Input.action_release("move_right")
    await wait_frames(18)
    check(manager.target_at_player() == "owner", "Walk from entry to owner on free floor")
    await tap_interact()
    check(manager.dialogue_open and manager.dialogue_text.contains("Кухня работает"), "First owner dialogue explains roof task")
    var talking_position := hero.global_position
    Input.action_press("move_right")
    Input.action_press("jump")
    Input.action_press("attack")
    Input.action_press("shoot")
    await wait_frames(15)
    Input.action_release("move_right")
    Input.action_release("jump")
    Input.action_release("attack")
    Input.action_release("shoot")
    await wait_frames(5)
    check(hero.global_position.distance_to(talking_position) < 1 and hero.combat.attack_active == 0, "Dialogue blocks movement, jump and combat")
    # Escape is delivered through the real input pipeline.
    var cancel := InputEventAction.new()
    cancel.action = "ui_cancel"
    cancel.pressed = true
    Input.parse_input_event(cancel)
    await wait_frames(2)
    cancel = InputEventAction.new()
    cancel.action = "ui_cancel"
    cancel.pressed = false
    Input.parse_input_event(cancel)
    await wait_frames(12)
    check(not manager.dialogue_open and InputContextManager.context == InputContextManager.Context.ROOM, "Cancel dialogue restores room controls")
    var ammo := hero.weapon.ammo
    Input.action_press("attack")
    Input.action_press("shoot")
    Input.action_press("blast")
    Input.action_press("neon")
    Input.action_press("focus")
    await wait_frames(12)
    for action in ["attack", "shoot", "blast", "neon", "focus"]:
        Input.action_release(action)
    await wait_frames(8)
    check(hero.weapon.ammo == ammo and hero.combat.attack_active == 0 and not hero.neon.is_flying() and not hero.focus.active, "Room permits exploration without combat or neon flight")
    # Walk back to the left-hand exit and use its touch button.
    Input.action_press("move_left")
    for i in 140:
        await wait_frames(1)
        if hero.global_position.x <= 6400 + 80:
            break
    Input.action_release("move_left")
    await wait_frames(18)
    check(manager.target_at_player() == "exit", "Room exit reachable by walking")
    var touch := InputEventScreenTouch.new()
    touch.index = 0
    touch.pressed = true
    touch.position = get_viewport().get_screen_transform() * manager.interaction_button.get_global_rect().get_center()
    Input.parse_input_event(touch)
    await wait_frames(2)
    touch = InputEventScreenTouch.new()
    touch.index = 0
    touch.pressed = false
    touch.position = get_viewport().get_screen_transform() * manager.interaction_button.get_global_rect().get_center()
    Input.parse_input_event(touch)
    await wait_frames(12)
    check(not manager.inside and InputContextManager.gameplay_enabled(), "Touch button exits to street")
    check(hero.global_position.distance_to(Vector2(510, 617)) < 1, "Return appears outside entry zone")
    check(Vector4(camera.limit_left, camera.limit_top, camera.limit_right, camera.limit_bottom) == original_limits and not camera.top_level and camera.is_processing(), "Street camera limits and following restored")
    check(enemy.get_instance_id() == enemy_id and enemy.health == 1 and jump.get_instance_id() == jump_id, "Enemy and JumpBlock identities and health preserved")
    var node_count := city.find_children("*", "", true, false).size()
    for i in 10:
        hero.global_position = Vector2(564.75, 617)
        hero.velocity = Vector2.ZERO
        await wait_frames(12)
        await tap_interact()
        hero.global_position = Vector2(6465, 474)
        hero.velocity = Vector2.ZERO
        await wait_frames(12)
        await tap_interact()
    check(not manager.inside and hero.get_instance_id() == hero_id and get_tree().get_nodes_in_group("player").size() == 1, "Ten entry/exit cycles retain one Player")
    check(city.find_children("*", "", true, false).size() == node_count, "Repeated transitions do not leak nodes")
    # Use existing double jump and ledge climb; do not add traversal abilities.
    hero.global_position = Vector2(600, 617)
    hero.velocity = Vector2.ZERO
    await wait_frames(10)
    Input.action_press("jump")
    await wait_frames(17)
    Input.action_release("jump")
    await wait_frames(1)
    Input.action_press("jump")
    await wait_frames(10)
    Input.action_press("move_right")
    var climbed := false
    for i in 150:
        await wait_frames(1)
        if hero.acrobatics.ledge_hanging and not climbed:
            print("ROUTE ledge ", hero.global_position)
            Input.action_release("jump")
            await wait_frames(1)
            Input.action_press("jump")
            climbed = true
        if hero.global_position.x >= 676:
            Input.action_release("move_right")
        if climbed and hero.is_on_floor() and hero.global_position.y < 500:
            break
    Input.action_release("move_right")
    Input.action_release("jump")
    await wait_frames(20)
    var roof_position := hero.global_position
    check(not hero.dead and roof_position.x >= 634 and roof_position.x <= 758 and absf(roof_position.y - 419) < 2, "Existing double jump and ledge climb reach lower roof", str(roof_position))
    check(manager.target_at_player() == "panel", "Power panel accessible from roof")
    var decision: Variant = SaveManager.get_value("node_decision")
    var district: Variant = SaveManager.get_value("local_grid_state")
    await tap_interact()
    check(manager.restored and bool(SaveManager.get_value("noodle_power_restored")), "E repairs power and saves it")
    check(bool(manager.sign_material.get_shader_parameter("restored")), "Street sign reacts to repaired circuit")
    check(SaveManager.get_value("node_decision") == decision and SaveManager.get_value("local_grid_state") == district, "Local repair leaves main district decision intact")
    check(not manager.repair_power(), "Repeated repair is idempotent")
    SaveManager.load_game()
    check(bool(SaveManager.get_value("noodle_power_restored")) and bool(SaveManager.get_value("noodle_owner_met")), "Owner memory and repair survive disk round-trip")
    hero.global_position = Vector2(564.75, 617)
    hero.velocity = Vector2.ZERO
    await wait_frames(12)
    await tap_interact()
    hero.global_position = Vector2(6890, 474)
    await wait_frames(12)
    await tap_interact()
    check(manager.dialogue_text.contains("Спасибо"), "Owner thanks Player after repair")
    manager.exit_room()
    city.queue_free()
    await wait_frames(3)
    city = CITY.instantiate()
    add_child(city)
    await wait_frames(10)
    check(city.room_manager.restored and bool(city.room_manager.sign_material.get_shader_parameter("restored")), "Reloaded city restores repaired sign")
    city.queue_free()
    await wait_frames(3)
    # Repair-before-talk in a fresh save is also supported.
    SaveManager.state = SaveManager.DEFAULT_STATE.duplicate(true)
    SaveManager.save_game()
    city = CITY.instantiate()
    add_child(city)
    await wait_frames(8)
    manager = city.room_manager
    manager.repair_power()
    manager.enter_room()
    manager.talk_to_owner()
    check(manager.dialogue_text.contains("Спасибо") and bool(SaveManager.get_value("noodle_owner_met")), "Repair before first conversation yields thanks")
    manager.exit_room()
    city.queue_free()
    await wait_frames(3)
    SaveManager.state = SaveManager.DEFAULT_STATE.duplicate(true)
    SaveManager.save_game()
    var failed := 0
    for item in checks:
        if not item["pass"]:
            failed += 1
    var file := FileAccess.open("/workspace/room-design/noodle-power/noodle-tests.json", FileAccess.WRITE)
    file.store_string(JSON.stringify({"engine": Engine.get_version_info(), "checks": checks, "failed": failed, "frames": frames}, "  "))
    print("RESULT: %d checks, %d failed" % [checks.size(), failed])
    get_tree().quit(1 if failed > 0 else 0)
