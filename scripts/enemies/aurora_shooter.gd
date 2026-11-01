class_name AuroraShooter
extends CharacterBody2D

const PROJECTILE_SCRIPT := preload("res://scripts/world/aurora_projectile.gd")
const CORPSE_SCRIPT := preload("res://scripts/world/enemy_corpse.gd")

const SHOOTER_RIGHT := preload("res://assets/enemies/aurora/shooter_right.png")
const SHOOTER_LEFT := preload("res://assets/enemies/aurora/shooter_left.png")
const SHOOTER_AIM := preload("res://assets/enemies/aurora/shooter_aim.png")
const SHOOTER_ATTACK := preload("res://assets/enemies/aurora/shooter_attack.png")


# ============================================================
# ПАРАМЕТРЫ
# ============================================================

@export var health := 2.0

@export var detection_radius := 720.0

# Рабочая дистанция
@export var preferred_min_distance := 220.0
@export var preferred_max_distance := 500.0

# Движение
@export var move_speed := 85.0
@export var acceleration := 650.0
@export var gravity := 1500.0

# Проверка поверхности
@export var floor_check_forward := 42.0
@export var floor_check_down := 70.0

# Стрельба
@export var burst_size := 3
@export var burst_delay := 0.14
@export var reload_time := 1.5

# Наведение
@export var prediction_time := 0.22
@export var aim_spread_degrees := 4.0

# Подготовка
@export var warning_time := 0.35
@export var attack_visual_time := 0.10

# Оглушение
@export var hit_stun_time := 0.45
@export var parry_stun_time := 0.8

# Масштаб графики
@export var visual_scale := 0.48

# Положение картинки относительно CharacterBody2D.
# X = 0 означает строго по центру тела.
# Y можно потом подправить, если ноги выше/ниже пола.
@export var visual_offset := Vector2(0.0, -38.0)

# Точка ствола относительно CharacterBody2D.
@export var muzzle_offset := Vector2(42.0, -56.0)


# ============================================================
# СОСТОЯНИЕ
# ============================================================

var combat_target: CharacterBody2D
var player: Player2D
var sprite: Sprite2D

var stun_left := 0.0
var warning_left := 0.0
var burst_timer := 0.0
var reload_left := 0.5
var attack_visual_left := 0.0

var burst_left := 0
var preparing_burst := false

var blast_velocity := Vector2.ZERO
var blast_lock := 0.0

var facing_direction := 1.0


# ============================================================
# ЗАПУСК
# ============================================================

func _ready() -> void:
	add_to_group("damageable")
	add_to_group("enemies")
	add_to_group("blast_pushable")
	add_to_group("focus_revealable")

	z_index = 6

	sprite = get_node("Sprite2D") as Sprite2D

	# Полностью сбрасываем положение старого изображения.
	sprite.position = visual_offset
	sprite.offset = Vector2.ZERO
	sprite.centered = true

	sprite.scale = Vector2(
		visual_scale,
		visual_scale
	)

	sprite.visible = true
	sprite.modulate = Color.WHITE
	sprite.self_modulate = Color.WHITE

	_set_walk_sprite()


# ============================================================
# ОСНОВНОЙ ЦИКЛ
# ============================================================

func _physics_process(delta: float) -> void:
	_update_timers(delta)
	_apply_gravity(delta)

	if blast_lock > 0.0:
		_process_blast(delta)
		return

	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group(
			"player"
		) as Player2D

	if player == null or player.dead:
		_stop_moving(delta)
		_cancel_attack()
		_set_walk_sprite()
		move_and_slide()
		return

	if stun_left > 0.0:
		_stop_moving(delta)
		_cancel_attack()
		_face_player()
		_set_aim_sprite()
		move_and_slide()
		return

	combat_target=player
	var best:=global_position.distance_squared_to(player.global_position)
	for clone in get_tree().get_nodes_in_group("neon_clones"):
		if not clone is CharacterBody2D or not LumWorldInteraction.active(clone): continue
		var distance:=global_position.distance_squared_to(clone.global_position)
		if distance<best and LumWorldInteraction.visible_from(_get_muzzle_position(),clone,self): best=distance; combat_target=clone

	var to_player := (
		combat_target.global_position
		- global_position
	)

	var distance := to_player.length()
	var horizontal_distance := absf(to_player.x)

	if distance > detection_radius:
		_stop_moving(delta)
		_cancel_attack()
		_set_walk_sprite()
		move_and_slide()
		return

	_face_player()

	# Во время прицеливания/очереди стоит на месте.
	if preparing_burst or burst_left > 0:
		_stop_moving(delta)
		_process_attack(delta)
		move_and_slide()
		return

	# Игрок далеко — приблизиться.
	if horizontal_distance > preferred_max_distance:
		_cancel_attack()

		var move_direction := signf(to_player.x)

		_move_on_floor(
			move_direction,
			delta
		)

		move_and_slide()
		return

	# Игрок слишком близко — отойти.
	if horizontal_distance < preferred_min_distance:
		_cancel_attack()

		var retreat_direction := -signf(to_player.x)

		_move_on_floor(
			retreat_direction,
			delta
		)

		move_and_slide()
		return

	# Удобная позиция.
	_stop_moving(delta)
	_face_player()
	_set_aim_sprite()

	if reload_left > 0.0:
		move_and_slide()
		return

	preparing_burst = true
	warning_left = warning_time

	AuroraDirector.report_player_seen(0.025)

	move_and_slide()


