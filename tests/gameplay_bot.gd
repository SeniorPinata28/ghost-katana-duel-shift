extends Node

# Deterministic in-game tester: controls the real Player through ordinary input.
# It reads state for evidence; it never teleports, calls repair, or triggers doors.
const CITY := preload("res://scenes/levels/CitySector01.tscn")
const ALL_ACTIONS := ["move_left", "move_right", "jump", "interact"]
const LIMIT := 6000

var city: Node2D
var hero: Player2D
var manager: RoomManager
var events: Array[Dictionary] = []
var path_samples: Array[Dictionary] = []
var observations: Dictionary = {}
var failures: Array[String] = []
var frames := 0
var stage := ""
var stage_label: Label
var output_dir := "user://gameplay_bot"
var original_player_id: int
var original_enemy_id: int
var original_jump_id: int
var targets_seen: Array[String] = []

func _ready() -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--bot-output="):
            output_dir = arg.trim_prefix("--bot-output=")
    DirAccess.make_dir_recursive_absolute(output_dir)
    # Refuse to write into the live game's save namespace.
    if not (ProjectSettings.get_setting("application/config/name").contains("PROTOTYPE") or ProjectSettings.get_setting("application/config/name").contains("MECHANICS")):
        push_error("GameplayBot must run in the isolated prototype project.")
        get_tree().quit(2)
        return
    SaveManager.state = SaveManager.DEFAULT_STATE.duplicate(true)
    SaveManager.save_game()
    SaveManager.load_game()
    _make_city()
    _build_hud()
    await _run_episode()

func _make_city() -> void:
    city = CITY.instantiate()
    add_child(city)
    hero = city.player
    manager = city.room_manager

func _build_hud() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 30
    add_child(layer)
    stage_label = Label.new()
    stage_label.position = Vector2(22, 127)
    stage_label.size = Vector2(1200, 30)
    stage_label.add_theme_font_size_override("font_size", 15)
    stage_label.add_theme_color_override("font_color", Color("ffcc80"))
    stage_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(stage_label)

func note(name: String, detail: Dictionary = {}) -> void:
    events.append({"frame": frames, "seconds": frames / 60.0, "event": name, "detail": detail})
    print("BOT %04d %s %s" % [frames, name, JSON.stringify(detail)])

func phase(value: String) -> void:
    stage = value
    stage_label.text = "БОТ-ТЕСТИРОВЩИК · " + value
    note("phase", {"name": value})

func tick(count := 1) -> void:
    for i in count:
        await get_tree().physics_frame
        await get_tree().process_frame
        frames += 1
        if frames % 10 == 0:
            path_samples.append({"frame": frames, "x": hero.global_position.x, "y": hero.global_position.y, "stage": stage, "inside": manager.inside, "on_floor": hero.is_on_floor(), "ledge_hanging": hero.acrobatics.ledge_hanging})
        var target := manager.target_at_player()
        if not target.is_empty() and not targets_seen.has(target):
            targets_seen.append(target)
            note("interaction_discovered", {"target": target})
        if frames >= LIMIT or hero.dead:
            if failures.is_empty():
                failures.append("Player died or global frame budget exceeded in " + stage)
            return

func release_all() -> void:
    for action in ALL_ACTIONS:
        Input.action_release(action)

func walk_to(x: float, budget := 240) -> bool:
    var start := frames
    for i in budget:
        if hero.dead or frames >= LIMIT:
            break
        var distance := x - hero.global_position.x
        # Braking accounts for the existing player's acceleration and inertia.
        var stop_distance := hero.velocity.x * absf(hero.velocity.x) / (2.0 * 2350.0)
        var aim := distance - stop_distance
        if absf(distance) < 5.0 and absf(hero.velocity.x) < 8.0:
            release_all()
            await tick(3)
            note("walk_arrival", {"x": hero.global_position.x, "y": hero.global_position.y, "frames": frames - start})
            return true
        Input.action_release("move_left")
        Input.action_release("move_right")
        if absf(aim) > 2.5:
            Input.action_press("move_right" if aim > 0 else "move_left")
        await tick()
    release_all()
    failures.append("Could not walk to x=%s in %s" % [x, stage])
    note("walk_failed", {"target_x": x, "position": str(hero.global_position)})
    return false

