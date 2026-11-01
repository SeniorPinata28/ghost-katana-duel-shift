class_name MobileControls
extends CanvasLayer

# Version 16.4 mobile input layer.
# Touches are tracked by finger index instead of GUI Button mouse emulation,
# so movement and combat actions can be held at the same time without stealing input.

class MobileOverlay:
    extends Control
    var controls: MobileControls

    func _ready() -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    func _draw() -> void:
        if controls != null:
            controls.draw_overlay(self)

const DEADZONE := 0.16
const RESPONSE_EXPONENT := 1.35
const TAP_RELEASE_DELAY := 0.045
const DOUBLE_TAP_WINDOW := 0.28
const SWIPE_JUMP_DISTANCE := 72.0
const SWIPE_FAST_FALL_DISTANCE := 82.0

var ability_palette: PanelContainer
var ability_buttons: Array[Button]=[]
var palette_context:=0
var palette_was_paused:=false
var overlay: MobileOverlay
var touches: Dictionary = {}
var action_touch_ids: Dictionary = {}
var joystick_touch := -1
var joystick_origin := Vector2.ZERO
var joystick_vector := Vector2.ZERO
var joystick_zone := Rect2()
var button_specs: Array[Dictionary] = []
var one_hand_mode := false
var left_handed := false
var haptics_enabled := true
var controls_visible := true
var ui_toggle_rect := Rect2()
var layout_toggle_rect := Rect2()
var hand_toggle_rect := Rect2()
var haptic_toggle_rect := Rect2()
var settings_toggle_rect := Rect2()
var settings_visible := false
var last_stick_tap_time := -10.0
var last_stick_tap_position := Vector2.ZERO
var viewport_size := Vector2(1280.0, 720.0)

func _ready() -> void:
    InputContextManager.context_changed.connect(func(_context):
        _release_all_inputs()
        if overlay != null: overlay.queue_redraw())
    layer = 20
    process_mode = Node.PROCESS_MODE_ALWAYS
    overlay = MobileOverlay.new()
    overlay.controls = self
    add_child(overlay)
    get_viewport().size_changed.connect(_rebuild_layout)
    _rebuild_layout()
    _build_ability_palette()

func _exit_tree() -> void:
    if ability_palette!=null and ability_palette.visible: _close_palette()
    _release_all_inputs()

func _unhandled_input(event: InputEvent) -> void:
    if ability_palette!=null and ability_palette.visible: return
    if event is InputEventScreenTouch and event.pressed and ui_toggle_rect.has_point(event.position):
        controls_visible = not controls_visible
        if not controls_visible:
            _release_all_inputs()
        overlay.queue_redraw()
        get_viewport().set_input_as_handled()
        return

    if not controls_visible:
        return

    if event is InputEventScreenTouch:
        _handle_touch(event)
        get_viewport().set_input_as_handled()
    elif event is InputEventScreenDrag:
        _handle_drag(event)
        get_viewport().set_input_as_handled()

func _handle_touch(event: InputEventScreenTouch) -> void:
    var touch_id := event.index
    var position_value := event.position
    if event.pressed and not InputContextManager.movement_enabled(): return
    if event.pressed:
        if settings_toggle_rect.has_point(position_value):
            settings_visible = not settings_visible
            overlay.queue_redraw()
            return
        if settings_visible and layout_toggle_rect.has_point(position_value):
            one_hand_mode = not one_hand_mode
            _haptic(24, 0.32)
            _rebuild_layout()
            return
        if settings_visible and hand_toggle_rect.has_point(position_value):
            left_handed = not left_handed
            _haptic(24, 0.32)
            _rebuild_layout()
            return
        if settings_visible and haptic_toggle_rect.has_point(position_value):
            haptics_enabled = not haptics_enabled
            if haptics_enabled:
                _haptic(30, 0.42)
            overlay.queue_redraw()
            return
        var button_index := _button_at(position_value)
        if button_index >= 0:
            _begin_button_touch(touch_id, position_value, button_index)
            return
        if joystick_zone.has_point(position_value) and joystick_touch < 0:
            joystick_touch = touch_id
            joystick_origin = _clamp_stick_origin(position_value)
            touches[touch_id] = {
                "role": "stick",
                "start": position_value,
                "position": position_value,
                "jump_sent": false,
                "fast_fall_sent": false,
                "started_ms": Time.get_ticks_msec()
            }
            _update_joystick(position_value)
            _haptic(12, 0.18)
            overlay.queue_redraw()
    else:
        _end_touch(touch_id, position_value)

