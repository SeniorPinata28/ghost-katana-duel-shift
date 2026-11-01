class_name AuroraDrone
extends CharacterBody2D

const DRONE_TEXTURE := preload("res://assets/enemies/aurora/drone_idle.png")
const CORPSE_SCRIPT := preload("res://scripts/world/enemy_corpse.gd")

@export var health := 2.0
@export var speed := 105.0
@export var detection_radius := 420.0
@export var contact_damage_cooldown := 0.8

var player: Player2D
var hurt_lock := 0.0
var contact_cooldown := 0.0
var sprite: Sprite2D
var blast_lock := 0.0
var slow_beam: Node2D
var lum_snare_left:=0.0

func apply_lum_snare(seconds: float) -> void:
	lum_snare_left=maxf(lum_snare_left,seconds)

func _ready() -> void:
	add_to_group("damageable")
	add_to_group("enemies")
	add_to_group("blast_pushable")
	z_index = 6
	sprite = get_node("Sprite2D") as Sprite2D
	slow_beam = preload("res://scripts/world/drone_slow_beam.gd").new()
	add_child(slow_beam)

func _physics_process(delta: float) -> void:
	if lum_snare_left>0:
		lum_snare_left=maxf(0,lum_snare_left-delta)
		velocity=Vector2.ZERO
		slow_beam.enabled=false
		sprite.modulate=Color("b291ff")
		return
	hurt_lock = maxf(0.0, hurt_lock - delta)
	contact_cooldown = maxf(0.0, contact_cooldown - delta)
	blast_lock = maxf(0.0, blast_lock - delta)
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Player2D
	if blast_lock > 0.0:
		velocity = velocity.move_toward(Vector2.ZERO, 520.0 * delta)
	elif player != null and not player.dead:
		var offset := player.global_position + Vector2(0,-105) - global_position
		if offset.length() < detection_radius:
			velocity = offset.normalized() * speed if offset.length()>85 else Vector2.ZERO
			AuroraDirector.report_player_seen(0.0015)
		else:
			velocity *= 0.92
	move_and_slide()
	slow_beam.hero = player
	slow_beam.enabled = health>0 and blast_lock<=0
	if sprite != null:
		sprite.modulate = Color("ff6b8b") if hurt_lock > 0.0 else Color.WHITE

func apply_blast_impulse(origin: Vector2, force: float) -> void:
	var away := global_position - origin
	if away.is_zero_approx():
		away = Vector2.RIGHT
	velocity = away.normalized() * force
	blast_lock = 0.38

func apply_melee_impulse(origin: Vector2, force: float) -> void:
	var away := global_position - origin
	away = Vector2(signf(away.x) if not is_zero_approx(away.x) else 1.0, -0.32).normalized()
	velocity = away * force
	blast_lock = 0.24

func take_damage(amount: float, source: Node = null) -> void:
	if hurt_lock > 0.0:
		return
	hurt_lock = 0.12
	health -= amount
	if source is Node2D:
		velocity = (global_position - source.global_position).normalized() * 250.0
	if health <= 0:
		_leave_corpse()
		queue_free()

func _leave_corpse() -> void:
	var corpse = CORPSE_SCRIPT.new()
	var parent := get_tree().current_scene if get_tree().current_scene != null else get_parent()
	parent.add_child(corpse)
	corpse.global_position = global_position + Vector2(0.0, -8.0)
	corpse.copy_from(sprite, Vector2(42.0, 14.0))
	corpse.linear_velocity = Vector2(clampf(velocity.x * 0.35, -180.0, 180.0), maxf(140.0, velocity.y))
