class_name PlayerCombat2D
extends Node

const IMPACT_VFX_SCRIPT := preload("res://scripts/player/combat_impact_vfx.gd")
const BALANCE: CombatBalance = preload("res://resources/balance/combat_balance.tres")
const KATANA_CONTACT_FRAME := 3

signal spatial_preparation_changed(active: bool)
var preparing_spatial := false
var cut_facing:=1.0
var owner_body: Player2D
var facing_provider: Node
var attack_cooldown := 0.0
var attack_active := 0.0
var combo_index := 0
var combo_reset_left := 0.0
var attack_hold := 0.0
var attack_pending := false
var strike_pending := false
var strike_size := Vector2.ZERO
var strike_forward := 0.0
var strike_damage := 0
var spatial_cut_pending := false

func setup(body: Player2D, provider: Node) -> void:
    owner_body = body
    facing_provider = provider

func tick(delta: float) -> void:
    attack_cooldown = maxf(0.0, attack_cooldown - delta)
    attack_active = maxf(0.0, attack_active - delta)
    combo_reset_left = maxf(0.0, combo_reset_left - delta)
    if combo_reset_left <= 0.0:
        combo_index = 0
    if owner_body.injured_mode or not InputContextManager.gameplay_enabled():
        if preparing_spatial: spatial_preparation_changed.emit(false)
        preparing_spatial=false
        attack_pending = false
        strike_pending = false
        spatial_cut_pending = false
        attack_hold = 0.0
        return
    if attack_active > 0.0:
        _reflect_projectiles()
    _apply_strike_on_contact_frame()
    var runtime: Node=owner_body.get_meta("lum_runtime",null)
    if Input.is_action_just_pressed("spatial_cut") and owner_body.tattoo_abilities == null and (runtime==null or runtime.selected<0):
        if not charged_neon_cut(): NeonLineManager.spatial_cut_failed.emit("НУЖЕН РИСУНОК, КОНТАКТ И 20 ЗАРЯДА; ДОЖДИТЕСЬ ГОТОВНОСТИ")
    if Input.is_action_just_pressed("attack"):
        attack()

func attack() -> void:
    if attack_cooldown > 0.0 or owner_body == null or owner_body.weapon.firing_active > 0.0:
        return
    combo_index = (combo_index % 3) + 1
    combo_reset_left = 0.48
    attack_cooldown = BALANCE.combo_cooldown if combo_index < 3 else BALANCE.combo_finish_cooldown
    attack_active = 0.43
    if is_instance_valid(owner_body.tattoo_abilities) and owner_body.tattoo_abilities.try_dash_followup():
        return
    var damage := (3 if owner_body.has_tattoo_ability("katana") else 2) if combo_index == 3 else 1
    var size := Vector2(124.0, 86.0) if combo_index == 3 and owner_body.has_tattoo_ability("katana") else (Vector2(112.0, 78.0) if combo_index == 3 else Vector2(96.0, 70.0))
    var forward := 62.0 if combo_index == 3 else 54.0
    _queue_strike(size, forward, damage)

func charged_neon_cut() -> bool:
    if owner_body == null or not InputContextManager.gameplay_enabled() or not owner_body.has_tattoo_ability("spatial_cut") or attack_cooldown > 0.0:
        return false
    if not owner_body.can_afford_neon(NeonLineManager.CONFIG.cost):
        return false
    cut_facing=float(facing_provider.facing)
    preparing_spatial=true
    spatial_preparation_changed.emit(true)
    attack_cooldown = 0.46
    attack_active = 0.43
    _queue_strike(Vector2(150.0, 92.0), 88.0, BALANCE.charged_cut_damage)
    spatial_cut_pending = true
    return true

func _queue_strike(size: Vector2, forward: float, damage: int) -> void:
    strike_size = size
    strike_forward = forward
    strike_damage = damage
    strike_pending = true
    if owner_body.animation != null:
        owner_body.animation.update_for_state(Player2D.State.KATANA_ATTACK, true)

func _apply_strike_on_contact_frame() -> void:
    if not strike_pending or owner_body == null or owner_body.sprite == null:
        return
    var sprite := owner_body.sprite
    if sprite.animation != &"attack_katana":
        if preparing_spatial: spatial_preparation_changed.emit(false)
        preparing_spatial=false
        spatial_cut_pending=false
        strike_pending=false
        return
    var frame_count := sprite.sprite_frames.get_frame_count("attack_katana")
    var contact_frame := mini(KATANA_CONTACT_FRAME, maxi(0, frame_count - 1))
    if sprite.frame < contact_frame:
        return
    strike_pending = false
    if spatial_cut_pending:
        spatial_cut_pending = false
        preparing_spatial=false
        spatial_preparation_changed.emit(false)
        var start := owner_body.global_position + Vector2(cut_facing * 34.0, -34.0)
        var finish := start + Vector2(cut_facing * NeonLineManager.CONFIG.length, 0.0)
        var line=NeonLineManager.create_spatial_cut(start, finish, owner_body)
        # NeonLineManager applies the real Player damage multiplier once.
        return # spatial cast has line damage only; ordinary melee remains separate

    _hit(strike_size, strike_forward, strike_damage)

