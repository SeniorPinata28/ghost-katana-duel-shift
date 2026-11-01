extends Node2D

const LANE_COUNT := 16
const VIEWPORT_SIZE := Vector2(1280.0, 720.0)
const BACKGROUND_REPEAT := 240.0
const DISTANCE_SCALE := 0.02
const SCORE_SCALE := 0.12
const BOOST_PAD_INTERVAL := 40.0
const BOOST_PAD_START_DISTANCE := 12.0
const BOOST_PAD_SCREEN_SCALE := 30.0

var background_scroll := 0.0
var score := 0.0
var distance := 0.0
var next_boost_pad_distance := BOOST_PAD_START_DISTANCE
var boost_pad_lane := 7
var boost_pad_consumed := false
var race_over := false

@onready var vehicle: RaceVehicle = $PlayerVehicle
@onready var camera: Camera2D = $Camera2D
@onready var boost_pad_visual: Node2D = $BoostPad
@onready var lane_labels: Node2D = $LaneLabels
@onready var status_label: Label = $HUD/Status
@onready var stats_label: Label = $HUD/Stats
@onready var message_label: Label = $HUD/Message
@onready var controls_label: Label = $HUD/Controls


func _ready() -> void:
	vehicle.crashed.connect(_on_vehicle_crashed)
	vehicle.offroad_attempt_changed.connect(_on_offroad_attempt_changed)
	vehicle.boost_changed.connect(_on_boost_changed)
	_create_lane_labels()
	_update_boost_pad_visual()
	_update_hud()
	queue_redraw()


func _process(delta: float) -> void:
	_update_race_values(delta)
	_update_background(delta)
	_update_camera(delta)
	_update_boost_pad()
	_update_hud()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	if key_event.physical_keycode == KEY_R and vehicle.is_crashed:
		get_tree().reload_current_scene()


func _update_race_values(delta: float) -> void:
	var forward_speed := maxf(vehicle.longitudinal_speed, 0.0)
	var reverse_speed := maxf(-vehicle.longitudinal_speed, 0.0)

	if not race_over:
		distance = maxf(0.0, distance + (forward_speed - reverse_speed * 0.35) * DISTANCE_SCALE * delta)

		var boost_multiplier := 1.5 if vehicle.boost_active else 1.0
		score += forward_speed * SCORE_SCALE * boost_multiplier * delta
		score -= reverse_speed * SCORE_SCALE * 0.20 * delta
		score = maxf(score, 0.0)


func _update_background(delta: float) -> void:
	background_scroll = fposmod(
		background_scroll + vehicle.longitudinal_speed * 0.20 * delta,
		BACKGROUND_REPEAT
	)


func _update_camera(delta: float) -> void:
	var speed_ratio := clampf(vehicle.longitudinal_speed / vehicle.boost_speed, -1.0, 1.0)
	var target_x := 640.0 + speed_ratio * 36.0
	camera.position.x = move_toward(camera.position.x, target_x, 120.0 * delta)
	camera.position.y = 360.0

	if vehicle.boost_active and not vehicle.is_crashed:
		camera.offset = Vector2(sin(Time.get_ticks_msec() * 0.035) * 1.8, cos(Time.get_ticks_msec() * 0.041) * 1.2)
	elif vehicle.is_crashed:
		camera.offset = Vector2(sin(Time.get_ticks_msec() * 0.050) * 4.0, cos(Time.get_ticks_msec() * 0.057) * 3.0)
	else:
		camera.offset = camera.offset.move_toward(Vector2.ZERO, 80.0 * delta)


func _update_boost_pad() -> void:
	var relative_distance := next_boost_pad_distance - distance
	var lane_position := vehicle.get_lane_screen_position(boost_pad_lane)
	boost_pad_visual.position = lane_position + Vector2(relative_distance * BOOST_PAD_SCREEN_SCALE, 0.0)
	boost_pad_visual.visible = relative_distance > -4.0 and relative_distance < 30.0

	if not boost_pad_consumed and relative_distance <= 0.15:
		boost_pad_consumed = true
		if vehicle.occupies_lane(boost_pad_lane) and not vehicle.is_crashed:
			vehicle.activate_boost()
			score += 150.0
			message_label.text = "BOOST PAD +150"
			message_label.visible = true

	if relative_distance < -4.0:
		next_boost_pad_distance += BOOST_PAD_INTERVAL
		boost_pad_lane = (boost_pad_lane + 5) % LANE_COUNT
		boost_pad_consumed = false
		if not vehicle.is_crashed:
			message_label.visible = false


func _update_boost_pad_visual() -> void:
	boost_pad_visual.position = vehicle.get_lane_screen_position(boost_pad_lane)


func _update_hud() -> void:
	var speed_value := roundi(abs(vehicle.longitudinal_speed))
	var boost_text := "ACTIVE %d%%" % roundi(vehicle.get_boost_percent() * 100.0) if vehicle.boost_active else "READY"

	status_label.text = "MODE: %s    LANE: %02d/16    SPEED: %d" % [
		vehicle.get_mode_name(),
		vehicle.lane + 1,
		speed_value
	]

	stats_label.text = "BOOST: %s    SCORE: %06d    DIST: %05.1f    OFFROAD: %d/3" % [
		boost_text,
		roundi(score),
		distance,
		vehicle.offroad_attempts
	]

	if vehicle.is_crashed:
		message_label.text = "CRASH — %s   R: RESTART" % vehicle.crash_reason
		message_label.visible = true
		controls_label.text = "R: restart RaceSector02"
	else:
		controls_label.text = "LEFT/RIGHT or A/D: speed    UP/DOWN or W/S: lane    1: bike    2: car"


func _create_lane_labels() -> void:
	for lane_index in range(LANE_COUNT):
		var label := Label.new()
		label.name = "Lane%02d" % (lane_index + 1)
		label.text = "%02d" % (lane_index + 1)
		label.position = vehicle.get_lane_screen_position(lane_index) + Vector2(-34.0, -11.0)
		label.add_theme_font_size_override("font_size", 12)
		label.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0, 0.82))
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lane_labels.add_child(label)


func _on_vehicle_crashed(_reason: String) -> void:
	race_over = true


func _on_offroad_attempt_changed(value: int) -> void:
	if value <= 3:
		message_label.text = "OFFROAD ATTEMPT %d/3" % value
		message_label.visible = true


func _on_boost_changed(active: bool) -> void:
	if active:
		message_label.text = "BOOST"
		message_label.visible = true
	elif not vehicle.is_crashed:
		message_label.visible = false


func _draw() -> void:
	_draw_background()


func _draw_background() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEWPORT_SIZE), Color("07101f"), true)
	draw_rect(Rect2(0.0, 275.0, 1280.0, 130.0), Color("101d35"), true)

	for index in range(-1, 8):
		var x := float(index * 240) - background_scroll
		var height := 70.0 + float(posmod(index * 37, 80))
		draw_rect(Rect2(x, 395.0 - height, 150.0, height), Color("182b48"), true)
		for window_index in range(4):
			var window_x := x + 18.0 + float(window_index * 31)
			draw_rect(Rect2(window_x, 350.0 - height * 0.45, 10.0, 22.0), Color("29d9ff"), true)

	draw_line(Vector2(0.0, 397.0), Vector2(1280.0, 397.0), Color("6d2eff"), 3.0)
