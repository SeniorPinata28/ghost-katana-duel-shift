class_name Player2D
extends CharacterBody2D

signal died
signal stats_changed
signal state_changed(state: int)

enum State {
    GROUND, RUN, SLIDE_STOP, JUMP, FALL, WALL_SLIDE, WALL_JUMP,
    FLIP, DASH, LIGHT_DASH, NEON, KATANA_ATTACK, PISTOL_ATTACK, INJURED, CROUCH
}

const MOVEMENT_SCRIPT := preload("res://scripts/player/player_movement_2d.gd")
const ACROBATICS_SCRIPT := preload("res://scripts/player/player_acrobatics.gd")
const COMBAT_SCRIPT := preload("res://scripts/player/player_combat_2d.gd")
const WEAPON_SCRIPT := preload("res://scripts/player/player_weapon_controller.gd")
const NEON_SCRIPT := preload("res://scripts/player/player_neon_abilities.gd")
const FOCUS_SCRIPT := preload("res://scripts/player/player_focus_controller.gd")
const VFX_SCRIPT := preload("res://scripts/player/player_vfx_controller.gd")
const ANIMATION_SCRIPT := preload("res://scripts/player/player_animation_controller.gd")

var developer_test_mode:=false
var developer_unlimited:=true
var developer_invulnerable:=true
var thunder: ThunderKatana
var tattoo_abilities: TattooAbilityController
var crouch: PlayerCrouch
var external_slows: Dictionary = {}
var wing_visual: Node2D
var dead := false
var injured_mode := false
var movement_speed_multiplier := 1.0
var current_state: State = State.GROUND
var animation_test_unlock := false
var animation_preview_locked := false
var movement: PlayerMovement2D
var acrobatics: PlayerAcrobatics
var combat: PlayerCombat2D
var weapon: PlayerWeaponController
var neon: PlayerNeonAbilities
var focus: PlayerFocusController
var vfx: PlayerVFXController
var animation
var sprite: AnimatedSprite2D

func _ready() -> void:
    add_to_group("player")
    movement = MOVEMENT_SCRIPT.new() as PlayerMovement2D
    acrobatics = ACROBATICS_SCRIPT.new() as PlayerAcrobatics
    combat = COMBAT_SCRIPT.new() as PlayerCombat2D
    weapon = WEAPON_SCRIPT.new() as PlayerWeaponController
    neon = NEON_SCRIPT.new() as PlayerNeonAbilities
    focus = FOCUS_SCRIPT.new() as PlayerFocusController
    vfx = VFX_SCRIPT.new() as PlayerVFXController
    animation = ANIMATION_SCRIPT.new()
    for component in [movement, acrobatics, combat, weapon, neon, focus, vfx, animation]:
        add_child(component)
    movement.setup(self)
    acrobatics.setup(self)
    combat.setup(self, movement)
    weapon.setup(self, movement)
    neon.setup(self, movement)
    focus.setup(self)
    vfx.setup(self)
    _build_collision()
    _build_visual()
    crouch=preload("res://scripts/player/player_crouch.gd").new()
    add_child(crouch)
    crouch.setup(self)
    animation.setup(self, sprite)
    var arm_mark := preload("res://scripts/player/tattoo_arm_mark.gd").new()
    arm_mark.name = "TattooArmMark"
    sprite.add_child(arm_mark)
    thunder=preload("res://scripts/abilities/thunder_katana.gd").new()
    thunder.name="ThunderKatana"
    add_child(thunder)
    thunder.setup(self)
    wing_visual = preload("res://scripts/player/neon_wing_visual.gd").new()
    add_child(wing_visual)
    wing_visual.setup(self)
    stats_changed.emit()

func _physics_process(delta: float) -> void:
    _tick_external_slows(delta)
    thunder.tick(delta)
    if thunder.is_active:
        current_state=State.KATANA_ATTACK
        _update_visual()
        return
    if animation_preview_locked:
        focus.deactivate()
        velocity = Vector2.ZERO
        queue_redraw()
        return
    if dead:
        focus.deactivate()
        velocity.y = minf(velocity.y + 1850.0 * delta, 900.0)
        move_and_slide()
        return
    crouch.tick()
    if not neon.is_flying():
        if acrobatics.ledge_hanging:
            acrobatics.tick(delta)
            if not acrobatics.ledge_hanging: movement.tick(delta,neon.is_dashing())
        else:
            movement.tick(delta, neon.is_dashing())
            acrobatics.tick(delta)
    elif acrobatics.ledge_hanging:
        acrobatics.release_ledge()
    combat.tick(delta)
    weapon.tick(delta)
    neon.tick(delta)
    focus.tick(delta)
    move_and_slide()
    _push_contacted_corpses()
    _resolve_state()
    _update_visual()
    queue_redraw()
    stats_changed.emit()