func _handle_drag(event: InputEventScreenDrag) -> void:
    var touch_id := event.index
    if not touches.has(touch_id):
        return
    var info: Dictionary = touches[touch_id]
    info["position"] = event.position
    touches[touch_id] = info
    if str(info.get("role", "")) == "stick":
        _update_joystick(event.position)
        var delta_from_start: Vector2 = event.position - Vector2(info["start"])
        if delta_from_start.y <= -SWIPE_JUMP_DISTANCE and not bool(info["jump_sent"]):
            info["jump_sent"] = true
            touches[touch_id] = info
            pass # Upward stick is a held axis; its rising edge jumps once.
            _haptic(24, 0.36)
        elif delta_from_start.y >= SWIPE_FAST_FALL_DISTANCE and not bool(info["fast_fall_sent"]):
            info["fast_fall_sent"] = true
            touches[touch_id] = info
            Input.action_press("move_down", 1.0)
            action_touch_ids["move_down_gesture"] = touch_id
            _haptic(18, 0.25)
        overlay.queue_redraw()

func _begin_button_touch(touch_id: int, position_value: Vector2, button_index: int) -> void:
    var spec: Dictionary = button_specs[button_index]
    var requested_action := str(spec["action"])
    var actual_action := requested_action
    touches[touch_id] = {
        "role": "button",
        "button_index": button_index,
        "action": actual_action,
        "start": position_value,
        "position": position_value,
        "started_ms": Time.get_ticks_msec()
    }
    action_touch_ids[actual_action] = touch_id
    Input.action_press(actual_action, 1.0)
    _haptic(int(spec.get("haptic_ms", 18)), float(spec.get("haptic_amp", 0.28)))
    overlay.queue_redraw()

func _end_touch(touch_id: int, position_value: Vector2) -> void:
    if not touches.has(touch_id):
        return
    var info: Dictionary = touches[touch_id]
    touches.erase(touch_id)
    var role := str(info.get("role", ""))
    if role == "button":
        var action := str(info.get("action", ""))
        if not action.is_empty():
            var another:=-1
            for finger in touches:
                if touches[finger].get("action","")==action: another=int(finger)
            if another>=0:
                action_touch_ids[action]=another
                return
            action_touch_ids.erase(action)
            if (action != "aim_up" or joystick_vector.y >= -0.58) and (action!="move_down" or (joystick_vector.y<=0.58 and not action_touch_ids.has("move_down_gesture"))):
                Input.action_release(action)
    elif role == "stick":
        var start: Vector2 = info["start"]
        var travel := start.distance_to(position_value)
        var now := Time.get_ticks_msec() / 1000.0
        if travel <= 24.0:
            if now - last_stick_tap_time <= DOUBLE_TAP_WINDOW and last_stick_tap_position.distance_to(position_value) <= 86.0:
                _pulse_action("dash", 0.065)
                _haptic(30, 0.45)
                last_stick_tap_time = -10.0
            else:
                last_stick_tap_time = now
                last_stick_tap_position = position_value
        if action_touch_ids.get("move_down_gesture", -1) == touch_id:
            action_touch_ids.erase("move_down_gesture")
            if not action_touch_ids.has("move_down"): Input.action_release("move_down")
        joystick_touch = -1
        joystick_vector = Vector2.ZERO
        _apply_joystick_actions()
    touches.erase(touch_id)
    overlay.queue_redraw()

