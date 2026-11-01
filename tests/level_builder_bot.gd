extends "res://tests/gameplay_bot.gd"

# Level-design probes run in the live scene with ordinary input. They expose
# progression assumptions; a failed bot strategy does not prove human impossibility.
var probe := "story"
var accident: AccidentSequence
var terminal: RooftopTerminal
var actions: Array[Dictionary] = []
var min_roof_probe_y := 9999.0
var shooting_age := 0
var shot_held := false

func _ready() -> void:
    output_dir = "user://level_builder_bot"
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--probe="):
            probe = arg.trim_prefix("--probe=")
    await super._ready()

func _run_episode() -> void:
    accident = city.get_node("GameplayObjects/AccidentSequence")
    terminal = city.get_node("RooftopTerminal")
    # Keep fatal hits intact, but let the probe record death instead of reloading
    # its own harness while it writes evidence.
    if hero.died.is_connected(city._on_death):
        hero.died.disconnect(city._on_death)
    observations["probe"] = probe
    observations["default_animation_test_unlock"] = hero.animation_test_unlock
    observations["lum_dormant_at_start"] = not LumManager.has_neon_access()
    observations["existing_building_instances"] = 1
    observations["authored_level_width_px"] = 4900
    observations["initial_objective"] = city.objective.text
    observations["city_audio_nodes"] = city.find_children("*", "AudioStreamPlayer", true, false).size() + city.find_children("*", "AudioStreamPlayer2D", true, false).size()
    if probe.begins_with("story"):
        hero.set_animation_test_unlock(false)
        await _story_probe()
    else:
        await _roof_bypass_probe()
    await finish()

func _story_probe() -> void:
    phase("Сюжетный режим: закрытые способности до аварии")
    await tick(18)
    await walk_to(564.75)
    await interact("entry")
    await walk_to(6890)
    await interact("owner")
    observations["owner_pre_awakening_request"] = manager.dialogue_text
    await interact("dialogue")
    await walk_to(6465)
    await interact("exit")
    await walk_to(600)
    phase("Проверить раннее задание на крышу без разблокировки")
    Input.action_press("jump")
    await tick(17)
    Input.action_release("jump")
    await tick()
    Input.action_press("jump")
    var air_jumps_before := hero.acrobatics.air_jumps_remaining
    for i in 50:
        await tick()
        min_roof_probe_y = minf(min_roof_probe_y, hero.global_position.y)
    release_all()
    await tick(15)
    observations["early_roof_probe_min_y"] = min_roof_probe_y
    observations["early_roof_probe_air_jumps_used"] = air_jumps_before - hero.acrobatics.air_jumps_remaining
    observations["early_roof_reached"] = hero.global_position.y < 500
    observations["early_neon_access"] = hero.has_neon_access()
    note("early_roof_probe", {"reached": observations["early_roof_reached"], "neon_access": hero.has_neon_access(), "minimum_y": min_roof_probe_y})
    phase("Добраться до аварии через первую встречу с дроном")
    await _ground_traverse(1510, 750)
    observations["accident_active"] = accident.active
    observations["accident_core_reached"] = accident.core_reached
    observations["first_combat_survived"] = not hero.dead
    if hero.dead:
        note("strategy_stopped", {"reason": "first combat death", "position": str(hero.global_position)})
        return
    if accident.active:
        if not accident.core_reached:
            await _ground_traverse(accident.global_position.x + accident.crawl_distance, 160)
        observations["accident_core_reached"] = accident.core_reached
        observations["accident_start_x"] = accident.start_x
        observations["actual_connect_threshold_x"] = accident.start_x + accident.crawl_distance
        observations["drawn_core_x"] = accident.global_position.x + accident.crawl_distance
        phase("Соединиться с ядром через обычную кнопку Неон")
        Input.action_press("neon")
        await tick(100)
        Input.action_release("neon")
        await tick(3)
        observations["awakening_completed"] = accident.completed
        observations["neon_unlocked_after_accident"] = hero.has_neon_access()
        observations["objective_after_accident"] = city.objective.text
    if hero.has_neon_access():
        phase("Исследовать второй участок через крыши")
        await _fly_to(Vector2(2050, 260), 400)
        observations["second_sector_reached"] = hero.global_position.x >= 2000

func _ground_traverse(goal: float, budget: int) -> void:
    Input.action_press("move_right")
    for i in budget:
        if hero.dead or frames >= LIMIT:
            break
        if hero.global_position.x >= goal:
            break
        var enemy: Node2D = _nearest_enemy()
        Input.action_press("move_right")
        shooting_age += 1
        if shot_held and shooting_age % 36 == 2:
            Input.action_release("shoot")
            shot_held = false
        if enemy != null:
            var offset := enemy.global_position - hero.global_position
            if probe == "story_cautious" and offset.x > 0 and offset.length() < 380:
                Input.action_release("move_right")
            if offset.x > 0 and offset.length() < 370:
                if shooting_age % 36 == 0:
                    if offset.y < -200:
                        Input.action_press("aim_up")
                    else:
                        Input.action_release("aim_up")
                    Input.action_press("shoot")
                    shot_held = true
                    actions.append({"frame": frames, "action": "shoot", "target": enemy.name})
                if offset.length() < 110 and hero.has_neon_access() and hero.neon.dash_cooldown <= 0:
                    Input.action_press("dash")
                else:
                    Input.action_release("dash")
        await tick()
    release_all()
    Input.action_release("shoot")
    Input.action_release("aim_up")
    Input.action_release("dash")
    note("ground_leg_end", {"x": hero.global_position.x, "dead": hero.dead, "shots_attempted": actions.size()})