func _hit(size: Vector2, forward: float, damage: int) -> void:
    size*=_power("radius_multiplier")
    forward*=_power("radius_multiplier")
    damage=roundi(damage*_power("damage_multiplier"))
    var shape := RectangleShape2D.new()
    shape.size = size
    var query := PhysicsShapeQueryParameters2D.new()
    query.shape = shape
    query.transform = Transform2D(0.0, owner_body.global_position + Vector2(float(facing_provider.facing) * forward, -18.0))
    query.exclude = [owner_body.get_rid()]
    query.collide_with_areas = true
    query.collide_with_bodies = true
    var affected := {}
    var confirmed_hits := 0
    for hit in owner_body.get_world_2d().direct_space_state.intersect_shape(query, 24):
        var target := hit.get("collider") as Node
        if target == null or affected.has(target.get_instance_id()):
            continue
        if target is Node2D and not _target_visible(target): continue
        affected[target.get_instance_id()] = true
        if target != null and target.has_method("reflect_from_player"):
            var was_reflected := bool(target.get("reflected"))
            target.reflect_from_player(owner_body, float(facing_provider.facing))
            if not was_reflected and bool(target.get("reflected")):
                confirmed_hits += 1
                _impact_feedback(target.global_position, CombatImpactVFX.Kind.REFLECT, 4.0, false)
        elif target != null and target.has_method("take_damage"):
            target.take_damage(damage, owner_body)
            confirmed_hits += 1
            var impact_position := (owner_body.global_position + (target as Node2D).global_position) * 0.5 if target is Node2D else query.transform.origin
            if target.has_method("apply_melee_impulse"):
                target.apply_melee_impulse(owner_body.global_position, 310.0 if damage < 3 else 430.0)
            _impact_feedback(impact_position, CombatImpactVFX.Kind.HIT, 6.0 if damage < 3 else 8.0, true)
        elif target != null and target.has_method("apply_melee_impulse"):
            target.apply_melee_impulse(owner_body.global_position, 310.0)
            confirmed_hits += 1
            _impact_feedback((owner_body.global_position + (target as Node2D).global_position) * 0.5, CombatImpactVFX.Kind.HIT, 3.0, false)
    if confirmed_hits == 0:
        var miss_position := owner_body.global_position + Vector2(float(facing_provider.facing) * forward, -28.0)
        _spawn_effect(miss_position, CombatImpactVFX.Kind.MISS)

func _power(method: String) -> float:
    if owner_body.neon.has_method(method): return float(owner_body.neon.call(method))
    return (4.0 if method=="damage_multiplier" else 2.0) if owner_body.neon.is_flying() else 1.0

func _target_visible(target: Node2D) -> bool:
    var start:=owner_body.global_position+Vector2(0,-28)
    var query:=PhysicsRayQueryParameters2D.create(start,target.global_position+Vector2(0,-24))
    var excluded: Array[RID]=[owner_body.get_rid()]
    for candidate in owner_body.get_tree().get_nodes_in_group("damageable"):
        if candidate==target or not candidate is CollisionObject2D: continue
        if candidate.has_method("lum_capabilities") and ("world" in candidate.lum_capabilities() or "destructible" in candidate.lum_capabilities()): continue
        excluded.append(candidate.get_rid())
    query.exclude=excluded
    var hit:=owner_body.get_world_2d().direct_space_state.intersect_ray(query)
    return hit.is_empty() or hit.collider==target

func _reflect_projectiles() -> void:
    var shape := RectangleShape2D.new()
    shape.size = Vector2(112.0, 82.0)
    var query := PhysicsShapeQueryParameters2D.new()
    query.shape = shape
    query.transform = Transform2D(
        0.0,
        owner_body.global_position + Vector2(float(facing_provider.facing) * 58.0, -28.0)
    )
    query.exclude = [owner_body.get_rid()]
    query.collide_with_areas = true
    query.collide_with_bodies = false
    for hit in owner_body.get_world_2d().direct_space_state.intersect_shape(query, 12):
        var target := hit.get("collider") as Node
        if target != null and target.has_method("reflect_from_player"):
            var was_reflected := bool(target.get("reflected"))
            target.reflect_from_player(owner_body, float(facing_provider.facing))
            if not was_reflected and bool(target.get("reflected")):
                _impact_feedback(target.global_position, CombatImpactVFX.Kind.REFLECT, 4.0, false)

func _impact_feedback(position_value: Vector2, kind: CombatImpactVFX.Kind, shake: float, use_hit_stop: bool) -> void:
    _spawn_effect(position_value, kind)
    var camera := owner_body.get_node_or_null("Camera2D") as PlayerCamera
    if camera != null:
        camera.add_impact_shake(shake, 0.10 if kind == CombatImpactVFX.Kind.HIT else 0.07)
    if use_hit_stop:
        _short_hit_stop(0.045)

func _spawn_effect(position_value: Vector2, kind: CombatImpactVFX.Kind) -> void:
    var effect := IMPACT_VFX_SCRIPT.new() as CombatImpactVFX
    effect.setup(kind, float(facing_provider.facing))
    owner_body.get_tree().current_scene.add_child(effect)
    effect.global_position = position_value

func _short_hit_stop(duration: float) -> void:
    if owner_body.get_tree().has_meta("katana_hit_stop"):
        return
    owner_body.get_tree().set_meta("katana_hit_stop", true)
    Engine.time_scale = 0.08
    await owner_body.get_tree().create_timer(duration, true, false, true).timeout
    Engine.time_scale = 1.0
    owner_body.get_tree().remove_meta("katana_hit_stop")