func _update_joystick(position_value: Vector2) -> void:
    var radius := _stick_radius()
    var raw := position_value - joystick_origin
    if raw.length() > radius:
        raw = raw.normalized() * radius
    var normalized := raw / radius
    var magnitude := normalized.length()
    if magnitude <= DEADZONE:
        joystick_vector = Vector2.ZERO
    else:
        var strength := pow((magnitude - DEADZONE) / (1.0 - DEADZONE), RESPONSE_EXPONENT)
        joystick_vector = normalized.normalized() * clampf(strength, 0.0, 1.0)
    _apply_joystick_actions()

func _apply_joystick_actions() -> void:
    var horizontal := joystick_vector.x
    if horizontal < -0.01:
        Input.action_press("move_left", absf(horizontal))
        Input.action_release("move_right")
    elif horizontal > 0.01:
        Input.action_press("move_right", horizontal)
        Input.action_release("move_left")
    else:
        Input.action_release("move_left")
        Input.action_release("move_right")
    if joystick_vector.y < -0.58:
        Input.action_press("aim_up", -joystick_vector.y)
    elif not action_touch_ids.has("aim_up"):
        Input.action_release("aim_up")
    if joystick_vector.y > 0.58:
        Input.action_press("move_down", joystick_vector.y)
    elif not action_touch_ids.has("move_down_gesture") and not action_touch_ids.has("move_down"):
        Input.action_release("move_down")

func _pulse_action(action: String, duration: float) -> void:
    Input.action_press(action, 1.0)
    get_tree().create_timer(duration, true, false, true).timeout.connect(func() -> void:
        if not action_touch_ids.has(action):
            Input.action_release(action)
    )

func _release_all_inputs() -> void:
    for info_variant in touches.values():
        var info: Dictionary = info_variant
        if str(info.get("role", "")) == "button":
            var action := str(info.get("action", ""))
            if not action.is_empty():
                Input.action_release(action)
    for action in ["move_left", "move_right", "move_down", "aim_up", "jump", "attack", "punch", "shoot", "dash", "blast", "focus", "neon", "spatial_cut", "tattoo_cycle", "tattoo_activate"]:
        Input.action_release(action)
    touches.clear()
    action_touch_ids.clear()
    joystick_touch = -1
    joystick_vector = Vector2.ZERO

func _rebuild_layout() -> void:
    viewport_size = get_viewport().get_visible_rect().size
    if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
        viewport_size = Vector2(1280.0, 720.0)
    var width := viewport_size.x
    var height := viewport_size.y
    ui_toggle_rect = Rect2(16.0, 16.0, 66.0, 36.0)
    settings_toggle_rect = Rect2(width - 72.0, 16.0, 56.0, 36.0)
    layout_toggle_rect = Rect2(width - 208.0, 60.0, 192.0, 38.0)
    hand_toggle_rect = Rect2(width - 408.0, 60.0, 192.0, 38.0)
    haptic_toggle_rect = Rect2(width - 552.0, 60.0, 136.0, 38.0)
    button_specs.clear()
    if one_hand_mode:
        _build_one_hand_layout(width, height)
    else:
        _build_two_hand_layout(width, height)
    overlay.queue_redraw()

func _build_two_hand_layout(width: float, height: float) -> void:
    var scale_value:=clampf(minf(width/1280.0,height/720.0),0.65,1.15)
    joystick_zone=Rect2(0,height*0.42,width*0.42,height*0.58)
    joystick_origin=Vector2(132*scale_value,height-116*scale_value)
    # Distances include touch padding, so adjacent buttons never share a hitbox.
    var entries: Array=[
        ["↑","aim_up",175,90,42],["КАТАНА","attack",68,95,44],
        ["РЫВОК","dash",68,208,34],["ФОКУС","focus",175,208,32],
        ["НЕОН","neon",278,208,32],["РАЗРЕЗ","spatial_cut",381,208,32],
        ["ЭНЕРГИЯ","shoot",381,78,34],["КУЛАКИ","punch",278,78,34],
        ["↓","move_down",580,78,32],["ВОЛНА","blast",580,208,30],
        ["ВЫБОР","tattoo_cycle",482,208,30],["ТАТУ","tattoo_activate",482,78,34]]
    for item in entries:
        var point:=Vector2(width-float(item[2])*scale_value,height-float(item[3])*scale_value)
        if left_handed: point.x=width-point.x
        _add_button(item[0],item[1],point,float(item[4])*scale_value,16,0.25)
    if left_handed:
        joystick_origin.x=width-joystick_origin.x
        joystick_zone.position.x=width-joystick_zone.size.x

