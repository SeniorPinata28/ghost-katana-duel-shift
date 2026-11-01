extends Node2D

const STUDIO_SCRIPT := preload("res://scripts/world/tattoo_studio_station.gd")

const ROOM_MANAGER_SCRIPT := preload("res://scripts/interior/room_manager.gd")

const CONTROLS_SCRIPT := preload("res://scripts/ui/mobile_controls.gd")

var city_expansion: Node2D
var sandbox_controller: Node
var test_room: Node
var ability_runtime: LumAbilityRuntime
var tattoo_lab: Node
var studio_station: Node
var room_manager: RoomManager
var player: Player2D
var hud: Label
var objective: Label
var boss: IsolationOverseer
var boss_started := false
var accident: AccidentSequence
var objective_time_left := 0.0

func _ready() -> void:
    NeonLineManager.spatial_cut_failed.connect(_on_cut_failed)
    _install_input_map()
    GameManager.start_level_session()
    DistrictStateManager.load_from_save()
    _build_world()
    _build_player()
    _build_ui()
    room_manager = ROOM_MANAGER_SCRIPT.new() as RoomManager
    room_manager.name = "RoomManager"
    add_child(room_manager)
    room_manager.setup(self, player)
    player.tattoo_abilities=preload("res://scripts/abilities/tattoo_ability_controller.gd").new()
    player.tattoo_abilities.name="TattooAbilityController"
    add_child(player.tattoo_abilities)
    player.tattoo_abilities.setup(self,player)
    studio_station = STUDIO_SCRIPT.new()
    studio_station.name = "TattooStudioStation"
    add_child(studio_station)
    studio_station.setup(self, player)
    ability_runtime=preload("res://scripts/abilities/ability_runtime.gd").new()
    ability_runtime.name="AbilityRuntime"
    add_child(ability_runtime)
    ability_runtime.setup(self,player)
    tattoo_lab=preload("res://scripts/abilities/tattoo_lab_ui.gd").new()
    tattoo_lab.name="TattooLab"
    add_child(tattoo_lab)
    tattoo_lab.setup(self,player,ability_runtime)
    var story_route := preload("res://scripts/world/story_route_168.gd").new()
    story_route.name = "StoryRoute168"
    add_child(story_route)
    story_route.setup(player)
    NarrativeStateManager.beat_changed.connect(_on_story_beat_changed)
    _update_story_objective()
    city_expansion=preload("res://scenes/sandbox/CityExpansion.tscn").instantiate()
    add_child(city_expansion)
    city_expansion.setup(self,player)
    (player.get_node("Camera2D") as Camera2D).limit_right=18500
    (player.get_node("Camera2D") as Camera2D).limit_top=-5000
    var world_store:=preload("res://scripts/world/world_state_store.gd").new()
    world_store.name="WorldStateStore"
    add_child(world_store)
    world_store.setup(self)
    room_manager.restore_saved_room()
    test_room=preload("res://scripts/testing/integrated_test_room.gd").new()
    test_room.name="TestRoomController"
    add_child(test_room)
    test_room.setup(self,player)
    sandbox_controller=preload("res://scripts/sandbox/city_sandbox_controller.gd").new()
    sandbox_controller.name="CitySandboxController"
    add_child(sandbox_controller)
    sandbox_controller.setup(self,player,city_expansion)
    LightNetworkManager.apply_district_state(DistrictStateManager.grid_state)
    queue_redraw()

func _install_input_map() -> void:
    var bindings := {
        "move_left": [KEY_A, KEY_LEFT],
        "move_right": [KEY_D, KEY_RIGHT],
        "move_down": [KEY_S, KEY_DOWN],
        "jump": [KEY_SPACE],
        "aim_up": [KEY_W, KEY_UP],
        "attack": [KEY_J],
        "punch": [KEY_H],
        "spatial_cut": [KEY_F],
        "shoot": [KEY_L],
        "reload": [KEY_R],
        "dash": [KEY_U],
        "blast": [KEY_O],
        "focus": [KEY_K],
        "neon": [KEY_I],
        "interact": [KEY_E],
        "tattoo_cycle": [KEY_Z],
        "tattoo_activate": [KEY_X]
    }
    for action in bindings:
        if InputMap.has_action(action):
            continue
        InputMap.add_action(action)
        for key_code in bindings[action]:
            var event := InputEventKey.new()
            event.physical_keycode = key_code
            InputMap.action_add_event(action, event)

