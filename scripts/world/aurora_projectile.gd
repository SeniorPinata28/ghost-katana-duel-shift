class_name AuroraProjectile
extends Area2D

var direction := Vector2.LEFT
var speed := 410.0
var lifetime := 3.0
var reflected := false

func _ready() -> void:
    add_to_group("blast_pushable")
    add_to_group("lum_interactable")
    var collider := CollisionShape2D.new()
    var shape := CircleShape2D.new()
    shape.radius = 8.0
    collider.shape = shape
    add_child(collider)
    body_entered.connect(_on_body_entered)
    area_entered.connect(_on_area_entered)
    queue_redraw()

func apply_blast_impulse(origin: Vector2, force: float) -> void:
    var away := global_position - origin
    if away.is_zero_approx():
        away = Vector2.RIGHT
    direction = away.normalized()
    speed = maxf(speed, force * 1.25)
    reflected = true
    queue_redraw()

func _physics_process(delta: float) -> void:
    global_position += direction.normalized() * speed * delta
    lifetime -= delta
    if lifetime <= 0.0:
        queue_free()

func _on_body_entered(body: Node2D) -> void:
    if body.is_in_group("neon_clones") and not reflected:
        body.take_damage(1.0,self)
        queue_free()
    elif body is Player2D and not reflected:
        body.take_hit(signf(direction.x))
        queue_free()
    elif body.has_method("take_damage") and reflected:
        body.take_damage(1, self)
        queue_free()

    elif body is StaticBody2D:
        var effect:=body.get_parent()
        if effect is LumAbilityEffect and effect.action=="barrier":
            effect.durability-=1
            effect.runtime.notify("Барьер остановил вражеский снаряд")
            if effect.durability<=0: effect.queue_free()
        queue_free()

func _on_area_entered(area: Area2D) -> void:
    if area.get_parent() is NeonLine2D and not area.get_parent().spatial_cut and not reflected:
        reflected = true
        direction *= -1.0
        speed *= 1.25
        queue_redraw()

func reflect_from_player(player: Player2D, facing: float) -> void:
    if reflected:
        return
    reflected = true
    direction = Vector2(signf(facing), -0.05).normalized()
    speed *= 1.35
    global_position = player.global_position + Vector2(signf(facing) * 72.0, -34.0)
    queue_redraw()

func _draw() -> void:
    draw_circle(Vector2.ZERO, 8.0, Color("00e5ff") if reflected else Color("ffffff"))
    draw_circle(Vector2.ZERO, 14.0, Color(0.0, 0.9, 1.0, 0.15) if reflected else Color(1.0, 0.2, 0.4, 0.15))