func _nearest_enemy() -> Node2D:
    var nearest: Node2D
    var distance := 100000.0
    for enemy in city.get_children():
        if enemy is AuroraDrone or enemy is AuroraShooter:
            var current := hero.global_position.distance_to(enemy.global_position)
            if current < distance:
                distance = current
                nearest = enemy
    return nearest

func _roof_bypass_probe() -> void:
    phase("Текущий режим: проверить обход сюжетной аварии по воздуху")
    await tick(18)
    observations["default_player_has_neon"] = hero.has_neon_access()
    if not hero.has_neon_access():
        failures.append("Current player has no early flight; bypass probe not applicable")
        return
    await _fly_to(Vector2(4254, 250), 1400)
    if hero.dead:
        return
    observations["position_at_terminal"] = str(hero.global_position)
    observations["terminal_reached"] = terminal.player_inside
    observations["accident_skipped"] = not accident.active and not accident.completed
    observations["lum_still_dormant_at_terminal"] = not LumManager.has_neon_access()
    if terminal.player_inside:
        phase("Проверить награду повторного переключения терминала")
        var before := LumManager.local_charge
        for i in 4:
            Input.action_press("interact")
            await tick(2)
            Input.action_release("interact")
            await tick(12)
        observations["terminal_charge_before"] = before
        observations["terminal_charge_after_four_presses"] = LumManager.local_charge
        observations["terminal_active_after_four_presses"] = terminal.active
    if probe == "current_decision":
        phase("Выбрать отключение сети через настоящую консоль")
        await _fly_to(Vector2(3820, 600), 700)
        var console := city.get_node("GameplayObjects/DistributionNode/Shutdown")
        observations["shutdown_console_reached"] = console.player_inside
        Input.action_press("interact")
        await tick(75)
        Input.action_release("interact")
        observations["decision_chosen"] = DistrictStateManager.node_decision
        observations["network_door_open_after_choice"] = city.get_node("DarkRouteDoor").open
        observations["civilian_safety_after_choice"] = DistrictStateManager.civilian_safety
        observations["alert_after_choice"] = AuroraDirector.alert_level
    phase("Проверить доступность финальной части без решения узла")
    await _fly_to(Vector2(4750, 590), 600)
    observations["final_section_reached_x"] = hero.global_position.x
    observations["node_decision_at_final"] = DistrictStateManager.node_decision
    observations["boss_started_without_decision"] = city.boss_started
    observations["game_complete_at_final"] = GameManager.level_complete
    observations["objective_at_final"] = city.objective.text

func _fly_to(goal: Vector2, budget: int) -> void:
    Input.action_press("neon")
    await tick(2)
    Input.action_release("neon")
    var last_x := hero.global_position.x
    var stalled := 0
    var bypass_y := 0.0
    var bypass_until_x := 0.0
    for i in budget:
        if hero.dead or frames >= LIMIT:
            break
        if hero.neon.flight_left < 1.0:
            Input.action_press("neon")
            await tick(2)
            Input.action_release("neon")
        var offset := goal - hero.global_position
        if offset.length() < 6:
            break
        for action in ["move_left", "move_right", "jump", "move_down"]:
            Input.action_release(action)
        if absf(offset.x) > 3:
            Input.action_press("move_right" if offset.x > 0 else "move_left")
        if absf(offset.y) > 3:
            Input.action_press("move_down" if offset.y > 0 else "jump")
        if absf(offset.x) > 80 and absf(hero.global_position.x - last_x) < 0.2:
            stalled += 1
        else:
            stalled = 0
        if stalled > 12:
            bypass_y = hero.global_position.y - 110.0
            bypass_until_x = hero.global_position.x + 190.0 * signf(offset.x)
            note("obstacle_bypass", {"x": hero.global_position.x, "y": hero.global_position.y, "above_y": bypass_y})
            stalled = 0
        var enemy := _nearest_enemy()
        if enemy != null:
            var danger := enemy.global_position - hero.global_position
            if danger.x > 0 and danger.x < 220 and absf(danger.y) < 110:
                bypass_y = enemy.global_position.y - 160.0
                bypass_until_x = enemy.global_position.x + 140.0
        if bypass_until_x > hero.global_position.x and bypass_y != 0.0:
            Input.action_release("move_down")
            if hero.global_position.y > bypass_y:
                Input.action_press("jump")
            else:
                Input.action_release("jump")
        last_x = hero.global_position.x
        # Raise above the accident trigger before travelling through its x range.
        if goal.y < 300 and hero.global_position.y > 300 and hero.global_position.x < 900:
            Input.action_release("move_right")
            Input.action_press("jump")
        await tick()
    release_all()
    Input.action_release("move_down")
    note("flight_leg_end", {"goal": str(goal), "position": str(hero.global_position), "dead": hero.dead})

func finish() -> void:
    release_all()
    for action in ["neon", "move_down", "shoot", "aim_up", "dash"]:
        Input.action_release(action)
    observations["frames"] = frames
    observations["end_position"] = str(hero.global_position)
    observations["player_dead"] = hero.dead
    observations["simulation_frame_seconds"] = frames / 60.0
    note("finished", {"probe": probe, "dead": hero.dead})
    var file := FileAccess.open(output_dir.path_join("level-builder-" + probe + ".json"), FileAccess.WRITE)
    file.store_string(JSON.stringify({"scope": "CitySector01 progression probes", "probe": probe, "teleports": 0, "input_only": true, "render_verified": false, "observations": observations, "navigation_failures": failures, "events": events, "combat_actions": actions, "path": path_samples}, "  "))
    file.close()
    city.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame
    SaveManager.state = SaveManager.DEFAULT_STATE.duplicate(true)
    SaveManager.save_game()
    get_tree().quit()
