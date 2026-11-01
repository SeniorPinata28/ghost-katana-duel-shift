extends Node
var hero: Player2D
var harness: Node
var failed := 0
var count := 0
func check(ok: bool, label: String) -> void:
    count += 1
    if not ok: failed += 1
    print(("PASS " if ok else "FAIL ") + label)
func frames(n: int) -> void:
    for i in n:
        await get_tree().physics_frame
        await get_tree().process_frame
func _ready() -> void:
    SaveManager.reset_save()
    harness = preload("res://scenes/testing/HeroTest.tscn").instantiate()
    add_child(harness)
    hero = harness.hero
    await frames(20)
    check(hero.is_on_floor(), "Floor ready")
    Input.action_press("aim_up")
    await frames(3)
    check(hero.velocity.y < 0, "Up axis jumps")
    await frames(100)
    check(hero.is_on_floor(), "Held Up does not repeatedly jump")
    Input.action_release("aim_up")
    Input.action_press("move_down")
    await frames(5)
    check(hero.crouch.is_crouching, "Down is physical crouch")
    Input.action_release("move_down")
    await frames(5)
    hero.neon.activate_neon_flight()
    check(hero.neon.is_flying(), "Neon flight enabled")
    check(hero.neon.damage_multiplier() == 4.0 and hero.neon.radius_multiplier() == 2.0, "Neon power multipliers")
    Input.action_press("aim_up")
    Input.action_press("move_right")
    var initial := hero.global_position
    await frames(15)
    check(hero.global_position.y < initial.y - 5 and hero.global_position.x > initial.x + 5, "Diagonal flight moves")
    check(hero.wing_visual.visible and not hero.sprite.visible, "Supplied wing reference replaces normal sprite")
    Input.action_release("aim_up")
    Input.action_release("move_right")
    await frames(30)
    check(hero.velocity.length() < 1.0, "Flight brakes to hover")
    hero.apply_external_slow(17, 0.45, 0.2)
    check(is_equal_approx(hero.get_external_speed_factor(), 0.45), "Drone slow lease accepted")
    await frames(20)
    check(hero.get_external_speed_factor() == 1.0, "Drone slow expires")
    # Collision test: obstacle remains physical during Superman movement.
    var wall := StaticBody2D.new()
    var shape := CollisionShape2D.new()
    var box := RectangleShape2D.new()
    box.size = Vector2(30, 400)
    shape.shape = box
    wall.add_child(shape)
    add_child(wall)
    wall.global_position = hero.global_position + Vector2(100, -50)
    Input.action_press("move_right")
    await frames(50)
    check(hero.global_position.x < wall.global_position.x - 20, "Flight stops at solid wall")
    Input.action_release("move_right")
    hero.neon.activate_neon_flight()
    await frames(2)
    check(not hero.neon.is_flying() and hero.sprite.visible and not hero.wing_visual.visible, "Same toggle exits and restores visual")
    check(hero.neon.damage_multiplier() == 1 and hero.neon.radius_multiplier() == 1, "Normal multipliers restored")
    hero.neon.activate_neon_flight()
    hero.neon.cancel_flight()
    check(not hero.neon.neon_body, "Transition cancellation clears mode")
    var mobile: Node = harness.city.get_node("MobileControls")
    var has_up := false
    var jump_buttons := 0
    for spec in mobile.button_specs:
        if spec.action == "aim_up": has_up = true
        if spec.action == "jump": jump_buttons += 1
    check(has_up and jump_buttons == 0, "Mobile Up replaces separate Jump")
    mobile.joystick_vector = Vector2(0,-1)
    mobile._apply_joystick_actions()
    check(Input.is_action_pressed("aim_up"), "Stick Up holds vertical axis")
    mobile.joystick_vector = Vector2.ZERO
    mobile._apply_joystick_actions()
    check(not Input.is_action_pressed("aim_up"), "Stick release releases Up")
    print("CONTROLS_FLIGHT ", count, " checks, failures=", failed)
    get_tree().quit(1 if failed else 0)