func _process(delta: float) -> void:
    objective_time_left = maxf(0.0, objective_time_left - delta)
    if objective != null:
        objective.visible = objective_time_left > 0.0 and not SaveManager.test_session_active
    if player == null:
        return
    if player.global_position.y > 780.0 and not player.dead:
        player.take_hit(0.0)

func _build_world() -> void:
    var rooftop_terminal := get_node_or_null("RooftopTerminal") as RooftopTerminal
    if rooftop_terminal != null and not rooftop_terminal.activated.is_connected(_on_rooftop_terminal_activated):
        rooftop_terminal.activated.connect(_on_rooftop_terminal_activated)

    boss = get_node_or_null("Boss") as IsolationOverseer
    if boss != null:
        if not boss.phase_changed.is_connected(_on_boss_phase_changed):
            boss.phase_changed.connect(_on_boss_phase_changed)
        if not boss.defeated.is_connected(_on_boss_defeated):
            boss.defeated.connect(_on_boss_defeated)

    accident = get_node_or_null("GameplayObjects/AccidentSequence") as AccidentSequence
    if accident != null:
        accident.objective_changed.connect(_set_objective)
        accident.sequence_completed.connect(_on_accident_completed)
    var distribution := get_node_or_null("GameplayObjects/DistributionNode") as DistributionNode
    if distribution != null:
        distribution.decision_made.connect(_on_decision)
    var boss_trigger := get_node_or_null("GameplayObjects/BossTrigger") as Area2D
    if boss_trigger != null:
        boss_trigger.body_entered.connect(_on_boss_trigger_entered)

func _build_player() -> void:
    player = get_node_or_null("Player") as Player2D
    if player == null:
        push_error("CitySector01: Player scene instance is missing.")
        return
    player.global_position = GameManager.checkpoint
    if not player.died.is_connected(_on_death):
        player.died.connect(_on_death)
    var camera := player.get_node_or_null("Camera2D") as PlayerCamera
    if camera != null:
        camera.setup(player)

func _build_ui() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 10
    add_child(layer)
    hud = _label("", Vector2(92.0, 18.0), Vector2(220.0, 28.0), 14, Color("e7f6ff"))
    layer.add_child(hud)
    LumManager.charge_changed.connect(_on_charge_changed)
    player.weapon.ammo_changed.connect(_on_ammo_changed)
    _refresh_hud()
    objective = _label("", Vector2(22.0, 52.0), Vector2(760.0, 26.0), 14, Color("7cff6b"))
    objective.visible = false
    layer.add_child(objective)
    var controls := CONTROLS_SCRIPT.new()
    controls.name="MobileControls"
    add_child(controls)

func _on_charge_changed(_current: float, _maximum: float) -> void:
    _refresh_hud()

func _on_ammo_changed(_current: int, _maximum: int) -> void:
    _refresh_hud()

func _refresh_hud() -> void:
    if hud == null or player == null or player.weapon == null:
        return
    hud.text = "ЛЮМ  %03d" % int(LumManager.local_charge)

func _set_objective(text_value: String) -> void:
    if objective != null:
        objective.text = text_value
        objective_time_left = 4.5
        objective.visible = true

func _on_accident_completed() -> void:
    GameManager.set_checkpoint(Vector2(2060.0, 540.0))

func _on_rooftop_terminal_activated(active: bool) -> void:
    _set_objective("ТЕРМИНАЛ КРЫШИ: %s" % ("АКТИВИРОВАН" if active else "ОТКЛЮЧЁН"))

func _on_decision(decision: String) -> void:
    _set_objective("РЕШЕНИЕ ПРИНЯТО: %s. ПРОДВИГАЙТЕСЬ К ЗОНЕ ИЗОЛЯЦИИ" % decision.to_upper())