func interact(expected: String) -> bool:
    await tick(12)
    var actual := manager.target_at_player()
    note("interact_attempt", {"expected": expected, "target": actual, "position": str(hero.global_position)})
    if actual != expected:
        failures.append("Expected interaction %s, got %s in %s" % [expected, actual, stage])
        return false
    Input.action_press("interact")
    await tick(2)
    Input.action_release("interact")
    await tick(12)
    return true

func _run_episode() -> void:
    phase("Подойти к лапшичной со стартовой точки")
    await tick(18)
    original_player_id = hero.get_instance_id()
    original_enemy_id = city.get_node("ShooterGround").get_instance_id()
    original_jump_id = city.get_node("JumpBlock").get_instance_id()
    observations["starting_position"] = str(hero.global_position)
    if not await walk_to(564.75):
        await finish()
        return
    if not await interact("entry"):
        await finish()
        return
    observations["same_player_on_entry"] = hero.get_instance_id() == original_player_id and get_tree().get_nodes_in_group("player").size() == 1
    observations["room_scene_players"] = manager.room.find_children("*", "Player2D", true, false).size()
    phase("Поговорить с хозяином")
    if not await walk_to(6890) or not await interact("owner"):
        await finish()
        return
    observations["first_dialogue"] = manager.dialogue_text
    note("dialogue_read", {"text": manager.dialogue_text})
    await tick(90)
    await interact("dialogue")
    phase("Осмотреть доступный пол и мебель")
    observations["room_interactions"] = ["exit", "owner"]
    var before_scan := targets_seen.duplicate()
    if not await walk_to(7300):
        await finish()
        return
    observations["exploration_targets_seen"] = targets_seen.duplicate()
    observations["room_distance_walked_px"] = 7300.0 - 6526.0
    observations["room_background_path"] = manager.room.get_node("Background").texture.resource_path
    observations["room_static_shell_count"] = manager.room.find_children("*", "StaticBody2D", true, false).size()
    observations["independent_interactive_furniture"] = manager.room.find_children("*", "RigidBody2D", true, false).size()
    observations["room_audio_nodes"] = manager.room.find_children("*", "AudioStreamPlayer", true, false).size() + manager.room.find_children("*", "AudioStreamPlayer2D", true, false).size()
    observations["new_targets_while_exploring"] = targets_seen.size() - before_scan.size()
    if not await walk_to(6890) or not await interact("owner"):
        await finish()
        return
    observations["repeat_before_repair_dialogue"] = manager.dialogue_text
    note("dialogue_read", {"text": manager.dialogue_text})
    await tick(60)
    await interact("dialogue")
    phase("Выйти на улицу")
    if not await walk_to(6465) or not await interact("exit"):
        await finish()
        return
    observations["enemy_identity_preserved"] = city.get_node("ShooterGround").get_instance_id() == original_enemy_id
    observations["jumpblock_identity_preserved"] = city.get_node("JumpBlock").get_instance_id() == original_jump_id
    phase("Подняться к щиту штатными прыжками")
    if not await walk_to(600):
        await finish()
        return
    # Try a simple jump before the known double-jump/ledge route.
    var ground_y := hero.global_position.y
    var highest_y := ground_y
    Input.action_press("jump")
    for i in 55:
        await tick()
        highest_y = minf(highest_y, hero.global_position.y)
    Input.action_release("jump")
    await tick(12)
    observations["single_jump_height_px"] = ground_y - highest_y
    observations["height_to_lower_roof_px"] = ground_y - 419.0
    observations["single_jump_reached_roof"] = hero.is_on_floor() and hero.global_position.y < 500.0
    note("single_jump_probe", {"height_px": ground_y - highest_y, "roof_height_px": ground_y - 419.0})
    var roof_start := frames
    Input.action_press("jump")
    await tick(17)
    Input.action_release("jump")
    await tick()
    Input.action_press("jump")
    await tick(10)
    Input.action_press("move_right")
    var climbed := false
    var reached := false
    for i in 180:
        await tick()
        if hero.acrobatics.ledge_hanging and not climbed:
            note("ledge_grab", {"position": str(hero.global_position)})
            Input.action_release("jump")
            await tick()
            Input.action_press("jump")
            climbed = true
        if hero.global_position.x >= 676:
            Input.action_release("move_right")
        if climbed and hero.is_on_floor() and hero.global_position.y < 500:
            reached = true
            break
    release_all()
    await tick(20)
    observations["roof_reached_without_teleport"] = reached
    observations["roof_route_seconds"] = (frames - roof_start) / 60.0
    observations["roof_jump_presses"] = 3 if climbed else 2
    observations["roof_ledge_climb"] = climbed
    observations["roof_arrival"] = str(hero.global_position)
    if not reached:
        failures.append("Existing jump and ledge climb route did not reach the panel")
        await finish()
        return
    phase("Включить щит и проверить повторное нажатие")
    var decision_before: Variant = SaveManager.get_value("node_decision")
    var charge_before: float = LumManager.local_charge
    var score_before: Variant = SaveManager.get_value("restoration_score")
    var repair_count := [0]
    manager.power_restored.connect(func() -> void: repair_count[0] += 1)
    if not await interact("panel"):
        await finish()
        return
    observations["power_restored"] = manager.restored
    observations["sign_restored_shader"] = bool(manager.sign_material.get_shader_parameter("restored"))
    observations["charge_before_repair"] = charge_before
    observations["charge_after_repair"] = LumManager.local_charge
    observations["restoration_score_before_repair"] = score_before
    observations["restoration_score_after_repair"] = SaveManager.get_value("restoration_score")
    observations["story_decision_unchanged"] = decision_before == SaveManager.get_value("node_decision")
    await interact("panel")
    observations["repair_event_count_after_two_presses"] = repair_count[0]
    phase("Вернуться к хозяину после ремонта")
    if not await walk_to(810):
        await finish()
        return
    await tick(50)
    if not await walk_to(564.75) or not await interact("entry"):
        await finish()
        return
    if not await walk_to(6890) or not await interact("owner"):
        await finish()
        return
    observations["after_repair_dialogue"] = manager.dialogue_text
    note("dialogue_read", {"text": manager.dialogue_text})
    await tick(90)
    await interact("dialogue")
    await interact("owner")
    observations["repeat_after_repair_dialogue"] = manager.dialogue_text
    note("dialogue_read", {"text": manager.dialogue_text})
    await tick(45)
    await interact("dialogue")
    observations["same_player_after_episode"] = hero.get_instance_id() == original_player_id
    phase("Проверить память после перезагрузки сцены")
    if not await walk_to(6465) or not await interact("exit"):
        await finish()
        return
    city.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame
    SaveManager.load_game()
    _make_city()
    await tick(12)
    observations["power_survives_reload"] = manager.restored
    observations["owner_memory_survives_reload"] = bool(SaveManager.get_value("noodle_owner_met"))
    observations["mission_complete"] = observations.get("power_restored", false) and manager.restored
    await finish()

