class_name RoomManager
extends Node

signal room_changed(inside: bool)
signal room_transitioned(from_id: String, to_id: String)
signal power_restored

const ROOM_SCENE := preload("res://scenes/interior/noodle_room.tscn")
const PANEL_IMAGE := preload("res://assets/environment/noodle_episode/roof_power_panel.png")
const ROOM_ORIGIN := Vector2(6400, 0)
const PANEL_POSITION := Vector2(681, 394)
const STREET_RETURN := Vector2(510, 617)

var city: Node2D
var player: Player2D
var camera: PlayerCamera
var room: Node2D
var sandbox_return_position:=Vector2.INF
var inside := false
var room_id := "city"
var rooms: Dictionary = {}
var option_actions: Array[Callable] = []
var options_box: VBoxContainer
var option_buttons: Array[Button] = []
var seated := false
var ramen_served := false
var seat_pose: Node2D
var bowl: Node2D
var autosave_left := 2.0
var restored := false
var dialogue_open := false
var dialogue_text := ""
var current_target := ""
var ui_layer: CanvasLayer
var prompt: Label
var interaction_button: Button
var dialogue_box: PanelContainer
var dialogue_label: Label
var quest_label: Label
var panel: Node2D
var panel_indicator: Polygon2D
var cable: Line2D
var sign_material: ShaderMaterial
var street_states: Array[Dictionary] = []
var camera_state: Dictionary = {}
var street_context: int
var dialogue_context: int
var interaction_cooldown := 0.0

func setup(level: Node2D, hero: Player2D) -> void:
    city = level
    player = hero
    SaveManager.game_loaded.connect(_on_game_loaded)
    camera = player.get_node("Camera2D") as PlayerCamera
    restored = bool(SaveManager.get_value("noodle_power_restored", false))
    process_priority = -50
    var scenes := {"noodle":ROOM_SCENE, "tattoo":preload("res://scenes/interior/TattooRoom.tscn"), "bedroom":preload("res://scenes/interior/BedroomRoom.tscn"), "bathroom":preload("res://scenes/interior/BathroomRoom.tscn"), "lab":preload("res://scenes/abilities/AbilityLab.tscn"), "yard":preload("res://scenes/abilities/ServiceYard.tscn"), "hero_test":preload("res://scenes/testing/HeroTestFloor.tscn")}
    for id in scenes:
        var instance: Node2D = scenes[id].instantiate()
        city.add_child(instance)
        instance.global_position = ROOM_ORIGIN
        instance.scale = Vector2.ONE if id in ["lab","yard","hero_test"] else Vector2(0.4,0.4)
        instance.hide()
        instance.process_mode = Node.PROCESS_MODE_DISABLED
        rooms[id] = instance
    room = rooms.noodle
    _build_panel_and_cable()
    _build_sign_mask()
    _build_ui()
    _refresh_power_visuals()
    get_viewport().size_changed.connect(_resize_ui)

func _process(delta: float) -> void:
    if not is_instance_valid(player) or player.dead:
        return
    interaction_cooldown = maxf(0.0, interaction_cooldown - delta)
    autosave_left -= delta
    if autosave_left <= 0 and not player.dead:
        autosave_left = 2.0
        persist_position()
    if dialogue_open and seated:
        dialogue_box.position.y=82
        dialogue_box.size.y=225
    current_target = target_at_player()
    _refresh_prompt()
    if dialogue_open and Input.is_action_just_pressed("ui_cancel"):
        close_dialogue()
        return
    if Input.is_action_just_pressed("interact"):
        request_interaction()

