extends Node

# The existing TattooRoom workbench is the only tattoo salon.
const APPLY_SECONDS := 0.72
var practice_target: Node2D
var player: Player2D
var city: Node2D
var station_role := "workbench"
var menu_open := false
var previous_context := 0
var ui_layer: CanvasLayer
var panel: PanelContainer
var description: Label
var progress_bar: ProgressBar
var feedback: Label
var ink_button: Button
var close_button: Button
var prompt_button: Button
var catalog_buttons: Array[Button] = []
var apply_buttons: Array[Button] = []
var buttons: Array[Button] = []
var cooldown := 0.0
var applying_id := ""
var apply_left := 0.0
var suppress_mouse_left := 0.0

func setup(level: Node2D, hero: Player2D) -> void:
    city = level
    player = hero
    process_priority = -100
    practice_target=preload("res://scripts/world/tattoo_practice_target.gd").new()
    practice_target.name="TattooPracticeTarget"
    city.add_child(practice_target)
    practice_target.global_position=Vector2(240,617)
    _build_ui()
    TattooManager.tattoos_changed.connect(_refresh)
    LumManager.charge_changed.connect(func(_value: float, _maximum: float): _refresh())
    get_viewport().size_changed.connect(_resize_ui)
    _refresh()

func near_studio() -> bool:
    if not is_instance_valid(player) or player.dead: return false
    if city.room_manager.inside and city.room_manager.room_id == "tattoo":
        return player.global_position.distance_to(city.room_manager.room.get_node("Workbench").global_position) < 160
    return false

func _process(delta: float) -> void:
    cooldown = maxf(0.0, cooldown - delta)
    suppress_mouse_left = maxf(0.0, suppress_mouse_left - delta)
    prompt_button.visible = not menu_open and near_studio() and InputContextManager.movement_enabled()
    if not menu_open: return
    if Input.is_action_just_pressed("ui_cancel") or (Input.is_action_just_pressed("interact") and applying_id.is_empty()):
        close_studio()
        return
    if Input.is_action_just_pressed("ui_accept") and applying_id.is_empty():
        var selected := str(SaveManager.get_value("selected_tattoo_sketch", ""))
        if selected in TattooManager.ORDER: _apply(selected)
    if not applying_id.is_empty():
        apply_left = maxf(0.0, apply_left - delta)
        progress_bar.value = 100.0 * (1.0 - apply_left / APPLY_SECONDS)
        if apply_left <= 0.0:
            var completed := applying_id
            applying_id = ""
            progress_bar.value = 0.0
            if TattooManager.apply_tattoo(completed, self):
                feedback.text = "Нанесено: %s · способность добавлена в выбор" % TattooManager.CATALOG[completed].name
            else:
                feedback.text = "Не удалось завершить нанесение. Попробуйте ещё раз."
            _refresh()

func _input(event: InputEvent) -> void:
    if not menu_open: return
    if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9,KEY_0]:
        var index := 9 if event.physical_keycode == KEY_0 else int(event.physical_keycode - KEY_1)
        if index >= 0 and index < TattooManager.ORDER.size(): _select(TattooManager.ORDER[index])
        get_viewport().set_input_as_handled()
        return
    if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION and suppress_mouse_left > 0.0:
        get_viewport().set_input_as_handled()
        return
    if event is InputEventScreenTouch:
        if not event.pressed: return
        for button in buttons:
            if is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled and button.get_global_rect().has_point(event.position):
                button.pressed.emit()
                suppress_mouse_left = 0.4
                get_viewport().set_input_as_handled()
                return

func _consume() -> bool:
    if cooldown > 0.0 or not InputContextManager.consume_interaction(): return false
    cooldown = 0.14
    return true

func open_studio(source := "workbench", already_consumed := false) -> void:
    if menu_open or not near_studio() or not InputContextManager.movement_enabled(): return
    if not already_consumed and not _consume(): return
    station_role = str(source)
    city.room_manager._settle_player()
    previous_context = InputContextManager.context
    InputContextManager.set_context(InputContextManager.Context.STORY)
    menu_open = true
    panel.show()
    _refresh()

func close_studio() -> void:
    if not menu_open or not applying_id.is_empty(): return
    if not _consume(): return
    force_close()

func force_close() -> void:
    if not menu_open: return
    applying_id = ""
    apply_left = 0.0
    menu_open = false
    panel.hide()
    InputContextManager.set_context(previous_context)

func _select(id: String) -> void:
    if not menu_open or not _consume(): return
    if TattooManager.has_tattoo(id):
        TattooManager.select_ability(id)
        feedback.text = "%s выбрана для активации" % TattooManager.CATALOG[id].name
    elif TattooManager.select_sketch(id, self):
        feedback.text = "Эскиз выбран. Нажмите «Набить», чтобы получить способность."
    _refresh()

func _apply(id: String) -> void:
    if not menu_open or not applying_id.is_empty() or TattooManager.has_tattoo(id) or not _consume(): return
    if not TattooManager.select_sketch(id, self):
        feedback.text = "Не удалось выбрать эскиз"
        return
    applying_id = id
    apply_left = APPLY_SECONDS
    progress_bar.value = 0.0
    feedback.text = "Нанесение татуировки…"
    _refresh()