func _build_one_hand_layout(width: float, height: float) -> void:
    _build_two_hand_layout(width,height)
    var scale_value:=clampf(minf(width/1280.0,height/720.0),0.65,1.15)
    for spec in button_specs: spec.center.x+=(200 if left_handed else -200)*scale_value
    joystick_origin.x=132*scale_value if left_handed else width-132*scale_value
    joystick_zone=Rect2(0 if left_handed else width*0.72,height*0.42,width*0.28,height*0.58)

func _add_button(label_value: String, action: String, center: Vector2, radius: float, haptic_ms: int, haptic_amp: float) -> void:
    button_specs.append({
        "label": label_value,
        "action": action,
        "center": center,
        "radius": radius,
        "haptic_ms": haptic_ms,
        "haptic_amp": haptic_amp
    })

func _button_at(position_value: Vector2) -> int:
    for index in range(button_specs.size()):
        var spec: Dictionary = button_specs[index]
        if not _action_visible(str(spec["action"])):
            continue
        if (spec["center"] as Vector2).distance_to(position_value) <= float(spec["radius"]) * 1.08:
            return index
    return -1

func _clamp_stick_origin(position_value: Vector2) -> Vector2:
    var radius := _stick_radius()
    return Vector2(
        clampf(position_value.x, joystick_zone.position.x + radius, joystick_zone.end.x - radius),
        clampf(position_value.y, joystick_zone.position.y + radius, joystick_zone.end.y - radius)
    )

func _stick_radius() -> float:
    return 82.0*clampf(minf(viewport_size.x/1280.0,viewport_size.y/720.0),0.65,1.15)

func _haptic(duration_ms: int, amplitude: float) -> void:
    if not haptics_enabled:
        return
    Input.vibrate_handheld(duration_ms, clampf(amplitude, 0.0, 1.0))