func _input(event: InputEvent) -> void:
    if dialogue_open and event is InputEventKey and event.pressed and not event.echo:
        var index: int = event.physical_keycode - KEY_1
        if index >= 0 and index < option_buttons.size():
            _choose(index)
            get_viewport().set_input_as_handled()
            return
    if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION and (dialogue_open or interaction_button.visible):
        get_viewport().set_input_as_handled()
        return
    if dialogue_open and event is InputEventScreenTouch and event.pressed:
        for i in option_buttons.size():
            if option_buttons[i].get_global_rect().has_point(event.position):
                _choose(i)
                get_viewport().set_input_as_handled()
                return
    # Touch is routed before the mobile combat overlay can consume it.
    if event is InputEventScreenTouch and event.pressed and interaction_button != null:
        if interaction_button.visible and interaction_button.get_global_rect().has_point(event.position):
            request_interaction()
            get_viewport().set_input_as_handled()

func target_at_player() -> String:
    if dialogue_open:
        return "dialogue"
    if inside:
        if InputContextManager.context != InputContextManager.Context.ROOM and room_id not in ["lab","yard","hero_test"]:
            return ""
        return str(room.interaction_at(player))
    if not InputContextManager.gameplay_enabled():
        return ""
    var center := player.global_position + Vector2(0, -34)
    if center.distance_to(Vector2(930,583)) < 42 and SaveManager.get_value("first_cut_mastered",false): return "yard_entry"
    if center.distance_to(PANEL_POSITION) <= 64.0:
        return "panel"
    if center.distance_to(Vector2(689,583)) < 42:
        return "tattoo_entry"
    var collider := city.get_node("Building/Entrance/CollisionShape2D") as CollisionShape2D
    var size := (collider.shape as RectangleShape2D).size
    var local_feet := collider.to_local(player.global_position)
    var scale_value := collider.global_scale.abs()
    var body := Rect2(local_feet + Vector2(-18, -68) / scale_value, Vector2(36, 68) / scale_value)
    if Rect2(-size * 0.5, size).intersects(body):
        return "entry"
    return ""

func request_interaction() -> bool:
    if interaction_cooldown > 0.0 or player.dead:
        return false
    var target := target_at_player()
    if target.is_empty() or not InputContextManager.consume_interaction():
        return false
    interaction_cooldown = 0.16
    match target:
        "entry": enter_room()
        "yard_entry": enter_room("yard")
        "lab_exit": enter_room("tattoo") if room_id=="lab" else exit_room()
        "lab_record":
            if room.collect_record(): show_options("ЗАПИСЬ ПОЛУЧЕНА · Способ решения: "+room.solution,["ПРОДОЛЖИТЬ"],[close_dialogue])
            else: show_options("Сначала откройте проход: механизм, груз на плите или бой со стражем.",["ПОНЯТНО"],[close_dialogue])
        "tattoo_entry": enter_room("tattoo")
        "bedroom_door": show_options("МОЙ ДОМ", ["В САЛОН", "В ВАННУЮ"], [func(): enter_room("tattoo"),func(): enter_room("bathroom")])
        "bathroom_exit": enter_room("bedroom")
        "tattoo_door": show_options("КУДА ИДТИ?",["НА УЛИЦУ", "В СПАЛЬНЮ", "В ЛАПШИЧНУЮ", "ТЕСТОВАЯ КОМНАТА"],[exit_room,func(): enter_room("bedroom"),func(): enter_room("noodle"),func(): city.test_room.enter_test()])
        "noodle_home": enter_room("tattoo")
        "workbench", "chair", "pigments": city.studio_station.open_studio(current_target,true)
        "mirror": show_options("ЗЕРКАЛО · МОИ РИСУНКИ\n" + ("Пространственный разрез нанесён" if TattooManager.has_tattoo("spatial_cut") else "Неоновые рисунки пока не нанесены"),["ОСМОТРЕТЬ РУКУ", "ЗАКРЫТЬ"],[func(): show_arm_view(),close_dialogue])
        "seat": sit_at_counter()
        "exit": exit_room()
        "owner": talk_to_owner()
        "panel": repair_power()
        "dialogue": close_dialogue()
    return true