func _on_boss_trigger_entered(body: Node2D) -> void:
    if boss_started or not (body is Player2D):
        return
    if DistrictStateManager.node_decision == "none":
        _set_objective("СНАЧАЛА ИЗМЕНИТЕ СОСТОЯНИЕ РАСПРЕДЕЛИТЕЛЬНОГО УЗЛА")
        return
    boss_started = true
    boss.activate(player)
    _set_objective("НАДЗИРАТЕЛЬ ИЗОЛЯЦИИ: РАЗРУШЬТЕ БРОНЮ")

func _on_boss_phase_changed(phase: int) -> void:
    if phase == 2:
        _set_objective("ФАЗА 2: НАДЗИРАТЕЛЬ ПЕРЕШЁЛ К ПРЕСЛЕДОВАНИЮ")

func _on_boss_defeated() -> void:
    AuroraDirector.set_lockdown(false)
    GameManager.complete_level()
    SaveManager.set_value("level_1_complete", true, true)
    _set_objective("СЕКТОР ПРОЙДЕН. СОСТОЯНИЕ РАЙОНА СОХРАНЕНО")

func _on_death() -> void:
    if test_room!=null and test_room.active:
        test_room.call_deferred("reset_hero")
        return
    _set_objective("СИГНАЛ ПОТЕРЯН — ВОЗВРАТ К КОНТРОЛЬНОЙ ТОЧКЕ")
    await get_tree().create_timer(0.65).timeout
    Engine.time_scale = 1.0
    get_tree().reload_current_scene()

func _label(text_value: String, position_value: Vector2, size: Vector2, font_size: int, color: Color) -> Label:
    var label := Label.new()
    label.text = text_value
    label.position = position_value
    label.size = size
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    return label

func _draw() -> void:
    pass

func _on_story_beat_changed(_beat: String) -> void:
    _update_story_objective()

func _update_story_objective() -> void:
    if SaveManager.get_value("level_1_complete", false):
        _set_objective("СЕКТОР ПРОЙДЕН. СОСТОЯНИЕ РАЙОНА СОХРАНЕНО")
    elif SaveManager.get_value("object_animation_sketch_found", false):
        _set_objective("ВТОРОЙ РИСУНОК: СВЕДЕНИЯ СОХРАНЕНЫ. ИЗУЧИТЕ ИХ В САЛОНЕ")
    elif SaveManager.get_value("aurora_anomaly_detected", false):
        _set_objective("АВРОРА ОБНАРУЖИЛА АНОМАЛИЮ: ИССЛЕДУЙТЕ ЗАПИСЬ У САЛОНА")
    elif DistrictStateManager.node_decision != "none":
        _set_objective("РЕШЕНИЕ СЕТИ ПРИНЯТО. ДОБЕРИТЕСЬ ДО НАДЗИРАТЕЛЯ")
    elif SaveManager.get_value("first_cut_mastered", false):
        _set_objective("ПРОСТРАНСТВЕННЫЙ РАЗРЕЗ ОСВОЕН. ИССЛЕДУЙТЕ РАЙОН И УЗЕЛ СЕТИ")
    elif TattooManager.has_tattoo("spatial_cut"):
        _set_objective("ПРОВЕРЬТЕ РИСУНОК НА МИШЕНИ СЛЕВА ОТ САЛОНА: НАЖМИТЕ РАЗРЕЗ / F")
    elif LumManager.has_neon_access():
        _set_objective("КРАСКА ОТКЛИКАЕТСЯ НА ЛЮМА: ВЕРНИТЕСЬ В САЛОН И НАНЕСИТЕ ЭСКИЗ")
    else:
        _set_objective("РЯДОМ С САЛОНОМ АВАРИЯ: ДОБЕРИТЕСЬ ДО ПОДСТАНЦИИ И ПОМОГИТЕ")

func _on_cut_failed(reason: String) -> void:
    _set_objective(reason)
    await get_tree().create_timer(1.5).timeout
    _update_story_objective()