func draw_overlay(canvas: Control) -> void:
    _draw_toggle(canvas, ui_toggle_rect, "UI" if controls_visible else "UI +", controls_visible)
    if not controls_visible:
        return

    var hero:=get_tree().get_first_node_in_group("player") as Player2D
    if hero!=null and hero.tattoo_abilities!=null and InputContextManager.gameplay_enabled():
        var selected:=hero.tattoo_abilities.current_id()
        if not selected.is_empty():
            canvas.draw_string(ThemeDB.fallback_font,Vector2(92,46),"X / ТАТУ: "+str(TattooManager.CATALOG.get(selected,{}).get("name",selected)),HORIZONTAL_ALIGNMENT_LEFT,375,12,Color("b9fbff"))
    var dim := Color(0.035, 0.055, 0.10, 0.56)
    var edge := Color(0.20, 0.85, 1.0, 0.62)
    var active := Color(1.0, 0.18, 0.72, 0.78)
    var text_color := Color(0.92, 0.98, 1.0, 0.92)
    var radius := _stick_radius()
    var origin := joystick_origin
    canvas.draw_circle(origin, radius, dim)
    canvas.draw_arc(origin, radius, 0.0, TAU, 48, edge, 3.0)
    var knob := origin + joystick_vector * radius
    canvas.draw_circle(knob, 34.0, Color(0.12, 0.72, 0.92, 0.72))
    canvas.draw_arc(knob, 34.0, 0.0, TAU, 32, Color(0.75, 0.98, 1.0, 0.9), 2.0)
    for index in range(button_specs.size()):
        var spec: Dictionary = button_specs[index]
        if not _action_visible(str(spec["action"])):
            continue
        var center: Vector2 = spec["center"]
        var button_radius := float(spec["radius"])
        var is_active := false
        for info_variant in touches.values():
            var info: Dictionary = info_variant
            if str(info.get("role", "")) == "button" and int(info.get("button_index", -1)) == index:
                is_active = true
                break
        canvas.draw_circle(center, button_radius, active if is_active else dim)
        canvas.draw_arc(center, button_radius, 0.0, TAU, 36, Color(1.0, 0.45, 0.86, 0.9) if is_active else edge, 3.0)
        var display_label:=str(spec["label"])
        _draw_centered_text(canvas, display_label, center, 12, text_color)
    _draw_toggle(canvas, settings_toggle_rect, "⋯", settings_visible)
    if settings_visible:
        _draw_toggle(canvas, layout_toggle_rect, "ОДНА РУКА: %s" % ("ВКЛ" if one_hand_mode else "ВЫКЛ"), one_hand_mode)
        _draw_toggle(canvas, hand_toggle_rect, "РУКА: %s" % ("ЛЕВАЯ" if left_handed else "ПРАВАЯ"), left_handed)
        _draw_toggle(canvas, haptic_toggle_rect, "ВИБРО: %s" % ("ВКЛ" if haptics_enabled else "ВЫКЛ"), haptics_enabled)
    if one_hand_mode:
        var hint_pos := Vector2(18.0, viewport_size.y - 30.0) if not left_handed else Vector2(viewport_size.x - 445.0, viewport_size.y - 30.0)
        canvas.draw_string(ThemeDB.fallback_font, hint_pos, "СВАЙП ВВЕРХ — ПРЫЖОК · ДВОЙНОЙ ТАП — РЫВОК", HORIZONTAL_ALIGNMENT_LEFT, 320.0, 11, Color(0.75, 0.90, 1.0, 0.52))

func _draw_toggle(canvas: Control, rect: Rect2, label_value: String, enabled: bool) -> void:
    canvas.draw_rect(rect, Color(0.12, 0.42, 0.58, 0.72) if enabled else Color(0.035, 0.055, 0.10, 0.72), true)
    canvas.draw_rect(rect, Color(0.35, 0.88, 1.0, 0.78), false, 2.0)
    canvas.draw_string(ThemeDB.fallback_font, rect.position + Vector2(8.0, 27.0), label_value, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 16.0, 12, Color(0.92, 0.98, 1.0, 0.95))

func _draw_centered_text(canvas: Control, label_value: String, center: Vector2, font_size: int, color: Color) -> void:
    var width := maxf(32.0, ThemeDB.fallback_font.get_string_size(label_value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x + 8.0)
    canvas.draw_string(ThemeDB.fallback_font, center + Vector2(-width * 0.5, 5.0), label_value, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)

func _action_visible(action: String) -> bool:
    if not InputContextManager.movement_enabled(): return false
    var hero := get_tree().get_first_node_in_group("player") as Player2D
    if action == "spatial_cut":
        return InputContextManager.gameplay_enabled() and hero != null and hero.has_tattoo_ability("spatial_cut")
    if action in ["tattoo_activate","tattoo_cycle"]:
        return InputContextManager.gameplay_enabled() and hero != null and (hero.developer_test_mode or not TattooManager.owned_tattoos().is_empty())
    if action in ["attack","punch","shoot","focus","neon","dash","tattoo_cycle","tattoo_activate"] and not InputContextManager.gameplay_enabled(): return false
    if action != "blast":
        return true
    return hero != null and hero.has_tattoo_ability("reality_distortion")

func owns_screen_point(point: Vector2) -> bool:
    if not controls_visible: return false
    return joystick_zone.has_point(point) or _button_at(point)>=0 or ui_toggle_rect.has_point(point) or settings_toggle_rect.has_point(point)

func _notification(what: int) -> void:
    if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED] and overlay!=null:
        _release_all_inputs()
        if ability_palette!=null and ability_palette.visible: _close_palette()