func enter_room(destination := "noodle", spawn_name := "EntrySpawn", restore_saved := false) -> void:
    if player.dead or not rooms.has(destination): return
    if room_id=="hero_test" and destination!="hero_test" and city.test_room.active:
        city.test_room.leave_test()
        return
    var old_id := room_id
    if dialogue_open: close_dialogue()
    if seated: stand_up()
    if is_instance_valid(city.studio_station) and city.studio_station.menu_open:
        city.studio_station.force_close()
    _settle_player()
    NeonLineManager.clear_lines()
    if not inside:
        street_context = InputContextManager.context
        _save_camera()
        street_states.clear()
        for child in city.get_children():
            if child == player or child in rooms.values() or child == self or child == city.studio_station or child.name in ["TattooLab", "AbilityRuntime", "TestRoomController", "CitySandboxController", "TattooAbilityController"] or child is CanvasLayer or child.is_queued_for_deletion(): continue
            if child.has_method("suspend_ui"): child.suspend_ui()
            var state := {"node":child,"process_mode":child.process_mode}
            if child is CanvasItem:
                state["visible"] = child.visible
                child.hide()
            child.process_mode = Node.PROCESS_MODE_DISABLED
            street_states.append(state)
    else:
        room.hide()
        room.process_mode = Node.PROCESS_MODE_DISABLED
    inside = true
    room_id = destination
    room = rooms[destination]
    if room_id in ["lab","yard","hero_test"]:
        room.runtime=city.ability_runtime
        room.active_area=true
    room.show()
    room.process_mode = Node.PROCESS_MODE_INHERIT
    var marker := room.get_node(spawn_name) as Marker2D
    player.global_position = marker.global_position
    if restore_saved:
        var saved := Vector2(float(SaveManager.get_value("room_x",marker.position.x)),float(SaveManager.get_value("room_y",marker.position.y)))
        if _safe_local_position(saved): player.global_position = room.to_global(saved)
    player.velocity = Vector2.ZERO
    player.movement.facing = float(SaveManager.get_value("player_facing",1)) if restore_saved else -1.0
    InputContextManager.set_context(InputContextManager.Context.GAMEPLAY if destination in ["lab","yard","hero_test"] else InputContextManager.Context.ROOM)
    _set_room_camera()
    persist_position()
    room_changed.emit(true)
    room_transitioned.emit(old_id,room_id)

func _safe_local_position(value: Vector2) -> bool:
    if absf(value.y-474) > 6: return false
    var left := 90.0
    var right := 900.0
    if room_id in ["lab","yard","hero_test"]: left=45; right=940
    if room_id == "bathroom": left=540; right=700
    if room_id == "bedroom": left=465
    if room_id == "tattoo": left=455
    return value.x >= left and value.x <= right

func restore_saved_room() -> void:
    player.weapon.ammo=clampi(int(SaveManager.get_value("player_ammo",8)),0,player.weapon.magazine_size)
    player.set_injured(bool(SaveManager.get_value("player_injured",false)))
    var saved_id := str(SaveManager.get_value("current_room_id","bedroom"))
    if saved_id != "city" and rooms.has(saved_id):
        enter_room(saved_id,"EntrySpawn",true)

func persist_position() -> void:
    SaveManager.set_value("player_ammo",player.weapon.ammo)
    SaveManager.set_value("player_injured",player.injured_mode)
    SaveManager.set_value("current_room_id",room_id)
    SaveManager.set_value("player_facing",player.movement.facing)
    if inside:
        var local := room.to_local(player.global_position)
        if _safe_local_position(local):
            SaveManager.set_value("room_x",local.x)
            SaveManager.set_value("room_y",local.y)
    elif player.is_on_floor():
        SaveManager.set_checkpoint(player.global_position,false)
    SaveManager.save_game()