func _build_collision() -> void:
    if get_node_or_null("CollisionShape2D") != null:
        return
    var collider := CollisionShape2D.new()
    collider.name = "CollisionShape2D"
    var shape := CapsuleShape2D.new()
    shape.radius = 18.0
    shape.height = 68.0
    collider.shape = shape
    collider.position = Vector2(0.0, -34.0)
    add_child(collider)

func _push_contacted_corpses() -> void:
    if absf(velocity.x)>15:
        for body in get_tree().get_nodes_in_group("gravity_objects"):
            if not body is RigidBody2D or not LumWorldInteraction.active(body) or body.freeze: continue
            if body.global_position.distance_to(global_position+Vector2(0,-10))<44:
                body.apply_central_impulse(Vector2(signf(velocity.x)*8,-1))
                body.sleeping=false
    for index in get_slide_collision_count():
        var collision := get_slide_collision(index)
        var body := collision.get_collider()
        if not body is RigidBody2D or not body.is_in_group("pushable_corpse"):
            continue
        var direction := signf(velocity.x)
        if is_zero_approx(direction):
            direction = -signf(collision.get_normal().x)
        if is_zero_approx(direction):
            continue
        body.apply_central_impulse(Vector2(direction * 34.0, -5.0))

func _build_visual() -> void:
    sprite = get_node_or_null("PlayerVisual") as AnimatedSprite2D
    if sprite == null:
        sprite = AnimatedSprite2D.new()
        sprite.name = "PlayerVisual"
        add_child(sprite)
    sprite.centered = true
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    sprite.material = _player_readability_material()

func _player_readability_material() -> ShaderMaterial:
    var shader := Shader.new()
    shader.code = """
shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(0.45, 0.95, 1.0, 0.78);
uniform float outline_width = 1.35;

void fragment() {
    vec4 base = texture(TEXTURE, UV) * COLOR;
    vec2 px = TEXTURE_PIXEL_SIZE * outline_width;
    float nearby_alpha = 0.0;
    nearby_alpha = max(nearby_alpha, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
    nearby_alpha = max(nearby_alpha, texture(TEXTURE, UV - vec2(px.x, 0.0)).a);
    nearby_alpha = max(nearby_alpha, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
    nearby_alpha = max(nearby_alpha, texture(TEXTURE, UV - vec2(0.0, px.y)).a);
    nearby_alpha = max(nearby_alpha, texture(TEXTURE, UV + px).a);
    nearby_alpha = max(nearby_alpha, texture(TEXTURE, UV - px).a);
    nearby_alpha = max(nearby_alpha, texture(TEXTURE, UV + vec2(px.x, -px.y)).a);
    nearby_alpha = max(nearby_alpha, texture(TEXTURE, UV + vec2(-px.x, px.y)).a);
    float outline_alpha = step(0.04, nearby_alpha) * (1.0 - step(0.04, base.a));
    COLOR = mix(base, outline_color, outline_alpha * outline_color.a);
}
"""
    var material := ShaderMaterial.new()
    material.shader = shader
    return material

func _resolve_state() -> void:
    var next: State = State.GROUND
    if injured_mode:
        next = State.INJURED
    elif neon.is_dashing():
        next = State.LIGHT_DASH if has_tattoo_ability("movement") else State.DASH
    elif weapon.firing_active > 0.0:
        next = State.PISTOL_ATTACK
    elif combat.attack_active > 0.0:
        next = State.KATANA_ATTACK
    elif neon.is_flying():
        next = State.NEON
    elif acrobatics.ledge_hanging:
        next = State.WALL_SLIDE
    elif acrobatics.wall_jump_left > 0.0:
        next = State.WALL_JUMP
    elif acrobatics.flipping:
        next = State.FLIP
    elif acrobatics.is_wall_sliding():
        next = State.WALL_SLIDE
    elif not is_on_floor():
        next = State.JUMP if velocity.y < 0.0 else State.FALL
    elif crouch!=null and crouch.is_crouching:
        next = State.CROUCH
    elif movement.is_braking_slide():
        next = State.SLIDE_STOP
    elif absf(velocity.x) > 15.0:
        next = State.RUN
    if next != current_state:
        current_state = next
        state_changed.emit(current_state)

func _update_visual() -> void:
    if sprite == null:
        return
    sprite.flip_h = (acrobatics.ledge_facing if acrobatics.ledge_hanging else (combat.cut_facing if combat.preparing_spatial else movement.facing)) < 0.0
    sprite.modulate = vfx.get_tint()
    animation.update_for_state(current_state)
    if current_state==State.CROUCH:
        sprite.frame=0
        sprite.pause()

func state_name() -> String:
    if current_state==State.PISTOL_ATTACK:
        return "КОМБО КУЛАКОВ" if weapon.is_punching() else "ЭНЕРГОВЫСТРЕЛ"
    return State.keys()[current_state]