func _build_ability_palette() -> void:
    ability_palette=PanelContainer.new()
    var style:=StyleBoxFlat.new()
    style.bg_color=Color(0.02,0.035,0.07,0.98)
    style.border_color=Color("6fe0d7")
    style.set_border_width_all(2)
    style.set_content_margin_all(12)
    ability_palette.add_theme_stylebox_override("panel",style)
    add_child(ability_palette)
    var box:=VBoxContainer.new()
    ability_palette.add_child(box)
    var title:=Label.new()
    title.text="ВЫБЕРИТЕ ТАТУИРОВКУ"
    box.add_child(title)
    var grid:=GridContainer.new()
    grid.columns=2
    box.add_child(grid)
    for id in TattooManager.ORDER:
        var button:=Button.new()
        button.text=TattooManager.CATALOG[id].name
        button.custom_minimum_size=Vector2(230,44)
        button.clip_text=true
        button.add_theme_font_size_override("font_size",14)
        button.focus_mode=Control.FOCUS_NONE
        button.set_meta("ability_id",id)
        button.pressed.connect(_select_palette.bind(id))
        grid.add_child(button)
        ability_buttons.append(button)
    var close:=Button.new()
    close.text="ЗАКРЫТЬ"
    close.custom_minimum_size.y=46
    close.pressed.connect(_close_palette)
    box.add_child(close)
    ability_buttons.append(close)
    ability_palette.hide()

func _process(_delta: float) -> void:
    for finger in touches:
        var touch: Dictionary=touches[finger]
        if touch.get("action","")=="tattoo_cycle" and Time.get_ticks_msec()-int(touch.started_ms)>350:
            _open_palette()
            break
    if overlay!=null: overlay.queue_redraw()

func _open_palette() -> void:
    if ability_palette.visible or not InputContextManager.gameplay_enabled(): return
    var hero:=get_tree().get_first_node_in_group("player") as Player2D
    if hero==null or hero.tattoo_abilities==null: return
    for button in ability_buttons:
        if button.has_meta("ability_id"): button.disabled=str(button.get_meta("ability_id")) not in hero.tattoo_abilities.available_ids()
    hero.tattoo_abilities._cancel_cut()
    var runtime:Node=hero.get_meta("lum_runtime",null)
    if runtime!=null: runtime.cancel_preparation()
    palette_context=InputContextManager.context
    palette_was_paused=get_tree().paused
    get_tree().paused=true
    InputContextManager.set_context(InputContextManager.Context.STORY)
    var size:=Vector2(minf(520,viewport_size.x-32),minf(380,viewport_size.y-32))
    ability_palette.position=(viewport_size-size)*0.5
    ability_palette.size=size
    ability_palette.show()

func _close_palette() -> void:
    ability_palette.hide()
    get_tree().paused=palette_was_paused
    InputContextManager.set_context(palette_context)

func _select_palette(id: String) -> void:
    var hero:=get_tree().get_first_node_in_group("player") as Player2D
    if hero!=null and hero.tattoo_abilities!=null:
        if hero.developer_test_mode: hero.tattoo_abilities.selected_test_id=id
        else: TattooManager.select_ability(id)
    _close_palette()

func _input(event: InputEvent) -> void:
    if ability_palette==null or not ability_palette.visible: return
    if event is InputEventKey and event.pressed and event.physical_keycode==KEY_ESCAPE:
        _close_palette()
        get_viewport().set_input_as_handled()
    elif event is InputEventScreenTouch and event.pressed:
        for palette_button in ability_buttons:
            if not palette_button.disabled and palette_button.get_global_rect().has_point(event.position): palette_button.pressed.emit(); break
        get_viewport().set_input_as_handled()
