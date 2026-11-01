extends Node

var hero: Player2D
var harness: Node
var checks := 0
var failed := 0

func check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failed += 1
    print(("PASS " if ok else "FAIL ") + label)

func frames(count: int) -> void:
    for _frame in count:
        await get_tree().physics_frame
        await get_tree().process_frame

func _ready() -> void:
    SaveManager.reset_save()
    harness = preload("res://scenes/testing/HeroTest.tscn").instantiate()
    add_child(harness)
    hero = harness.hero
    await frames(16)
    var library := hero.sprite.sprite_frames
    check(library.has_animation("crouch") and library.get_frame_count("crouch") == 1, "Dedicated crouch folder creates the crouch clip")
    check(library.has_animation("slide_stop") and library.get_frame_count("slide_stop") == 4, "Four usable supplied slide frames are used")
    check(library.has_animation("wall_jump") and library.get_frame_count("wall_jump") == 5, "Five supplied wall-jump frames are used")
    check(library.has_animation("hang") and library.get_frame_count("hang") == 4, "Dedicated hanging clip is available")
    check(library.has_animation("punch") and library.get_frame_count("punch") == 8, "Eight supplied fist frames are used")
    Input.action_press("move_down")
    await frames(3)
    check(hero.sprite.animation == &"crouch" and hero.sprite.frame == 0, "Down displays crouch rather than slide stop")
    Input.action_release("move_down")
    await frames(3)
    hero.weapon.shoot()
    await frames(2)
    check(hero.current_state == Player2D.State.PISTOL_ATTACK and hero.sprite.animation == &"punch", "Energy fist action displays punch animation")
    await frames(20)
    check(hero.get_tree().get_nodes_in_group("player").size() == 1, "Animation changes do not duplicate Player")
    print("HERO_ANIMATION_006 RESULT %d/%d" % [checks - failed, checks])
    get_tree().quit(1 if failed else 0)
