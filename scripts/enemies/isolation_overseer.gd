class_name IsolationOverseer
extends CharacterBody2D

signal phase_changed(phase: int)
signal defeated

const PROJECTILE_SCRIPT := preload("res://scripts/world/aurora_projectile.gd")
const CORPSE_SCRIPT := preload("res://scripts/world/enemy_corpse.gd")

@export var phase_one_armor := 4.0
@export var phase_two_health := 5.0

var player: Player2D
var phase := 1
var armor := 4.0
var health := 5.0
var fire_left := 0.7
var dash_left := 0.0
var action_left := 0.0
var active := false
var hurt_lock := 0.0
var lum_snare_left:=0.0

func apply_lum_snare(seconds: float) -> void:
    lum_snare_left=maxf(lum_snare_left,minf(seconds,1.0))
var visual: Sprite2D
var telegraph_left:=0.0
var prepared_action:=""
var attack_flash:=0.0
var facing:=1.0
const IDLE_ART=preload("res://assets/enemies/aurora/shooter_idle.png")
const ATTACK_ART=preload("res://assets/enemies/aurora/shooter_attack.png")
const WALK_ART=preload("res://assets/enemies/aurora/shooter_front.png")

func _ready() -> void:
    z_index = 8
    armor = phase_one_armor
    health = phase_two_health
    add_to_group("damageable")
    add_to_group("enemies")
    add_to_group("boss")
    add_to_group("focus_revealable")
    visual=Sprite2D.new()
    visual.region_enabled=true
    add_child(visual)
    _update_visual()
    queue_redraw()

func activate(target: Player2D) -> void:
    player = target
    active = true
    AuroraDirector.set_lockdown(true)
    AuroraDirector.set_alert(1.0)

func _physics_process(delta: float) -> void:
    if lum_snare_left>0:
        lum_snare_left=maxf(0,lum_snare_left-delta)
        velocity=Vector2.ZERO
        return
    if not active or player == null or player.dead:
        return
    hurt_lock = maxf(0.0, hurt_lock - delta)
    fire_left = maxf(0.0, fire_left - delta)
    action_left = maxf(0.0, action_left - delta)
    attack_flash=maxf(0,attack_flash-delta)
    facing=signf(player.global_position.x-global_position.x)
    if is_zero_approx(facing): facing=1
    if telegraph_left>0:
        telegraph_left=maxf(0,telegraph_left-delta)
        velocity.x=0
        if telegraph_left<=0:
            if prepared_action=="dash": dash_left=0.24
            else: _fire_burst(3)
            attack_flash=0.25
            prepared_action=""
            fire_left=1.25 if phase==1 else 0.85
            action_left=0.55
    if dash_left > 0.0:
        dash_left = maxf(0.0, dash_left - delta)
        velocity.x = signf(player.global_position.x - global_position.x) * 560.0
    else:
        if telegraph_left<=0:
            var distance:=absf(player.global_position.x-global_position.x)
            velocity.x=facing*95 if distance>230 else -facing*45 if distance<130 else 0
            _choose_action()
    if not is_on_floor():
        velocity.y = minf(velocity.y + 1700.0 * delta, 760.0)
    move_and_slide()
    _check_contact()
    _update_visual()
    queue_redraw()

func _choose_action() -> void:
    if action_left > 0.0:
        return
    if telegraph_left>0: return
    if fire_left<=0:
        prepared_action="dash" if phase==2 and absf(player.global_position.x-global_position.x)>150 else "burst"
        telegraph_left=0.45
        action_left=0.45

func _fire_burst(count: int) -> void:
    var base_direction := (player.global_position + Vector2(0.0, -30.0) - (global_position + Vector2(0.0, -70.0))).normalized()
    for index in range(count):
        var projectile := PROJECTILE_SCRIPT.new() as AuroraProjectile
        var offset_angle := (float(index) - float(count - 1) * 0.5) * 0.14
        projectile.direction = base_direction.rotated(offset_angle)
        projectile.speed = 460.0 if phase == 2 else 390.0
        get_parent().add_child(projectile)
        projectile.global_position = global_position + Vector2(0.0, -70.0)

func take_damage(amount: float, _source: Node = null) -> void:
    if hurt_lock > 0.0 or not active:
        return
    hurt_lock = 0.10
    if phase == 1:
        armor -= amount
        if armor <= 0:
            phase = 2
            phase_changed.emit(phase)
            velocity.y = -260.0
    else:
        health -= amount
        if health <= 0:
            active = false
            defeated.emit()
            _leave_corpse()
            queue_free()

func _leave_corpse() -> void:
    var corpse = CORPSE_SCRIPT.new()
    var parent := get_tree().current_scene if get_tree().current_scene != null else get_parent()
    parent.add_child(corpse)
    corpse.global_position = global_position + Vector2(0.0, -8.0)
    corpse.copy_from(visual, Vector2(88.0, 24.0))
    corpse.linear_velocity = Vector2(clampf(velocity.x * 0.35, -180.0, 180.0), maxf(110.0, velocity.y))

func apply_melee_impulse(origin: Vector2, force: float) -> void:
    if not active:
        return
    var direction := signf(global_position.x - origin.x)
    velocity.x = (direction if not is_zero_approx(direction) else 1.0) * minf(force, 220.0)
    velocity.y = minf(velocity.y, -90.0)

func _check_contact() -> void:
    for index in range(get_slide_collision_count()):
        var collision := get_slide_collision(index)
        var collider := collision.get_collider()
        if collider is Player2D:
            collider.take_hit(signf(collider.global_position.x - global_position.x))

func _update_visual() -> void:
    if visual==null: return
    if attack_flash>0 or telegraph_left>0:
        visual.texture=ATTACK_ART
        visual.region_rect=Rect2(116,70,330,186)
        visual.scale=Vector2.ONE*0.82
    elif absf(velocity.x)>10:
        visual.texture=WALK_ART
        visual.region_rect=Rect2(180,0,120,256)
        visual.scale=Vector2.ONE*0.6
    else:
        visual.texture=IDLE_ART
        visual.region_rect=Rect2(114,68,205,188)
        visual.scale=Vector2.ONE*0.82
    visual.flip_h=facing<0
    visual.position=Vector2(0,-visual.region_rect.size.y*visual.scale.y*0.5)
    visual.modulate=Color(1,0.55,0.55) if hurt_lock>0 else Color.WHITE

func _draw() -> void:
    var color:=Color("ff2bd6") if phase==1 else Color("00e5ff")
    draw_rect(Rect2(-55,-178,110,8),Color("17243a"))
    var ratio:=maxf(0.0,armor)/maxf(1.0,phase_one_armor) if phase==1 else maxf(0.0,health)/maxf(1.0,phase_two_health)
    draw_rect(Rect2(-55,-178,110*ratio,8),color)
    draw_string(ThemeDB.fallback_font,Vector2(-75,-185),"AURORA · "+("ARMOR" if phase==1 else "CORE"),HORIZONTAL_ALIGNMENT_LEFT,-1,15,color)
    if telegraph_left>0:
        draw_line(Vector2(0,-55),Vector2(facing*260,-55),Color(1,0.15,0.2,0.7),3)
        draw_arc(Vector2(0,-55),65,0,TAU*(1-telegraph_left/0.45),24,color,3)
