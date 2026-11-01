class_name PlayerNeonAbilities
extends Node

const BLAST_VFX_SCRIPT := preload("res://scripts/world/neon_blast_vfx.gd")
const BALANCE: PlayerBalance = preload("res://resources/balance/player_balance.tres")

var owner_body: Player2D
var facing_provider: Node
var dash_left := 0.0
var dash_cooldown := 0.0
var invulnerable_left := 0.0
var recharge_tick := 0.0
var neon_body := false
@export var flight_duration := BALANCE.flight_duration
@export var flight_speed := BALANCE.flight_speed
var flight_left := 0.0
@export var flight_acceleration := 1800.0
@export var flight_braking := 1500.0

func setup(body: Player2D, provider: Node) -> void:
	owner_body = body
	facing_provider = provider

func tick(delta: float) -> void:
	dash_left = maxf(0.0, dash_left - delta)
	dash_cooldown = maxf(0.0, dash_cooldown - delta)
	invulnerable_left = maxf(0.0, invulnerable_left - delta)
	recharge_tick = maxf(0.0, recharge_tick - delta)
	flight_left = maxf(0.0, flight_left - delta)
	if flight_left <= 0.0:
		neon_body = false
	# Lum ink is not charged by electrical lamps or power sockets.
	if InputContextManager.gameplay_enabled():
		if Input.is_action_just_pressed("dash"):
			dash()
		if Input.is_action_just_pressed("blast"):
			blast()
		if Input.is_action_just_pressed("neon") and not _near_choice_console():
			activate_neon_flight()
	if dash_left > 0.0 and owner_body != null:
		var speed := BALANCE.dash_speed if owner_body.has_tattoo_ability("movement") and bool(owner_body.get_meta("enhanced_dash",true)) else 590.0
		owner_body.velocity = Vector2(float(facing_provider.facing) * speed, 0.0)
	elif is_flying() and owner_body != null:
		if not owner_body.spend_neon_charge(4.0 * delta):
			cancel_flight()
		else:
			_apply_flight_movement(delta)

func activate_neon_flight() -> void:
	if is_flying():
		cancel_flight()
		return
	if owner_body != null and (owner_body.dead or owner_body.injured_mode): return
	if owner_body == null or not owner_body.has_tattoo_ability("movement") or not owner_body.spend_neon_charge(20.0):
		return
	flight_left = flight_duration
	neon_body = true
	owner_body.acrobatics.ledge_hanging = false

func _apply_flight_movement(delta: float) -> void:
	var runtime: Node = owner_body.get_meta("lum_runtime", null)
	if runtime != null and float(runtime.get("dash_left")) > 0.0: return
	var horizontal := Input.get_axis("move_left", "move_right")
	var vertical := 0.0
	if Input.is_action_pressed("jump") or Input.is_action_pressed("aim_up"):
		vertical -= 1.0
	if Input.is_action_pressed("move_down"):
		vertical += 1.0
	var flight_direction := Vector2(horizontal, vertical)
	if flight_direction.length() > 1.0:
		flight_direction = flight_direction.normalized()
	var target := flight_direction * flight_speed * owner_body.get_external_speed_factor()
	var acceleration := flight_braking if flight_direction.is_zero_approx() else flight_acceleration
	owner_body.velocity = owner_body.velocity.move_toward(target, acceleration * delta)
	if absf(horizontal) > 0.05: facing_provider.facing = signf(horizontal)

func dash() -> void:
	if dash_cooldown > 0.0 or owner_body.injured_mode:
		return
	var cost := 8.0 if owner_body.has_tattoo_ability("movement") else 0.0
	var enhanced := cost <= 0.0 or owner_body.spend_neon_charge(cost)
	owner_body.set_meta("enhanced_dash",enhanced)
	dash_left = 0.16
	if enhanced and owner_body.has_tattoo_ability("dash") and owner_body.tattoo_abilities != null:
		owner_body.tattoo_abilities.dash_followup_left = 0.72
	dash_cooldown = BALANCE.dash_cooldown
	invulnerable_left = 0.21
	if not owner_body.is_on_floor():
		owner_body.acrobatics.start_flip(0.34)

func blast() -> void:
	if owner_body == null: return
	if owner_body.has_tattoo_ability("neon_wave") and owner_body.tattoo_abilities != null:
		owner_body.tattoo_abilities.activate_id("neon_wave")
		return
	if not owner_body.has_tattoo_ability("reality_distortion") or not owner_body.can_afford_neon(18.0): return
	_spawn_blast_vfx()
	_apply_blast_impulse(150.0 * radius_multiplier(), 560.0 * damage_multiplier())
	var contour := NeonLineManager.create_anchor_contour(owner_body.global_position, 430.0, owner_body)
	if contour != null:
		owner_body.spend_neon_charge(28.0)
		LumManager.add_influence(0.02)
		return
	if not owner_body.spend_neon_charge(18.0):
		return
	for body in owner_body.get_tree().get_nodes_in_group("damageable"):
		if body is Node2D and body.global_position.distance_to(owner_body.global_position) < 150.0 * radius_multiplier() and _target_visible(body):
			if body.has_method("take_damage"):
				body.take_damage(roundi(damage_multiplier()), owner_body)

func _apply_blast_impulse(blast_radius: float, force: float) -> void:
	for target in owner_body.get_tree().get_nodes_in_group("blast_pushable"):
		if not (target is Node2D) or not target.has_method("apply_blast_impulse"):
			continue
		var target_node := target as Node2D
		var distance: float = target_node.global_position.distance_to(owner_body.global_position)
		if distance > blast_radius or not _target_visible(target_node):
			continue
		var distance_factor := 1.0 - 0.35 * clampf(distance / blast_radius, 0.0, 1.0)
		target_node.apply_blast_impulse(owner_body.global_position, force * distance_factor)

func _spawn_blast_vfx() -> void:
	var effect := BLAST_VFX_SCRIPT.new() as NeonBlastVFX
	owner_body.get_parent().add_child(effect)
	effect.global_position = owner_body.global_position + Vector2(0.0, -34.0)

func _near_choice_console() -> bool:
	for console in owner_body.get_tree().get_nodes_in_group("distribution_console"):
		if bool(console.get("player_inside")):
			return true
	return false

func is_dashing() -> bool:
	return dash_left > 0.0

func is_flying() -> bool:
	return flight_left > 0.0

func cancel_flight() -> void:
	flight_left = 0.0
	neon_body = false

func is_invulnerable() -> bool:
	return invulnerable_left > 0.0

func damage_multiplier() -> float:
	var base := 4.0 if is_flying() else 1.0
	if owner_body != null and owner_body.tattoo_abilities != null:
		base *= owner_body.tattoo_abilities.damage_multiplier()
	return base

func radius_multiplier() -> float:
	return 2.0 if is_flying() else 1.0

func _target_visible(target: Node2D) -> bool:
	var start := owner_body.global_position + Vector2(0, -28)
	var query := PhysicsRayQueryParameters2D.create(start, target.global_position + Vector2(0, -24))
	var excluded: Array[RID] = [owner_body.get_rid()]
	for candidate in owner_body.get_tree().get_nodes_in_group("damageable"):
		if candidate == target or not candidate is CollisionObject2D: continue
		if candidate.has_method("lum_capabilities") and ("world" in candidate.lum_capabilities() or "destructible" in candidate.lum_capabilities()): continue
		excluded.append(candidate.get_rid())
	query.exclude = excluded
	var hit := owner_body.get_world_2d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider == target