func exit_room() -> void:
    if room_id=="hero_test" and city.test_room.active:
        city.test_room.leave_test()
        return
    if not inside: return
    var old_id := room_id
    close_dialogue()
    _settle_player()
    if is_instance_valid(city.studio_station): city.studio_station.force_close()
    NeonLineManager.clear_lines()
    room.hide()
    room.process_mode = Node.PROCESS_MODE_DISABLED
    for state in street_states:
        var candidate: Variant = state.get("node")
        if not is_instance_valid(candidate): continue
        var node: Node = candidate
        node.process_mode = int(state["process_mode"])
        if node is CanvasItem: node.visible = bool(state["visible"])
    street_states.clear()
    inside = false
    room_id = "city"
    player.global_position = sandbox_return_position if sandbox_return_position.is_finite() else (Vector2(730,617) if old_id == "tattoo" else STREET_RETURN)
    sandbox_return_position=Vector2.INF
    player.velocity = Vector2.ZERO
    player.movement.facing = 1
    _restore_camera()
    InputContextManager.set_context(InputContextManager.Context.GAMEPLAY)
    persist_position()
    room_changed.emit(false)
    room_transitioned.emit(old_id,room_id)

func show_options(text: String, labels: Array, actions: Array) -> void:
    if not dialogue_open:
        _settle_player()
        dialogue_context = InputContextManager.context
    dialogue_open = true
    InputContextManager.set_context(InputContextManager.Context.STORY)
    dialogue_text = text
    dialogue_label.text = text
    for button in option_buttons: button.queue_free()
    option_buttons.clear()
    option_actions.clear()
    for i in labels.size():
        var button := Button.new()
        button.text = "%d · %s" % [i+1,labels[i]]
        button.custom_minimum_size.y=48
        button.focus_mode=Control.FOCUS_NONE
        button.pressed.connect(_choose.bind(i))
        options_box.add_child(button)
        option_buttons.append(button)
        option_actions.append(actions[i])
    dialogue_box.show()

func _choose(index: int) -> void:
    if index >= option_actions.size() or interaction_cooldown > 0 or not InputContextManager.consume_interaction(): return
    interaction_cooldown=0.16
    var action := option_actions[index]
    close_dialogue(false)
    action.call()

func show_arm_view() -> void:
    show_options("МОИ ТАТУИРОВКИ · КРАСКА %d/%d" % [LumManager.local_charge,LumManager.max_charge],["ЗАКРЫТЬ"],[close_dialogue])
    var preview := preload("res://scripts/ui/tattoo_hand_preview.gd").new()
    preview.custom_minimum_size=Vector2(170,145)
    options_box.add_child(preview)
    preview.set_meta("temporary_preview",true)

func sit_at_counter() -> void:
    if room_id != "noodle": return
    seated=true
    ramen_served=false
    player.sprite.hide()
    seat_pose=preload("res://scripts/interior/seated_pose.gd").new()
    player.add_child(seat_pose)
    _seat_menu()

func _seat_menu() -> void:
    show_options("У СТОЙКИ · " + ("Рамен подан. Приятного аппетита!" if ramen_served else "Можно поговорить или заказать рамен."),["ПОГОВОРИТЬ", "ЗАКАЗАТЬ РАМЕН" if not ramen_served else "ЗАКОНЧИТЬ ТРАПЕЗУ", "ВСТАТЬ"],[func(): _seat_talk(),func(): order_ramen() if not ramen_served else stand_up(),stand_up])

func _seat_talk() -> void:
    SaveManager.set_value("noodle_owner_met",true,true)
    show_options("ХОЗЯИН: " + ("Свет вернулся — спасибо за помощь." if restored else "Вывеска погасла. Щит на нижней крыше — посмотри, когда будет безопасно."),["ВЕРНУТЬСЯ К ЗАКАЗУ"],[_seat_menu])

func order_ramen() -> void:
    ramen_served=true
    bowl=preload("res://scripts/interior/ramen_bowl.gd").new()
    room.add_child(bowl)
    bowl.position=Vector2(room.to_local(player.global_position).x+50,315)
    _seat_menu()

func stand_up() -> void:
    seated=false
    if is_instance_valid(seat_pose): seat_pose.queue_free()
    if is_instance_valid(bowl): bowl.queue_free()
    player.sprite.show()

