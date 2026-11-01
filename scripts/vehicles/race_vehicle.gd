class_name RaceVehicle
extends CharacterBody2D

signal offroad_attempt_changed(value: int)
signal crashed(reason: String)
signal boost_changed(active: bool)
signal vehicle_mode_changed(mode_name: String)

enum VehicleMode { BIKE, CAR }

const LANE_COUNT := 16
const LANE_STEP := Vector2(24.0, -14.0)
const ROAD_ORIGIN := Vector2(330.0, 610.0)
const MAX_OFFROAD_ATTEMPTS := 3

@export var normal_speed := 300.0
@export var boost_speed := 500.0
@export var max_reverse_speed := 180.0
@export var acceleration := 520.0
@export var braking := 760.0
@export var bike_lane_move_speed := 7.5
@export var car_lane_move_speed := 5.0
@export var boost_duration := 2.5

var vehicle_mode: VehicleMode = VehicleMode.BIKE
var vehicle_lane_width := 1
var lane := 7
var lane_position := 7.0
var lanes: Array[Vector2] = []
var longitudinal_speed := 0.0
var offroad_attempts := 0
var boost_active := false
var boost_time_left := 0.0
var is_crashed := false
var crash_reason := ""

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var bike_visual: Node2D = get_node_or_null("BikeNode2D") as Node2D


func _ready() -> void:
	_build_lanes()
	_apply_vehicle_mode(VehicleMode.BIKE)
	lane_position = float(lane)
	global_position = _target_screen_position()
	_update_depth_visuals()


func _physics_process(delta: float) -> void:
	if is_crashed:
		_update_crash(delta)
		return

	_update_boost(delta)
	_update_longitudinal_speed(delta)

	var lane_move_speed := bike_lane_move_speed if vehicle_mode == VehicleMode.BIKE else car_lane_move_speed
	lane_position = move_toward(lane_position, float(lane), lane_move_speed * delta)

	var target := _target_screen_position()
	velocity = (target - global_position) * 12.0
	move_and_slide()
	_update_depth_visuals()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if is_crashed:
		return
	if not (event is InputEventKey):
		return

	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	match key_event.physical_keycode:
		KEY_UP, KEY_W:
			_change_lane(1)
		KEY_DOWN, KEY_S:
			_change_lane(-1)
		KEY_1:
			_apply_vehicle_mode(VehicleMode.BIKE)
		KEY_2:
			_apply_vehicle_mode(VehicleMode.CAR)


func _build_lanes() -> void:
	lanes.clear()
	for index in range(LANE_COUNT):
		lanes.append(ROAD_ORIGIN + LANE_STEP * float(index))


func _update_longitudinal_speed(delta: float) -> void:
	var drive_axis := 0.0
	if Input.is_action_pressed("move_right") or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		drive_axis += 1.0
	if Input.is_action_pressed("move_left") or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		drive_axis -= 1.0

	var target_forward_speed := boost_speed if boost_active else normal_speed

	if drive_axis > 0.0:
		longitudinal_speed = move_toward(longitudinal_speed, target_forward_speed, acceleration * delta)
	elif drive_axis < 0.0:
		longitudinal_speed = move_toward(longitudinal_speed, -max_reverse_speed, braking * delta)
	else:
		longitudinal_speed = move_toward(longitudinal_speed, 0.0, braking * 0.55 * delta)


func _change_lane(direction: int) -> void:
	var maximum_lane := LANE_COUNT - vehicle_lane_width
	var requested_lane := lane + direction

	if requested_lane < 0 or requested_lane > maximum_lane:
		_register_offroad_attempt()
		return

	lane = requested_lane


func _register_offroad_attempt() -> void:
	# Правило сброса пока не утверждено, поэтому счётчик накопительный за текущий заезд.
	offroad_attempts += 1
	offroad_attempt_changed.emit(offroad_attempts)

	if offroad_attempts > MAX_OFFROAD_ATTEMPTS:
		crash("OFFROAD")


func _apply_vehicle_mode(new_mode: VehicleMode) -> void:
	if is_crashed:
		return

	vehicle_mode = new_mode
	vehicle_lane_width = 1 if vehicle_mode == VehicleMode.BIKE else 2
	lane = clampi(lane, 0, LANE_COUNT - vehicle_lane_width)
	lane_position = clampf(lane_position, 0.0, float(LANE_COUNT - vehicle_lane_width))

	var rectangle := collision_shape.shape as RectangleShape2D
	if rectangle != null:
		rectangle.size = Vector2(60.0, 28.0) if vehicle_mode == VehicleMode.BIKE else Vector2(104.0, 48.0)

	if bike_visual != null:
		bike_visual.visible = vehicle_mode == VehicleMode.BIKE

	vehicle_mode_changed.emit(get_mode_name())
	queue_redraw()


