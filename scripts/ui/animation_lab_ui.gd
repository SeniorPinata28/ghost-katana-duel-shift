class_name AnimationLabUI
extends CanvasLayer

var player: Player2D
var panel: ColorRect
var status: Label
var mode_button: Button
var unlock_button: Button
var toggle_button: Button
var panel_visible := false
var frame_mode := false

func setup(value: Player2D) -> void:
    player = value

func _ready() -> void:
    layer = 30
    process_mode = Node.PROCESS_MODE_ALWAYS
    toggle_button = _button("АНИМАЦИЯ", Vector2(1110.0, 92.0), Vector2(150.0, 48.0))
    toggle_button.pressed.connect(_toggle_panel)
    _build_panel()
    panel.visible = false

func _process(_delta: float) -> void:
    if panel_visible and status != null and player != null and player.animation != null:
        status.text = player.animation.status_text() + "\nСОСТОЯНИЕ: " + player.state_name() + "  ·  ВСЕ ДЕЙСТВИЯ: " + ("ВКЛ" if player.animation_test_unlock else "ВЫКЛ")

func _build_panel() -> void:
    panel = ColorRect.new()
    panel.position = Vector2(620.0, 86.0)
    panel.size = Vector2(640.0, 304.0)
    panel.color = Color(0.015, 0.025, 0.06, 0.94)
    add_child(panel)

    status = Label.new()
    status.position = Vector2(16.0, 12.0)
    status.size = Vector2(608.0, 55.0)
    status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status.add_theme_font_size_override("font_size", 14)
    status.add_theme_color_override("font_color", Color("dff9ff"))
    panel.add_child(status)

    mode_button = _panel_button("РЕЖИМ: LIVE", Vector2(16.0, 76.0), Vector2(150.0, 42.0))
    mode_button.pressed.connect(_toggle_frame_mode)
    unlock_button = _panel_button("ВСЕ ДЕЙСТВИЯ: ВКЛ", Vector2(176.0, 76.0), Vector2(190.0, 42.0))
    unlock_button.pressed.connect(_toggle_unlock)
    var reload_button := _panel_button("ПЕРЕЧИТАТЬ PNG", Vector2(376.0, 76.0), Vector2(176.0, 42.0))
    reload_button.pressed.connect(_reload_assets)
    var close_button := _panel_button("×", Vector2(562.0, 76.0), Vector2(62.0, 42.0))
    close_button.pressed.connect(_toggle_panel)

    var prev_clip := _panel_button("◀ АНИМ", Vector2(16.0, 128.0), Vector2(112.0, 42.0))
    prev_clip.pressed.connect(_select_clip.bind(-1))
    var next_clip := _panel_button("АНИМ ▶", Vector2(138.0, 128.0), Vector2(112.0, 42.0))
    next_clip.pressed.connect(_select_clip.bind(1))
    var prev_frame := _panel_button("◀ КАДР", Vector2(260.0, 128.0), Vector2(112.0, 42.0))
    prev_frame.pressed.connect(_step_frame.bind(-1))
    var play_pause := _panel_button("▶ / Ⅱ", Vector2(382.0, 128.0), Vector2(100.0, 42.0))
    play_pause.pressed.connect(_toggle_playback)
    var next_frame := _panel_button("КАДР ▶", Vector2(492.0, 128.0), Vector2(112.0, 42.0))
    next_frame.pressed.connect(_step_frame.bind(1))

    var speed_minus := _panel_button("СКОР −", Vector2(16.0, 180.0), Vector2(110.0, 42.0))
    speed_minus.pressed.connect(_speed.bind(-0.10))
    var speed_plus := _panel_button("СКОР +", Vector2(136.0, 180.0), Vector2(110.0, 42.0))
    speed_plus.pressed.connect(_speed.bind(0.10))
    var y_minus := _panel_button("Y −", Vector2(256.0, 180.0), Vector2(90.0, 42.0))
    y_minus.pressed.connect(_offset_y.bind(-1.0))
    var y_plus := _panel_button("Y +", Vector2(356.0, 180.0), Vector2(90.0, 42.0))
    y_plus.pressed.connect(_offset_y.bind(1.0))

    var test_attack := _panel_button("ТЕСТ УДАР", Vector2(16.0, 232.0), Vector2(120.0, 42.0))
    test_attack.pressed.connect(_test_action.bind("attack"))
	var test_shoot := _panel_button("ТЕСТ КОМБО КУЛАКОВ", Vector2(146.0, 232.0), Vector2(176.0, 42.0))
    test_shoot.pressed.connect(_test_action.bind("shoot"))
    var test_flip := _panel_button("ТЕСТ САЛЬТО", Vector2(300.0, 232.0), Vector2(132.0, 42.0))
    test_flip.pressed.connect(_test_flip)

func _toggle_panel() -> void:
    panel_visible = not panel_visible
    panel.visible = panel_visible
    toggle_button.visible = not panel_visible
    if not panel_visible and frame_mode:
        _set_frame_mode(false)

func _toggle_frame_mode() -> void:
    _set_frame_mode(not frame_mode)

func _set_frame_mode(value: bool) -> void:
    frame_mode = value
    if player == null or player.animation == null:
        return
    player.set_animation_preview_locked(frame_mode)
    player.animation.set_manual_mode(frame_mode)
    InputContextManager.set_context(InputContextManager.Context.LOCKED if frame_mode else InputContextManager.Context.GAMEPLAY)
    mode_button.text = "РЕЖИМ: КАДРЫ" if frame_mode else "РЕЖИМ: LIVE"

func _toggle_unlock() -> void:
    if player == null:
        return
    player.set_animation_test_unlock(not player.animation_test_unlock)
    unlock_button.text = "ВСЕ ДЕЙСТВИЯ: ВКЛ" if player.animation_test_unlock else "ВСЕ ДЕЙСТВИЯ: ВЫКЛ"

func _reload_assets() -> void:
    if player != null and player.animation != null:
        player.animation.rebuild_library()

func _select_clip(step: int) -> void:
    _ensure_frame_mode()
    player.animation.select_clip(step)

func _step_frame(step: int) -> void:
    _ensure_frame_mode()
    player.animation.step_frame(step)

func _toggle_playback() -> void:
    _ensure_frame_mode()
    player.animation.toggle_manual_playback()

func _speed(amount: float) -> void:
    if player != null and player.animation != null:
        player.animation.adjust_speed(amount)


func _offset_y(amount: float) -> void:
    if player != null and player.animation != null:
        player.animation.adjust_vertical_offset(amount)

func _test_action(action: String) -> void:
    if player == null:
        return
    if frame_mode:
        _set_frame_mode(false)
    Input.action_press(action)
    get_tree().create_timer(0.08).timeout.connect(Input.action_release.bind(action))

func _test_flip() -> void:
    if player == null:
        return
    if frame_mode:
        _set_frame_mode(false)
    player.velocity.y = -330.0
    player.acrobatics.start_flip(0.62)


func _ensure_frame_mode() -> void:
    if not frame_mode:
        _set_frame_mode(true)

func _button(text_value: String, position_value: Vector2, size_value: Vector2) -> Button:
    var button := Button.new()
    button.text = text_value
    button.position = position_value
    button.size = size_value
    button.add_theme_font_size_override("font_size", 14)
    add_child(button)
    return button

func _panel_button(text_value: String, position_value: Vector2, size_value: Vector2) -> Button:
    var button := Button.new()
    button.text = text_value
    button.position = position_value
    button.size = size_value
    button.add_theme_font_size_override("font_size", 13)
    panel.add_child(button)
    return button