func talk_to_owner() -> void:
    if not inside or dialogue_open:
        return
    var met := bool(SaveManager.get_value("noodle_owner_met", false))
    if restored:
        dialogue_text = "Вот теперь нас видно с улицы. Спасибо."
    elif met:
        dialogue_text = "Щит на нижней крыше. Найди кабель от нашей вывески — он приведёт к рычагу."
    else:
        dialogue_text = "Кухня работает, а наружная вывеска погасла. Щит на нижней крыше. Ты ведь знаешь этот район — если найдёшь безопасный подъём, помоги со светом."
    SaveManager.set_value("noodle_owner_met", true, true)
    _settle_player()
    dialogue_context = InputContextManager.context
    InputContextManager.set_context(InputContextManager.Context.STORY)
    dialogue_open = true
    dialogue_label.text = "ХОЗЯИН ЛАПШИЧНОЙ\n\n" + dialogue_text
    dialogue_box.show()
    _refresh_quest()

func close_dialogue(exit_seat := true) -> void:
    if not dialogue_open:
        return
    dialogue_open = false
    if exit_seat and seated: stand_up()
    for child in options_box.get_children():
        if child.has_meta("temporary_preview"): child.queue_free()
    for button in option_buttons: button.queue_free()
    option_buttons.clear()
    option_actions.clear()
    dialogue_box.hide()
    InputContextManager.set_context(dialogue_context)

func repair_power() -> bool:
    if restored or inside or not InputContextManager.gameplay_enabled():
        return false
    restored = true
    SaveManager.set_value("noodle_power_restored", true, true)
    _refresh_power_visuals()
    power_restored.emit()
    return true

func _settle_player() -> void:
    if is_instance_valid(city.get_node_or_null("MobileControls")):
        city.get_node("MobileControls")._release_all_inputs()
    player.focus.deactivate()
    player.clear_external_slows()
    player.neon.cancel_flight()
    player.neon.dash_left = 0.0
    player.acrobatics.ledge_hanging = false
    player.acrobatics.buffer_left = 0.0
    player.acrobatics.coyote_left = 0.0
    player.acrobatics.flip_left = 0.0
    player.acrobatics.flipping = false
    player.acrobatics.wall_jump_left = 0.0
    player.movement.slide_left = 0.0
    player.combat.attack_active = 0.0
    player.combat.attack_pending = false
    player.combat.strike_pending = false
    player.combat.spatial_cut_pending = false
    player.combat.preparing_spatial=false
    player.weapon.shot_queued = false
    player.weapon.punch_buffer_left = 0.0
    player.weapon.punch_contact_pending = false
    player.weapon.punch_combo_reset = 0.0
    player.weapon.punch_combo_index = 0
    player.weapon.shoot_pending = false
    player.weapon.firing_active = 0.0
    player.weapon.muzzle_flash_active = 0.0
    player.velocity = Vector2.ZERO

func _save_camera() -> void:
    camera_state = {}
    for key in ["limit_left", "limit_right", "limit_top", "limit_bottom", "zoom", "offset", "position", "top_level", "position_smoothing_enabled", "enabled"]:
        camera_state[key] = camera.get(key)
    camera_state["process"] = camera.is_processing()

func _set_room_camera() -> void:
    camera.set_process(false)
    camera.top_level = true
    camera.position_smoothing_enabled = false
    camera.offset = Vector2.ZERO
    camera.zoom = Vector2.ONE if room_id in ["lab","yard","hero_test"] else Vector2(2.5,2.5)
    var center := room.to_global(Vector2(490.5,263.5))
    var half_view := get_viewport().get_visible_rect().size * 0.5
    camera.limit_left = floori(center.x - half_view.x)
    camera.limit_right = ceili(center.x + half_view.x)
    camera.limit_top = floori(center.y - half_view.y)
    camera.limit_bottom = ceili(center.y + half_view.y)
    camera.global_position = center
    camera.reset_smoothing()
    camera.force_update_scroll()