# ============================================================
# ТАЙМЕРЫ
# ============================================================

func _update_timers(delta: float) -> void:
	stun_left = maxf(
		0.0,
		stun_left - delta
	)

	reload_left = maxf(
		0.0,
		reload_left - delta
	)

	burst_timer = maxf(
		0.0,
		burst_timer - delta
	)

	blast_lock = maxf(
		0.0,
		blast_lock - delta
	)

	attack_visual_left = maxf(
		0.0,
		attack_visual_left - delta
	)


# ============================================================
# ГРАВИТАЦИЯ
# ============================================================

func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta

	elif velocity.y > 0.0:
		velocity.y = 0.0


# ============================================================
# ДВИЖЕНИЕ ПО ПОВЕРХНОСТИ
# ============================================================

func _move_on_floor(
	direction: float,
	delta: float
) -> void:

	if is_zero_approx(direction):
		_stop_moving(delta)
		return

	facing_direction = direction

	if is_on_floor():
		if not _has_floor_ahead(direction):
			_stop_moving(delta)
			_set_walk_sprite()
			return

	var target_speed := (
		move_speed
		* direction
	)

	velocity.x = move_toward(
		velocity.x,
		target_speed,
		acceleration * delta
	)

	_set_walk_sprite()


func _stop_moving(delta: float) -> void:
	velocity.x = move_toward(
		velocity.x,
		0.0,
		acceleration * delta
	)


# ============================================================
# ПРОВЕРКА ПОЛА
# ============================================================

func _has_floor_ahead(
	direction: float
) -> bool:

	var from := (
		global_position
		+ Vector2(
			direction * floor_check_forward,
			0.0
		)
	)

	var to := (
		from
		+ Vector2(
			0.0,
			floor_check_down
		)
	)

	var query := (
		PhysicsRayQueryParameters2D.create(
			from,
			to
		)
	)

	query.exclude = [get_rid()]

	var result := (
		get_world_2d()
		.direct_space_state
		.intersect_ray(query)
	)

	return not result.is_empty()


# ============================================================
# АТАКА
# ============================================================

func _process_attack(delta: float) -> void:
	_face_player()

	if preparing_burst:
		_set_aim_sprite()

		warning_left -= delta

		if warning_left <= 0.0:
			preparing_burst = false
			burst_left = burst_size
			burst_timer = 0.0

		return

	if burst_left > 0:
		if attack_visual_left > 0.0:
			_set_attack_sprite()
		else:
			_set_aim_sprite()

		if burst_timer <= 0.0:
			_fire_predicted()

			burst_left -= 1
			burst_timer = burst_delay

			if burst_left <= 0:
				reload_left = _current_reload_time()


# ============================================================
# НАВЕДЕНИЕ
# ============================================================

func _fire_predicted() -> void:
	if player == null:
		return

	var target_position := (
		(combat_target.global_position if is_instance_valid(combat_target) else player.global_position)
		+ (combat_target.velocity if is_instance_valid(combat_target) else player.velocity) * prediction_time
	)

	var direction := (
		target_position
		- _get_muzzle_position()
	).normalized()

	var spread := deg_to_rad(
		randf_range(
			-aim_spread_degrees,
			aim_spread_degrees
		)
	)

	direction = direction.rotated(spread)

	_set_attack_sprite()

	attack_visual_left = attack_visual_time

	_fire(direction)


# ============================================================
# ТОЧКА СТВОЛА
# ============================================================

func _get_muzzle_position() -> Vector2:
	return (
		global_position
		+ Vector2(
			muzzle_offset.x * facing_direction,
			muzzle_offset.y
		)
	)


