extends Node2D

const ARCHIVE_POINT := Vector2(790, 583)
var frozen_nodes: Array[Dictionary]=[]
var event_panel: PanelContainer
var event_label: Label
var event_button: Button
var scan_left:=0.0
var event_context:=0
var hero: Player2D
var menu_open := false
var previous_context: int
var cooldown := 0.0
var prompt: Button
var panel: PanelContainer
var close_button: Button

func setup(player: Player2D) -> void:
    hero = player
    process_priority = -110
    global_position = Vector2(790, 617)
    var layer := CanvasLayer.new()
    layer.layer = 27
    add_child(layer)
    prompt = Button.new()
    prompt.text = "E · АРХИВ НАБЛЮДЕНИЯ"
    prompt.position = Vector2(470, 576)
    prompt.size = Vector2(340, 52)
    prompt.focus_mode = Control.FOCUS_NONE
    prompt.pressed.connect(open_archive)
    layer.add_child(prompt)
    panel = PanelContainer.new()
    panel.position = Vector2(160, 180)
    panel.size = Vector2(960, 330)
    layer.add_child(panel)
    var column := VBoxContainer.new()
    panel.add_child(column)
    var text := Label.new()
    text.text = "АРХИВ НАБЛЮДЕНИЯ · ЗАПИСЬ АНОМАЛИИ И ФРАГМЕНТ РИСУНКА\n\nВ записи отмечен устойчивый след у тренировочной мишени.\nС ним сопоставлен фрагмент неизвестного рисунка.\n\nЭтот узор позволяет временно управлять неодушевлённым предметом.\nРисунок неполный: прежде чем наносить его, нужно восстановить схему\nи проверить пределы управления.\n\nЯ сохраню сведения и изучу их в салоне."
    text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    text.add_theme_font_size_override("font_size", 21)
    text.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(text)
    close_button = Button.new()
    close_button.text = "СОХРАНИТЬ СВЕДЕНИЯ И ЗАКРЫТЬ · E / ESC"
    close_button.custom_minimum_size.y = 56
    close_button.focus_mode = Control.FOCUS_NONE
    close_button.pressed.connect(close_archive)
    column.add_child(close_button)
    panel.hide()
    get_viewport().size_changed.connect(_resize_ui)
    _resize_ui()
    NarrativeStateManager.beat_changed.connect(_on_beat)
    _detect_if_trained()
    queue_redraw()

func _on_beat(_beat: String) -> void:
    _detect_if_trained()

func _detect_if_trained() -> void:
    # Start only in the street after the City has completed room restoration.
    pass

func _start_event() -> void:
    if not SaveManager.get_value("aurora_anomaly_detected",false):
        SaveManager.set_value("aurora_anomaly_detected",true)
        AuroraDirector.report_player_seen(0.25)
    SaveManager.set_value("aurora_event_stage","scan",true)
    event_context=InputContextManager.context
    InputContextManager.set_context(InputContextManager.Context.STORY)
    hero.get_parent().room_manager._settle_player()
    _freeze_hazards()
    scan_left=0.65
    _ensure_event_ui()
    event_label.text="АВРОРА · СКАНИРОВАНИЕ ПРОСТРАНСТВЕННОГО СЛЕДА…"
    event_button.disabled=true
    event_panel.show()

func _ensure_event_ui() -> void:
    if event_panel != null: return
    var layer:=CanvasLayer.new()
    layer.layer=29
    add_child(layer)
    event_panel=PanelContainer.new()
    layer.add_child(event_panel)
    var style:=StyleBoxFlat.new()
    style.bg_color=Color(0.025,0.04,0.07,0.98)
    style.border_color=Color("ff7391")
    style.set_border_width_all(2)
    style.set_content_margin_all(24)
    event_panel.add_theme_stylebox_override("panel",style)
    var column:=VBoxContainer.new()
    event_panel.add_child(column)
    event_label=Label.new()
    event_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    event_label.add_theme_font_size_override("font_size",22)
    event_label.size_flags_vertical=Control.SIZE_EXPAND_FILL
    column.add_child(event_label)
    event_button=Button.new()
    event_button.text="ПРОЧИТАНО · E / ENTER"
    event_button.custom_minimum_size.y=56
    event_button.focus_mode=Control.FOCUS_NONE
    event_button.pressed.connect(_finish_event)
    column.add_child(event_button)
    var size:=get_viewport().get_visible_rect().size
    event_panel.position=Vector2(size.x*0.15,size.y*0.23)
    event_panel.size=Vector2(size.x*0.7,size.y*0.48)

func _show_message() -> void:
    SaveManager.set_value("aurora_event_stage","message",true)
    event_label.text="СИСТЕМА: Зарегистрировано пространственное отклонение. Источник не классифицирован.\n\nЛЮМ: Они заметили след. Я не знаю, как они его прочли.\n\nНовая цель: исследовать источник записи наблюдения рядом с салоном."
    event_button.disabled=false
    scan_left=0

func _finish_event() -> void:
    if SaveManager.get_value("aurora_event_stage","") != "message" or not InputContextManager.consume_interaction(): return
    SaveManager.set_value("aurora_event_stage","complete")
    SaveManager.set_value("aurora_message_read",true,true)
    event_panel.hide()
    _restore_hazards()
    InputContextManager.set_context(InputContextManager.Context.GAMEPLAY)
    NarrativeStateManager.set_beat("aurora_anomaly_detected")
    cooldown=0.3