func _restore_camera() -> void:
    camera.top_level = bool(camera_state["top_level"])
    for key in camera_state:
        if key != "process" and key != "top_level":
            camera.set(key, camera_state[key])
    camera.set_process(bool(camera_state["process"]))
    camera.reset_smoothing()
    camera.force_update_scroll()

func _build_panel_and_cable() -> void:
    panel = Node2D.new()
    panel.name = "NoodlePowerPanel"
    city.add_child(panel)
    panel.global_position = PANEL_POSITION
    panel.z_index = 2
    var sprite := Sprite2D.new()
    sprite.texture = PANEL_IMAGE
    sprite.scale = Vector2(40.0 / 1161.0, 56.0 / 1355.0)
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    panel.add_child(sprite)
    panel_indicator = Polygon2D.new()
    panel_indicator.polygon = PackedVector2Array([Vector2(6.8, -14.5), Vector2(9.6, -14.5), Vector2(9.6, -11.7), Vector2(6.8, -11.7)])
    panel.add_child(panel_indicator)
    cable = Line2D.new()
    cable.name = "NoodleSignCable"
    cable.width = 2.0
    cable.z_index = 1
    city.add_child(cable)
    var sign := _sign_world_position()
    for point in [sign, Vector2(sign.x, 444), Vector2(661, 444), Vector2(661, 365), Vector2(681, 365)]:
        cable.add_point(city.to_local(point))

func _sign_world_position() -> Vector2:
    var sprite := city.get_node("Building/Sprite2D") as Sprite2D
    return sprite.to_global(Vector2(460, 1230) - sprite.texture.get_size() * 0.5)

func _build_sign_mask() -> void:
    var shader := Shader.new()
    shader.code = """
shader_type canvas_item;
uniform bool restored = false;
void fragment() {
    vec4 base = texture(TEXTURE, UV) * COLOR;
    vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
    // Only the fascia of the NOODLES sign, never the facade or neighbouring signs.
    float in_sign = step(370.0, pixel.x) * step(pixel.x, 552.0)
                  * step(1182.0, pixel.y) * step(pixel.y, 1268.0);
    if (!restored && in_sign > 0.5) { base.rgb *= 0.26; }
    COLOR = base;
}
"""
    sign_material = ShaderMaterial.new()
    sign_material.shader = shader
    (city.get_node("Building/Sprite2D") as Sprite2D).material = sign_material

func _refresh_power_visuals() -> void:
    sign_material.set_shader_parameter("restored", restored)
    panel_indicator.color = Color("7cff6b") if restored else Color("ff4d60")
    cable.default_color = Color("89d7bf") if restored else Color("393e4b")
    _refresh_quest()

func _build_ui() -> void:
    ui_layer = CanvasLayer.new()
    ui_layer.name = "NoodleEpisodeUI"
    ui_layer.layer = 25
    add_child(ui_layer)
    prompt = Label.new()
    prompt.add_theme_font_size_override("font_size", 18)
    prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ui_layer.add_child(prompt)
    interaction_button = Button.new()
    interaction_button.add_theme_font_size_override("font_size", 17)
    interaction_button.focus_mode = Control.FOCUS_NONE
    interaction_button.pressed.connect(request_interaction)
    ui_layer.add_child(interaction_button)
    quest_label = Label.new()
    quest_label.add_theme_font_size_override("font_size", 14)
    quest_label.add_theme_color_override("font_color", Color("ffd69d"))
    quest_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ui_layer.add_child(quest_label)
    dialogue_box = PanelContainer.new()
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.045, 0.035, 0.07, 0.96)
    style.border_color = Color("bd783f")
    style.set_border_width_all(2)
    style.content_margin_left = 22
    style.content_margin_right = 22
    style.content_margin_top = 16
    style.content_margin_bottom = 16
    dialogue_box.add_theme_stylebox_override("panel", style)
    dialogue_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ui_layer.add_child(dialogue_box)
    dialogue_label = Label.new()
    dialogue_label.add_theme_font_size_override("font_size", 19)
    dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    dialogue_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    options_box = VBoxContainer.new()
    dialogue_box.add_child(options_box)
    options_box.add_child(dialogue_label)
    dialogue_box.hide()
    _resize_ui()

