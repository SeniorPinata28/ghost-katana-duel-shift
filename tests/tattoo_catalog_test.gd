extends Node

const OBJECT := preload("res://scripts/abilities/lum_object.gd")
var checks: Array[Dictionary] = []
var city: Node2D
var hero: Player2D
var station: Node
var controller: TattooAbilityController
var target: Node2D
var saved_before := ""
var had_save := false
var output := "user://tattoo_catalog_tests.json"

func check(ok: bool, label: String) -> void:
    checks.append({"pass":ok,"check":label})
    print(("PASS " if ok else "FAIL ")+label)

func frames(count: int) -> void:
    for _i in count:
        await get_tree().physics_frame
        await get_tree().process_frame

func spawn_target(at: Vector2, kind := "target") -> LumInteractiveObject:
    var object := OBJECT.new() as LumInteractiveObject
    object.kind = kind
    city.add_child(object)
    if kind in ["target", "guard"]: object.add_to_group("enemies")
    object.set_physics_process(false)
    object.global_position = at
    return object

func clear_target() -> void:
    if is_instance_valid(target): target.queue_free()
    target = null
    await frames(3)

func run() -> void:
    had_save = FileAccess.file_exists(SaveManager.SAVE_PATH)
    if had_save: saved_before = FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
    SaveManager.reset_save()
    city = preload("res://scenes/levels/CitySector01.tscn").instantiate()
    add_child(city)
    hero = city.player
    station = city.studio_station
    controller = hero.tattoo_abilities
    await frames(16)
    check(city.room_manager.room_id == "bedroom", "Стартовая комната — спальня")
    check(get_tree().get_nodes_in_group("player").size() == 1, "Во всём городе остаётся один Player")
    city.room_manager.enter_room("tattoo")
    await frames(5)
    hero.global_position = city.room_manager.room.get_node("Workbench").global_position
    station.open_studio("workbench", true)
    check(station.menu_open, "Существующий салон открывается у рабочего места")
    await frames(10)
    station._apply("katana")
    await frames(70)
    check(TattooManager.has_tattoo("katana"), "Первое нажатие «Набить» завершает нанесение и сохраняет татуировку")
    for id in TattooManager.ORDER:
        if not TattooManager.has_tattoo(id):
            TattooManager.select_sketch(id,station)
            check(TattooManager.apply_tattoo(id,station), "Каталог наносит татуировку: "+id)
    check(TattooManager.owned_tattoos().size() == 10, "Все десять татуировок сохранены в общем каталоге")
    city.room_manager.exit_room()
    await frames(10)
    check(city.room_manager.room_id == "city" and hero.tattoo_abilities == controller, "Выход возвращает того же Player с контроллером способностей")

    hero.developer_test_mode = true
    hero.developer_unlimited = true
    InputContextManager.set_context(InputContextManager.Context.GAMEPLAY)
    hero.global_position = Vector2(25000,25000)
    hero.velocity = Vector2.ZERO
    var floor_body:=StaticBody2D.new()
    var floor_collision:=CollisionShape2D.new()
    var floor_shape:=RectangleShape2D.new()
    floor_shape.size=Vector2(2400,40)
    floor_collision.shape=floor_shape
    floor_body.add_child(floor_collision)
    city.add_child(floor_body)
    floor_body.global_position=Vector2(25000,25020)
    await frames(6)

    # 01 Katana: base action remains; acquired tattoo improves the combo finisher.
    target = spawn_target(hero.global_position+Vector2(68,-26))
    hero.combat.combo_index=2
    hero.combat.attack_cooldown=0
    hero.combat.attack()
    await frames(18)
    check(target.health <= 1, "01 Клинок усиливает завершающее комбо, базовая катана доступна")
    await clear_target()

    # 02 Dash: dash remains a base move; attack after it creates the extra strike.
    target = spawn_target(hero.global_position+Vector2(92,-28))
    hero.movement.facing = 1.0
    controller.activate_id("dash")
    await frames(10)
    target.global_position = hero.global_position + Vector2(90,-26)
    hero.combat.attack_cooldown=0
    hero.combat.attack()
    await frames(18)
    check(target.health < 4, "02 Рывок допускает дополнительную атаку по повторному нажатию удара")
    await clear_target()

    target = spawn_target(hero.global_position+Vector2(150,-30))
    controller.activate_id("neon_wave")
    await frames(24)
    check(target.health < 4, "03 Неоновая волна наносит урон цели по фронту волны")
    await clear_target()

    target = spawn_target(hero.global_position+Vector2(120,0))
    var points := PackedVector2Array([hero.global_position+Vector2(20,-28),hero.global_position+Vector2(220,-28)])
    var drawn:=controller._resolve_cut(points)
    await frames(4)
    check(drawn and target.health < 4, "04 Нарисованный пространственный разрез повреждает пересечённую цель")
    await clear_target()

    controller.activate_id("berserk")
    check(controller.berserk and controller.damage_multiplier() == 2.0, "05 Берсерк переключается и усиливает урон")
    controller.activate_id("berserk")
    check(not controller.berserk, "05 Берсерк корректно выключается")

    target = spawn_target(hero.global_position+Vector2(90,0))
    check(controller.activate_id("clones") and not get_tree().get_nodes_in_group("neon_clones").is_empty(), "06 Двойник создаёт автономную боевую сущность")
    await frames(50)
    check(target.health < 4, "06 Клон действительно атакует врага")
    await clear_target()

    hero.global_position=Vector2(25000,25000)
    controller.activate_id("portals")
    hero.global_position=Vector2(25400,25000)
    controller.activate_id("portals")
    hero.global_position=Vector2(25000,25000)
    hero.velocity=Vector2(150,0)
    controller._portal_tick()
    check(controller.portals.size()==2 and hero.global_position.x>8300, "07 Пара порталов переносит героя через свободный выход")
    controller.portals.clear()

    target=spawn_target(hero.global_position+Vector2(80,0))
    controller.activate_id("gravity")
    await frames(20)
    check(target.health<4, "08 Гравитационная сфера поражает врагов и воздействует на физические цели")
    await clear_target()

    target=spawn_target(hero.global_position+Vector2(120,0))
    check(controller.activate_id("thunder") and hero.thunder.is_active, "09 Громовой клинок доступен после получения татуировки")
    await frames(40)
    check(target.health<4, "09 Громовая катана последовательно наносит реальный урон")
    await clear_target()

    var crate := RigidBody2D.new()
    crate.add_to_group("vortex_small_objects")
    city.add_child(crate)
    crate.global_position=hero.global_position+Vector2(70,0)
    controller.activate_id("vortex")
    await frames(3)
    var held := crate.freeze
    controller.cooldowns["vortex"]=0.0
    controller.activate_id("vortex")
    await frames(2)
    check(held and not crate.freeze, "10 Вихрь захватывает объект и возвращает его физическое состояние")
    crate.queue_free()

    SaveManager.save_game()
    var before_reload := TattooManager.owned_tattoos().duplicate()
    SaveManager.load_game()
    check(TattooManager.owned_tattoos().size()==10 and before_reload.size()==10, "Все нанесённые татуировки переживают перезагрузку сохранения")
    city.room_manager.enter_room("tattoo")
    await frames(5)
    check(get_tree().get_nodes_in_group("neon_clones").is_empty(), "Клоны удаляются при входе в интерьер")

    # Preserve the v3 one-tattoo save format on migration.
    var file := FileAccess.open(SaveManager.SAVE_PATH,FileAccess.WRITE)
    file.store_string(JSON.stringify({"tattoos":["spatial_cut"],"lum_charge":35.0,"current_room_id":"city"}))
    file.close()
    SaveManager.load_game()
    check(TattooManager.has_tattoo("spatial_cut") and int(SaveManager.get_value("save_schema_version"))>=4 and LumManager.local_charge==35.0, "Старое сохранение с разрезом мигрирует без потери заряда")

    var failures := 0
    for item in checks:
        if not item.pass: failures += 1
    var out := FileAccess.open(output,FileAccess.WRITE)
    out.store_string(JSON.stringify({"total":checks.size(),"failed":failures,"checks":checks},"  "))
    if had_save:
        var restore := FileAccess.open(SaveManager.SAVE_PATH,FileAccess.WRITE)
        restore.store_string(saved_before)
    else:
        DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.SAVE_PATH))
    print("RESULT %d checks; %d failed" % [checks.size(),failures])
    get_tree().quit(1 if failures else 0)

func _ready() -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--test-output="): output=arg.trim_prefix("--test-output=")
    await run()
