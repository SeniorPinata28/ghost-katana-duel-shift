extends Node
class Target:
    extends StaticBody2D
    var hp := 20
    func _ready() -> void:
        add_to_group("damageable")
        collision_layer = 2
        var shape := CollisionShape2D.new()
        var box := RectangleShape2D.new()
        box.size = Vector2(25, 60)
        shape.shape = box
        shape.position.y = -30
        add_child(shape)
    func take_damage(amount: int, _source: Node) -> void: hp -= amount
var failed := 0
func check(ok: bool, text: String) -> void:
    if not ok: failed += 1
    print(("PASS " if ok else "FAIL ") + text)
func frames(n: int) -> void:
    for i in n:
        await get_tree().physics_frame
        await get_tree().process_frame
func _ready() -> void:
    SaveManager.reset_save()
    var harness: Node = preload("res://scenes/testing/HeroTest.tscn").instantiate()
    add_child(harness)
    var hero: Player2D = harness.hero
    await frames(20)
    hero.neon.activate_neon_flight()
    hero.movement.facing = 1
    var target := Target.new()
    add_child(target)
    target.global_position = hero.global_position + Vector2(110,0)
    await frames(2)
    Input.action_press("attack")
    await frames(2)
    Input.action_release("attack")
    await frames(24)
    check(target.hp == 16, "Actual katana contact in flight deals multiplied damage")
    check(hero.wing_visual.visible and not hero.sprite.visible, "Attack retains wing visual")
    target.global_position = hero.global_position + Vector2(220,0)
    target.hp = 20
    await frames(3)
    hero.neon.blast()
    await frames(30) # Catalog wave travels to the target instead of instant radial damage.
    check(target.hp == 12, "Flight wave reaches 220px and deals amplified 8 HP")
    var wall := StaticBody2D.new()
    var collider := CollisionShape2D.new()
    var box := RectangleShape2D.new()
    box.size = Vector2(20, 200)
    collider.shape = box
    wall.add_child(collider)
    add_child(wall)
    wall.global_position = hero.global_position + Vector2(100,-30)
    target.hp = 20
    await frames(3)
    hero.neon.blast()
    await frames(30)
    check(target.hp == 20, "Flight blast cannot damage target through wall")
    var runtime: Node = hero.get_meta("lum_runtime")
    runtime.dash_left = 0.1
    hero.velocity = Vector2(720,0)
    hero.neon._apply_flight_movement(1.0/60.0)
    check(hero.velocity.x == 720, "Flight does not overwrite runtime dash velocity")
    print("FLIGHT_ATTACK failures=",failed)
    get_tree().quit(1 if failed else 0)