func _refresh() -> void:
    if description == null: return
    var selected := str(SaveManager.get_value("selected_tattoo_sketch", ""))
    var chosen := TattooManager.selected_ability()
    description.text = "Выберите рисунок и нажмите «НАБИТЬ». Первое нанесение бесплатно. Полученные способности сохраняются. Заряд Люма расходуется при активации способностей.\n\nДействие: СЛЕДУЮЩАЯ / АКТИВИРОВАТЬ · клавиатура Z / X · сенсорные кнопки в игре.\nЗаряд Люма: %d/%d" % [int(LumManager.local_charge), int(LumManager.max_charge)]
    for i in catalog_buttons.size():
        var id: String = TattooManager.ORDER[i]
        var item: Dictionary = TattooManager.CATALOG[id]
        var owned := TattooManager.has_tattoo(id)
        catalog_buttons[i].text = "%02d · %s — %s%s" % [i+1,item.name,item.ability,"  ✓ НАНЕСЕНО" if owned else ("  · ВЫБРАНО" if id == selected else "")]
        catalog_buttons[i].disabled = not applying_id.is_empty()
        apply_buttons[i].text = "НАНЕСЕНО" if owned else "НАБИТЬ"
        apply_buttons[i].disabled = owned or not applying_id.is_empty()
    if station_role == "chair": feedback.text = "Кресло для нанесения · первая татуировка не требует оплаты материалами."
    elif station_role == "pigments": feedback.text = "Пигменты · татуировки бесплатны; образцы можно обменять на заряд Люма кнопкой ниже."
    if applying_id.is_empty(): progress_bar.value = 0.0

func _build_ui() -> void:
    ui_layer = CanvasLayer.new()
    ui_layer.layer = 26
    add_child(ui_layer)
    prompt_button = _button("E · ТАТУ-САЛОН", func(): open_studio())
    ui_layer.add_child(prompt_button)
    panel = PanelContainer.new()
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.035,0.04,0.07,0.98)
    style.border_color = Color("6fe0d7")
    style.set_border_width_all(2)
    style.set_content_margin_all(14)
    panel.add_theme_stylebox_override("panel", style)
    ui_layer.add_child(panel)
    var outer := VBoxContainer.new()
    panel.add_child(outer)
    var title := Label.new()
    title.text = "ТАТУ-САЛОН · КАТАЛОГ СПОСОБНОСТЕЙ"
    title.add_theme_font_size_override("font_size",21)
    outer.add_child(title)
    description = Label.new()
    description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    description.add_theme_font_size_override("font_size",14)
    outer.add_child(description)
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    outer.add_child(scroll)
    var list := VBoxContainer.new()
    list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(list)
    for i in TattooManager.ORDER.size():
        var id: String = TattooManager.ORDER[i]
        var item: Dictionary = TattooManager.CATALOG[id]
        var row := HBoxContainer.new()
        list.add_child(row)
        var choose := _button("%02d · %s" % [i+1,item.name], _select.bind(id))
        choose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        choose.custom_minimum_size.y = 38
        row.add_child(choose)
        catalog_buttons.append(choose)
        var apply := _button("НАБИТЬ", _apply.bind(id))
        apply.custom_minimum_size = Vector2(110,38)
        row.add_child(apply)
        apply_buttons.append(apply)
    progress_bar = ProgressBar.new()
    progress_bar.custom_minimum_size.y = 18
    progress_bar.show_percentage = false
    outer.add_child(progress_bar)
    feedback = Label.new()
    feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    outer.add_child(feedback)
    var footer := HBoxContainer.new()
    outer.add_child(footer)
    ink_button = _button("ОБРАЗЕЦ → +60 ЗАРЯДА", _stabilize_ink, footer)
    close_button = _button("ЗАКРЫТЬ · ESC", close_studio, footer)
    _resize_ui()
    panel.hide()

func _stabilize_ink() -> void:
    if menu_open and _consume():
        feedback.text = "Заряд пополнен" if TattooManager.stabilize_ink(self) else "Нет образцов или заряд уже полон"
        _refresh()

func _button(text_value: String, callback: Callable, parent: Node = null) -> Button:
    var button := Button.new()
    button.text = text_value
    button.focus_mode = Control.FOCUS_NONE
    button.custom_minimum_size = Vector2(0,44)
    button.add_theme_font_size_override("font_size",14)
    button.pressed.connect(callback)
    buttons.append(button)
    if parent != null: parent.add_child(button)
    return button

func _resize_ui() -> void:
    if panel == null: return
    var size := get_viewport().get_visible_rect().size
    panel.position = Vector2(size.x*0.07,42)
    panel.size = Vector2(size.x*0.86,maxf(420,size.y-80))
    prompt_button.position = Vector2(size.x*0.5-130,size.y-140)
    prompt_button.size = Vector2(260,52)

func _exit_tree() -> void:
    if menu_open: InputContextManager.set_context(previous_context)