func activate_boost(duration: float = -1.0) -> void:
	if is_crashed:
		return

	var actual_duration := boost_duration if duration <= 0.0 else duration
	boost_time_left = maxf(boost_time_left, actual_duration)
	if not boost_active:
		boost_active = true
		boost_changed.emit(true)


func _update_boost(delta: float) -> void:
	if not boost_active:
		return

	boost_time_left = maxf(0.0, boost_time_left - delta)
	if boost_time_left <= 0.0:
		boost_active = false
		boost_changed.emit(false)


func crash(reason: String) -> void:
	if is_crashed:
		return

	is_crashed = true
	crash_reason = reason
	boost_active = false
	boost_time_left = 0.0
	velocity = Vector2.ZERO
	collision_shape.set_deferred("disabled", true)
	crashed.emit(reason)


func _update_crash(delta: float) -> void:
	longitudinal_speed = move_toward(longitudinal_speed, 0.0, 900.0 * delta)
	global_position += Vector2(-55.0, 185.0) * delta
	rotation += 3.1 * delta
	queue_redraw()


func _target_screen_position() -> Vector2:
	var visual_lane := lane_position + (0.5 if vehicle_lane_width == 2 else 0.0)
	var lane_position_on_screen := _screen_position_for_lane_value(visual_lane)
	var speed_offset := clampf(longitudinal_speed / boost_speed, -1.0, 1.0) * 70.0
	return lane_position_on_screen + Vector2(speed_offset, 0.0)


func _screen_position_for_lane_value(value: float) -> Vector2:
	if lanes.is_empty():
		return ROAD_ORIGIN + LANE_STEP * value

	var clamped_value := clampf(value, 0.0, float(LANE_COUNT - 1))
	var lower_index := int(floor(clamped_value))
	var upper_index := mini(lower_index + 1, LANE_COUNT - 1)
	var blend := clamped_value - float(lower_index)
	return lanes[lower_index].lerp(lanes[upper_index], blend)


func get_lane_screen_position(lane_number: int) -> Vector2:
	if lanes.is_empty():
		_build_lanes()
	return lanes[clampi(lane_number, 0, LANE_COUNT - 1)]


func occupies_lane(lane_number: int) -> bool:
	return lane_number >= lane and lane_number < lane + vehicle_lane_width


func _update_depth_visuals() -> void:
	var visual_lane := lane_position + (0.5 if vehicle_lane_width == 2 else 0.0)
	var far_ratio := clampf(visual_lane / float(LANE_COUNT - 1), 0.0, 1.0)
	var perspective_scale := lerpf(1.08, 0.82, far_ratio)
	scale = Vector2.ONE * perspective_scale
	z_index = int(round((1.0 - far_ratio) * 100.0))


func get_mode_name() -> String:
	return "BIKE (1 lane)" if vehicle_mode == VehicleMode.BIKE else "CAR (2 lanes)"


func get_boost_percent() -> float:
	if not boost_active or boost_duration <= 0.0:
		return 0.0
	return clampf(boost_time_left / boost_duration, 0.0, 1.0)


func _draw() -> void:
	if vehicle_mode == VehicleMode.BIKE and bike_visual != null and bike_visual.visible:
		return

	var going_left := longitudinal_speed < -1.0
	var direction := -1.0 if going_left else 1.0

	if vehicle_mode == VehicleMode.BIKE:
		draw_circle(Vector2(-19.0, 11.0), 10.0, Color("10151e"))
		draw_circle(Vector2(19.0, 11.0), 10.0, Color("10151e"))
		draw_circle(Vector2(-19.0, 11.0), 5.0, Color("73e7ff"))
		draw_circle(Vector2(19.0, 11.0), 5.0, Color("73e7ff"))
		draw_line(Vector2(-19.0, 7.0), Vector2(7.0, -7.0), Color("ff365f"), 7.0)
		draw_line(Vector2(7.0, -7.0), Vector2(19.0, 7.0), Color("ff365f"), 5.0)
		draw_circle(Vector2(-1.0, -15.0), 7.0, Color("ffbf3f"))
	else:
		draw_rect(Rect2(-49.0, -20.0, 98.0, 37.0), Color("ff365f"), true)
		draw_colored_polygon(PackedVector2Array([Vector2(-26.0, -20.0), Vector2(-10.0, -36.0), Vector2(28.0, -36.0), Vector2(43.0, -20.0)]), Color("25b7d3"))
		draw_circle(Vector2(-30.0, 18.0), 11.0, Color("10151e"))
		draw_circle(Vector2(30.0, 18.0), 11.0, Color("10151e"))

	if boost_active:
		draw_line(Vector2(-65.0 * direction, 0.0), Vector2(-20.0 * direction, 0.0), Color("5bf1ff"), 7.0)