func suspend_ui() -> void:
    prompt.hide()
    panel.hide()

func near_archive() -> bool:
    return is_instance_valid(hero) and not hero.dead and (hero.global_position + Vector2(0,-34)).distance_to(ARCHIVE_POINT) < 52

func _process(delta: float) -> void:
    cooldown = maxf(0, cooldown-delta)
    var stage:=str(SaveManager.get_value("aurora_event_stage","pending"))
    if stage != "complete" and SaveManager.get_value("first_cut_mastered",false) and not hero.get_parent().room_manager.inside:
        if event_panel == null or not event_panel.visible:
            _start_event()
            if stage == "message": _show_message()
        elif stage == "scan":
            scan_left-=delta
            if scan_left<=0: _show_message()
        elif stage == "message" and (Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_accept")): _finish_event()
        queue_redraw()
        return
    prompt.visible = not menu_open and near_archive() and InputContextManager.gameplay_enabled() and bool(SaveManager.get_value("aurora_message_read", false))
    if Input.is_action_just_pressed("interact"):
        if menu_open: close_archive()
        elif prompt.visible: open_archive()
    elif menu_open and Input.is_action_just_pressed("ui_cancel"):
        close_archive()

func _consume() -> bool:
    if cooldown > 0 or not InputContextManager.consume_interaction(): return false
    cooldown = 0.16
    return true

func open_archive() -> void:
    if menu_open or not near_archive() or not InputContextManager.gameplay_enabled() or not SaveManager.get_value("aurora_message_read", false) or not _consume(): return
    previous_context = InputContextManager.context
    InputContextManager.set_context(InputContextManager.Context.STORY)
    hero.get_parent().room_manager._settle_player()
    _freeze_hazards()
    menu_open = true
    panel.show()
    var known: Array=TattooManager.known_sketches().duplicate()
    if "object_animation" not in known: known.append("object_animation")
    SaveManager.set_value("known_sketches",known)
    SaveManager.set_value("object_animation_sketch_found", true)
    NarrativeStateManager.set_beat("object_sketch_found")
    SaveManager.save_game()

func close_archive() -> void:
    if not menu_open or not _consume(): return
    menu_open = false
    _restore_hazards()
    panel.hide()
    InputContextManager.set_context(previous_context)

func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch and event.pressed and event_panel != null and event_panel.visible:
        if not event_button.disabled and event_button.get_global_rect().has_point(event.position): _finish_event()
        get_viewport().set_input_as_handled()
        return
    if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION and (menu_open or prompt.visible or (event_panel != null and event_panel.visible)):
        get_viewport().set_input_as_handled()
    elif event is InputEventScreenTouch and event.pressed:
        if menu_open and close_button.get_global_rect().has_point(event.position):
            close_archive()
            get_viewport().set_input_as_handled()
        elif prompt.visible and prompt.get_global_rect().has_point(event.position):
            open_archive()
            get_viewport().set_input_as_handled()

func _draw() -> void:
    if SaveManager.get_value("aurora_event_stage","") == "scan":
        var sensor:=to_local(Vector2(240,543))
        draw_circle(sensor,45,Color(1,0.2,0.4,0.15))
        draw_arc(sensor,35,-1.0+scan_left*4,1.0+scan_left*4,20,Color("ff7391"),3)
    draw_rect(Rect2(-16,-55,32,55),Color("192a3b"))
    draw_rect(Rect2(-16,-55,32,55),Color("65d8e8"),false,2)
    draw_line(Vector2(-10,-38),Vector2(10,-38),Color("f8dc98"),3)
    draw_string(ThemeDB.fallback_font,Vector2(-60,-64),"АРХИВ НАБЛЮДЕНИЯ",HORIZONTAL_ALIGNMENT_CENTER,120,12,Color("65d8e8"))

func _exit_tree() -> void:
    for state in frozen_nodes:
        if is_instance_valid(state.node): state.node.process_mode=state.mode

func reset_after_load() -> void:
    for state in frozen_nodes:
        if is_instance_valid(state.node): state.node.process_mode=state.mode
    frozen_nodes.clear()
    if event_panel != null: event_panel.hide()
    menu_open=false
    panel.hide()

func _freeze_hazards() -> void:
    frozen_nodes.clear()
    var candidates: Array[Node]=[]
    candidates.append_array(hero.get_parent().find_children("*","CharacterBody2D",true,false))
    candidates.append_array(hero.get_parent().find_children("*","Area2D",true,false))
    for node in candidates:
        if node == hero: continue
        frozen_nodes.append({"node":node,"mode":node.process_mode})
        node.process_mode=Node.PROCESS_MODE_DISABLED

func _restore_hazards() -> void:
    for state in frozen_nodes:
        if is_instance_valid(state.node): state.node.process_mode=state.mode
    frozen_nodes.clear()

func _resize_ui() -> void:
    var size:=get_viewport().get_visible_rect().size
    prompt.position=Vector2(size.x*0.5-170,size.y-144)
    panel.position=Vector2(size.x*0.12,size.y*0.15)
    panel.size=Vector2(size.x*0.76,size.y*0.6)
    if event_panel != null:
        event_panel.position=Vector2(size.x*0.15,size.y*0.23)
        event_panel.size=Vector2(size.x*0.7,size.y*0.48)