func _resize_ui() -> void:
    var size := get_viewport().get_visible_rect().size
    prompt.position = Vector2(size.x * 0.5 - 300, size.y - 82)
    prompt.size = Vector2(600, 32)
    interaction_button.position = Vector2(size.x * 0.5 - 92, size.y - 145)
    interaction_button.size = Vector2(184, 56)
    quest_label.position = Vector2(22, 90)
    quest_label.size = Vector2(size.x - 44, 28)
    dialogue_box.position = Vector2(size.x * 0.15, size.y * 0.15)
    dialogue_box.size = Vector2(size.x * 0.7, 410)
    if inside:
        _set_room_camera()

func _refresh_prompt() -> void:
    var labels := {"lab_exit":"ВЫЙТИ", "lab_record":"ПОЛУЧИТЬ ЗАПИСЬ", "yard_entry":"СЛУЖЕБНЫЙ ДВОР", "entry": "ВОЙТИ В ЛАПШИЧНУЮ", "tattoo_entry":"ВОЙТИ В САЛОН", "bedroom_door":"САЛОН / ВАННАЯ", "bathroom_exit":"В СПАЛЬНЮ", "tattoo_door":"УЛИЦА / ДОМ", "noodle_home":"В САЛОН", "workbench":"ЭСКИЗЫ И РИСУНОК", "chair":"ТАТУ-КРЕСЛО", "pigments":"ПИГМЕНТЫ И ЗАРЯД", "mirror":"ОСМОТРЕТЬ ТАТУИРОВКИ", "seat":"СЕСТЬ ЗА СТОЙКУ", "exit": "НА УЛИЦУ", "owner": "ПОГОВОРИТЬ", "panel": "ЩИТ: ПИТАНИЕ ЕСТЬ" if restored else "ВКЛЮЧИТЬ ЩИТ", "dialogue": "ЗАКОНЧИТЬ РАЗГОВОР"}
    var text := str(labels.get(current_target, ""))
    prompt.text = "E — " + text if not text.is_empty() else ""
    prompt.visible = not text.is_empty()
    interaction_button.text = text
    interaction_button.visible = not text.is_empty()

func _refresh_quest() -> void:
    if quest_label == null:
        return
    if restored:
        quest_label.text = "ЛАПШИЧНАЯ: СВЕТ ВЕРНУЛСЯ" + (" · ХОЗЯИН БУДЕТ РАД" if not inside else "")
    elif bool(SaveManager.get_value("noodle_owner_met", false)):
        quest_label.text = "ЛАПШИЧНАЯ: ВКЛЮЧИТЕ ЩИТ НА НИЖНЕЙ КРЫШЕ"
    else:
        quest_label.text = ""

func _exit_tree() -> void:
    if dialogue_open:
        InputContextManager.set_context(dialogue_context)
    if inside:
        InputContextManager.set_context(street_context)

func _on_game_loaded() -> void:
    NeonLineManager.clear_lines()
    if city.get_node_or_null("StoryRoute168") != null: city.get_node("StoryRoute168").reset_after_load()
    InputContextManager.set_context(InputContextManager.Context.GAMEPLAY)
    var loaded:=SaveManager.state.duplicate(true)
    if inside: exit_room()
    SaveManager.state=loaded
    restored=bool(SaveManager.get_value("noodle_power_restored",false))
    _refresh_power_visuals()
    var checkpoint:=SaveManager.get_checkpoint()
    restore_saved_room()
    if room_id=="city":
        player.global_position=checkpoint
        player.velocity=Vector2.ZERO
        player.movement.facing=float(SaveManager.get_value("player_facing",1))