# ============================================================
# ПУЛЯ
# ============================================================

func _fire(direction: Vector2) -> void:
	var projectile := (
		PROJECTILE_SCRIPT.new()
		as AuroraProjectile
	)

	projectile.direction = direction

	get_parent().add_child(projectile)

	# Пуля появляется именно у ствола.
	projectile.global_position = _get_muzzle_position()


# ============================================================
# AURORA ALERT
# ============================================================

func _current_reload_time() -> float:
	return reload_time * lerpf(
		1.15,
		0.72,
		AuroraDirector.alert_level
	)


# ============================================================
# НАПРАВЛЕНИЕ
# ============================================================

func _face_player() -> void:
	if player == null:
		return

	var difference := (
		(combat_target.global_position.x if is_instance_valid(combat_target) else player.global_position.x)
		- global_position.x
	)

	if difference > 0.0:
		facing_direction = 1.0

	elif difference < 0.0:
		facing_direction = -1.0


# ============================================================
# ВИЗУАЛ
# ============================================================

func _prepare_sprite() -> void:
	if sprite == null:
		return

	# Все состояния используют одну систему координат.
	sprite.position = visual_offset
	sprite.offset = Vector2.ZERO
	sprite.centered = true

	sprite.scale = Vector2(
		visual_scale,
		visual_scale
	)


func _set_walk_sprite() -> void:
	if sprite == null:
		return

	_prepare_sprite()

	sprite.flip_h = false

	if facing_direction >= 0.0:
		sprite.texture = SHOOTER_RIGHT
	else:
		sprite.texture = SHOOTER_LEFT


func _set_aim_sprite() -> void:
	if sprite == null:
		return

	_prepare_sprite()

	sprite.texture = SHOOTER_AIM

	sprite.flip_h = (
		facing_direction < 0.0
	)


func _set_attack_sprite() -> void:
	if sprite == null:
		return

	_prepare_sprite()

	sprite.texture = SHOOTER_ATTACK

	sprite.flip_h = (
		facing_direction < 0.0
	)


# ============================================================
# ОТМЕНА АТАКИ
# ============================================================

func _cancel_attack() -> void:
	preparing_burst = false
	burst_left = 0
	attack_visual_left = 0.0


# ============================================================
# УРОН
# ============================================================

func take_damage(
	amount: float,
	_source: Node = null
) -> void:

	health -= amount

	if health <= 0:
		_leave_corpse()
		queue_free()
		return

	stun_left = hit_stun_time

	_cancel_attack()

	queue_redraw()


func _leave_corpse() -> void:
	var corpse = CORPSE_SCRIPT.new()
	var parent := get_tree().current_scene if get_tree().current_scene != null else get_parent()
	parent.add_child(corpse)
	corpse.global_position = global_position + Vector2(0.0, -8.0)
	corpse.copy_from(sprite, Vector2(48.0, 16.0))
	corpse.linear_velocity = Vector2(clampf(velocity.x * 0.35, -180.0, 180.0), maxf(110.0, velocity.y))


# ============================================================
# ПАРИРОВАНИЕ
# ============================================================

func on_projectile_parried() -> void:
	stun_left = parry_stun_time
	_cancel_attack()


# ============================================================
# BLAST
# ============================================================

func apply_blast_impulse(
	origin: Vector2,
	force: float
) -> void:

	var away := (
		global_position
		- origin
	)

	if away.is_zero_approx():
		away = Vector2.RIGHT

	away = Vector2(
		away.x,
		minf(
			away.y,
			-42.0
		)
	).normalized()

	blast_velocity = away * force
	blast_lock = 0.46


# ============================================================
# КАТАНА
# ============================================================

func apply_melee_impulse(
	origin: Vector2,
	force: float
) -> void:

	var away := (
		global_position
		- origin
	)

	away = Vector2(
		signf(away.x)
		if not is_zero_approx(away.x)
		else 1.0,
		-0.34
	).normalized()

	blast_velocity = away * force
	blast_lock = 0.30


# ============================================================
# ФИЗИЧЕСКОЕ ОТБРАСЫВАНИЕ
# ============================================================

func _process_blast(delta: float) -> void:
	blast_velocity.y += gravity * delta

	velocity = blast_velocity

	move_and_slide()

	blast_velocity = velocity.move_toward(
		Vector2.ZERO,
		430.0 * delta
	)

func apply_lum_snare(seconds: float) -> void:
	stun_left=maxf(stun_left,seconds)
	blast_lock=0
	blast_velocity=Vector2.ZERO
	velocity.x=0
	_cancel_attack()