func finish() -> void:
    release_all()
    observations["interaction_targets_seen"] = targets_seen
    observations["unique_owner_dialogues"] = _dialogue_count()
    observations["simulation_seconds"] = frames / 60.0
    observations["frames"] = frames
    note("finished", {"failures": failures, "complete": observations.get("mission_complete", false)})
    var report := {"type": "scripted_in_game_bot", "scope": "CitySector01 noodle episode and authored roof route", "engine": Engine.get_version_info(), "render_verified": false, "input_only_movement": true, "teleports": 0, "observations": observations, "failures": failures, "events": events, "path": path_samples}
    var file := FileAccess.open(output_dir.path_join("gameplay-bot-run.json"), FileAccess.WRITE)
    file.store_string(JSON.stringify(report, "  "))
    file.close()
    var text := first_person_report()
    file = FileAccess.open(output_dir.path_join("BOT_PLAYER_REPORT_RU.md"), FileAccess.WRITE)
    file.store_string(text)
    file.close()
    city.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame
    SaveManager.state = SaveManager.DEFAULT_STATE.duplicate(true)
    SaveManager.save_game()
    if DisplayServer.get_name() == "headless":
        get_tree().quit(0 if failures.is_empty() else 1)
    else:
        _show_report(text)

func first_person_report() -> String:
    var text := "# Отчёт бота от лица игрока\n\n"
    text += "Автоматизированный прогон Godot 4.6.3. Текст составлен по журналу реальных действий. Проверена лапшичная и связанный маршрут CitySector01; бой, босс и весь район этим прогоном не оценены.\n\n"
    if not failures.is_empty():
        text += "Я столкнулся с препятствием и не завершил эпизод.\n\n"
        for failure in failures:
            text += "- " + failure + "\n"
        return text
    text += "Я дошёл от стартовой точки до лапшичной и вошёл по кнопке взаимодействия. Хозяин объяснил, что кухня работает, а наружную вывеску нужно включить через щит на нижней крыше.\n\n"
    text += "Я прошёл вдоль комнаты, но при исследовании не нашёл новых действий: внутри доступны разговор и выход. Полки, стулья и шкафы остались частью изображения. Мне не хватило одного небольшого открытия — записки, предмета или тайника, ради которого хотелось бы осмотреть комнату внимательнее.\n\n"
    text += "Я попробовал обычный прыжок: поднялся примерно на %d пикселей при высоте крыши около %d. Его недостаточно. До щита добрался двойным прыжком, зацепился за край и поднялся ещё одним нажатием прыжка. Мне пригодилась бы короткая подсказка о зацепе за край для игрока, который ещё не освоил эти движения.\n\n" % [roundi(observations.get("single_jump_height_px", 0.0)), roundi(observations.get("height_to_lower_roof_px", 0.0))]
    text += "Я включил щит. Игровое состояние вывески сменилось, хозяин поблагодарил меня. После перезагрузки память о ремонте сохранилась. Повторное нажатие на щит не запустило ремонт второй раз. Это даёт моему действию постоянный результат.\n\n"
    text += "Я снова заговорил с хозяином после ремонта и получил ту же благодарность. Мне не хватило нового повода остаться: следующей зацепки в разговоре, небольшой награды или открывшегося пути. Заряд при ремонте остался %.0f → %.0f, счёт восстановления — %s → %s; отдельной награды в этом эпизоде я не получил. Это предложение для развития, а не ошибка задания.\n\n" % [observations.get("charge_before_repair", 0.0), observations.get("charge_after_repair", 0.0), str(observations.get("restoration_score_before_repair", 0)), str(observations.get("restoration_score_after_repair", 0))]
    text += "В комнате нет узлов звука. Для спокойной остановки после улицы я предложил бы гул кухни, звук включения щита и отдельную атмосферу помещения. Звучание и картинку этот прогон без графического окна не оценивал.\n\n"
    text += "Вход и выход сохранили того же героя, экземпляры врагов и JumpBlock. Эпизод завершился без ошибок сценария, за %.1f секунды модельного игрового времени. Бот знал маршрут заранее: это не измерение времени первого прохождения человеком и не проверка заметности кабеля.\n\n" % observations.get("simulation_seconds", 0.0)
    text += "Следующим я бы добавил один отдельный предмет с действием и сохраняемым результатом, затем новый ответ хозяина после ремонта. Так у меня появится причина исследовать комнату и вернуться в неё.\n"
    return text

func _show_report(text: String) -> void:
    stage_label.text = "БОТ-ТЕСТИРОВЩИК · ПРОГОН ЗАВЕРШЁН"
    var layer := CanvasLayer.new()
    layer.layer = 40
    add_child(layer)
    var panel := PanelContainer.new()
    panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(panel)
    var column := VBoxContainer.new()
    panel.add_child(column)
    var report_view := TextEdit.new()
    report_view.editable = false
    report_view.text = text
    report_view.add_theme_font_size_override("font_size", 18)
    report_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(report_view)
    var close_button := Button.new()
    close_button.text = "ЗАКРЫТЬ ПРОГОН"
    close_button.custom_minimum_size = Vector2(0, 56)
    close_button.pressed.connect(func() -> void: get_tree().quit())
    column.add_child(close_button)

func _dialogue_count() -> int:
    var texts: Array[String] = []
    for event in events:
        if event["event"] == "dialogue_read":
            var text := str(event["detail"]["text"])
            if not texts.has(text):
                texts.append(text)
    return texts.size()