func set_animation_test_unlock(value: bool) -> void:
    animation_test_unlock = value

func set_animation_preview_locked(value: bool) -> void:
    animation_preview_locked = value
    if value:
        velocity = Vector2.ZERO
        focus.deactivate()

func has_neon_access() -> bool:
    return animation_test_unlock or LumManager.has_neon_access()

func has_tattoo_ability(id: String) -> bool:
    if developer_test_mode and (id in TattooManager.ORDER or id in ["movement","perception","reality_distortion"]): return true
    if id == "movement": return animation_test_unlock or TattooManager.can_use("dash")
    if id == "reality_distortion": return animation_test_unlock or TattooManager.can_use("neon_wave")
    return animation_test_unlock or TattooManager.can_use(id)

func can_afford_neon(cost: float) -> bool:
    return (developer_test_mode and developer_unlimited) or animation_test_unlock or LumManager.local_charge >= cost

func spend_neon_charge(cost: float) -> bool:
    if animation_test_unlock or (developer_test_mode and developer_unlimited):
        return true
    return LumManager.spend_charge(cost)

func set_injured(value: bool) -> void:
    injured_mode = value
    movement_speed_multiplier = 0.32 if value else 1.0
    if value:
        neon.cancel_flight()
        focus.deactivate()

func take_hit(direction: float) -> void:
    var runtime: Node=get_meta("lum_runtime",null)
    if direction!=0 and runtime!=null and runtime.absorb_hit(): return
    if developer_test_mode and developer_invulnerable: return
    if dead or neon.is_invulnerable():
        return
    combat.preparing_spatial=false
    combat.spatial_cut_pending=false
    combat.strike_pending=false
    neon.cancel_flight()
    clear_external_slows()
    dead = true
    velocity = Vector2(direction * 250.0, -240.0)
    GameManager.report_player_death()
    died.emit()

func restore_at_checkpoint() -> void:
    dead = false
    set_injured(false)
    global_position = GameManager.checkpoint
    velocity = Vector2.ZERO

func _draw() -> void:
    if sprite == null or sprite.sprite_frames == null or sprite.sprite_frames.get_animation_names().is_empty():
        draw_circle(Vector2(0.0, -52.0), 18.0, Color("1b203d"))
        draw_rect(Rect2(-16.0, -38.0, 32.0, 48.0), Color("d9354f"))
        draw_line(Vector2(-12.0, 10.0), Vector2(-14.0, 34.0), Color("15172b"), 7.0)
        draw_line(Vector2(12.0, 10.0), Vector2(14.0, 34.0), Color("15172b"), 7.0)
    if combat != null and combat.preparing_spatial:
        draw_line(Vector2(combat.cut_facing*24,-32),Vector2(combat.cut_facing*100,-32),Color("76d1d7"),2)
    if combat != null and combat.attack_active > 0.0:
        var from_angle := -0.9 if movement.facing > 0.0 else 2.4
        var to_angle := 0.8 if movement.facing > 0.0 else 3.9
        draw_arc(Vector2(movement.facing * 46.0, -36.0), 52.0, from_angle, to_angle, 18, Color("ff2bd6"), 5.0)
    if weapon != null and weapon.muzzle_flash_active > 0.0:
        var fist_position := Vector2(float(movement.facing) * 52.0, -32.0)
        draw_circle(fist_position, 13.0, Color(0.15, 0.95, 1.0, 0.30))
        draw_arc(fist_position, 17.0, 0.0, TAU, 20, Color(0.6, 1.0, 1.0, 0.9), 3.0)
    if neon != null and neon.neon_body:
        draw_circle(Vector2(0.0, -38.0), 54.0, Color(0.0, 0.9, 1.0, 0.14))
    if focus != null and focus.active:
        draw_arc(Vector2(0.0, -38.0), 62.0, 0.0, TAU, 36, Color(0.0, 0.9, 1.0, 0.28), 2.0)

# Transient influences are never saved. The drone refreshes this short lease.
func apply_external_slow(source_id: int, factor: float, seconds: float = 0.15) -> void:
    external_slows[source_id] = {"factor": clampf(factor, 0.05, 1.0), "left": maxf(0.0, seconds)}

func clear_external_slow(source_id: int) -> void:
    external_slows.erase(source_id)

func clear_external_slows() -> void:
    external_slows.clear()

func get_external_speed_factor() -> float:
    var factor := 1.0
    for lease in external_slows.values(): factor = minf(factor, float(lease["factor"]))
    return factor

func _tick_external_slows(delta: float) -> void:
    for source in external_slows.keys():
        external_slows[source]["left"] -= delta
        if external_slows[source]["left"] <= 0.0: external_slows.erase(source)
