extends RigidBody2D

var sprite: Sprite2D
var current_snare := 0.0


func _ready() -> void:
	collision_layer = 8
	collision_mask = 1
	gravity_scale = 1.0
	linear_damp = 1.4
	angular_damp = 3.0
	contact_monitor = true
	max_contacts_reported = 4
	add_to_group("pushable_corpse")
	add_to_group("gravity_objects")
	add_to_group("vortex_small_objects")
	add_to_group("blast_pushable")
	add_to_group("lum_interactable")
	var physics_material := PhysicsMaterial.new()
	physics_material.friction = 0.45
	physics_material.bounce = 0.05
	physics_material_override = physics_material
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(56.0, 18.0)
	collider.shape = shape
	collider.position = Vector2.ZERO
	collider.name = "CollisionShape2D"
	add_child(collider)
	sleeping = false


func copy_from(source: Sprite2D, collider_size := Vector2(56.0, 18.0)) -> void:
	if source == null:
		return
	sprite = Sprite2D.new()
	sprite.texture = source.texture
	sprite.region_enabled = source.region_enabled
	sprite.region_rect = source.region_rect
	sprite.hframes = source.hframes
	sprite.vframes = source.vframes
	sprite.frame = source.frame
	sprite.flip_h = source.flip_h
	sprite.flip_v = source.flip_v
	sprite.scale = source.scale
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.rotation = PI * 0.5
	sprite.modulate = Color(0.68, 0.70, 0.78, 0.96)
	add_child(sprite)
	var collider := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collider != null and collider.shape is RectangleShape2D:
		(collider.shape as RectangleShape2D).size = collider_size


func lum_capabilities() -> Array:
	return ["world", "movable", "impulse", "snare", "dampen", "corpse"]


func lum_target_point() -> Vector2:
	return global_position


func lum_apply(operation: String, data: Dictionary, source: Player2D, direction: float) -> bool:
	match operation:
		"impulse":
			apply_melee_impulse(source.global_position, float(data.get("impulse", 300.0)))
			return true
		"snare":
			current_snare = maxf(current_snare, float(data.get("seconds", 0.5)))
			linear_velocity = Vector2.ZERO
			angular_velocity = 0.0
			sleeping = true
			return true
		"dampen":
			var factor := clampf(1.0 - float(data.get("config", {}).get("power", 1.0)) / 3.0, 0.0, 1.0)
			linear_velocity *= factor
			angular_velocity *= factor
			return true
		_:
			return false


func apply_melee_impulse(origin: Vector2, force: float) -> void:
	var away := global_position - origin
	if is_zero_approx(away.x):
		away.x = 1.0
	linear_velocity = Vector2(signf(away.x) * force * 0.65, minf(linear_velocity.y, -force * 0.12))
	angular_velocity = signf(away.x) * minf(force / 130.0, 5.5)
	sleeping = false


func apply_blast_impulse(origin: Vector2, force: float) -> void:
	var away := global_position - origin
	if away.is_zero_approx():
		away = Vector2.RIGHT
	apply_central_impulse(away.normalized() * force * 0.45)
	sleeping = false


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if current_snare>0: state.linear_velocity=Vector2.ZERO
	else: state.linear_velocity.y=minf(state.linear_velocity.y+2200.0*state.step,900.0)

func _physics_process(delta: float) -> void:
	if current_snare > 0.0:
		current_snare = maxf(0.0, current_snare - delta)
		if current_snare <= 0.0:
			sleeping = false
