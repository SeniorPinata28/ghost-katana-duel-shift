class_name ModularEnvironmentObject
extends StaticBody2D

signal damaged(health: float, max_health: int)
signal destroyed(object_id: String)

@export var object_id := "environment_object"
@export var destructible := true
@export var max_health := 3
@export var damage_multiplier := 1.0
@export var source_texture: Texture2D
@export var source_region := Rect2()
@export var visual_size := Vector2(96.0, 40.0)
@export var collision_size := Vector2(94.0, 34.0)
@export var remove_generated_background := true

var health := 3.0
var sprite: Sprite2D
var collider: CollisionShape2D

func setup(
    texture_value: Texture2D,
    region_value: Rect2,
    visual_size_value: Vector2,
    collision_size_value: Vector2,
    can_be_destroyed: bool,
    health_value: int,
    persistent_id: String,
    remove_background_value := true
) -> void:
    source_texture = texture_value
    source_region = region_value
    visual_size = visual_size_value
    collision_size = collision_size_value
    remove_generated_background = remove_background_value
    object_id = persistent_id
    destructible = can_be_destroyed
    max_health = maxi(1, health_value)
    health = max_health
    sprite = Sprite2D.new()
    sprite.texture = texture_value
    sprite.region_enabled = true
    sprite.region_rect = region_value
    sprite.centered = true
    sprite.position = Vector2(0.0, visual_size_value.y * 0.5)
    sprite.scale = visual_size_value / region_value.size
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    if remove_background_value:
        sprite.material = _background_removal_material()
    add_child(sprite)
    collider = CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = collision_size_value
    collider.shape = shape
    collider.position = Vector2(0.0, collision_size_value.y * 0.5)
    add_child(collider)
    z_index = 2

func _ready() -> void:
    sprite = get_node_or_null("Sprite2D") as Sprite2D
    collider = get_node_or_null("CollisionShape2D") as CollisionShape2D
    health = max_health
    if sprite == null and source_texture != null and source_region.size.x > 0.0 and source_region.size.y > 0.0:
        setup(
            source_texture, source_region, visual_size, collision_size,
            destructible, max_health, object_id, remove_generated_background
        )
    if destructible:
        add_to_group("damageable")
        add_to_group("destructible_environment")
    if _was_destroyed():
        queue_free()

func take_damage(amount: float, _source: Node = null) -> void:
    if not destructible or health <= 0:
        return
    var applied_damage := maxf(0.0, amount * damage_multiplier)
    health = maxf(0, health - applied_damage)
    _refresh_damage_visual()
    damaged.emit(health, max_health)
    if health <= 0:
        _destroy()

func _refresh_damage_visual() -> void:
    if sprite == null:
        return
    var damage_ratio := 1.0 - float(health) / float(max_health)
    sprite.modulate = Color(1.0, 1.0 - damage_ratio * 0.42, 1.0 - damage_ratio * 0.52, 1.0)

func _destroy() -> void:
    _persist_destroyed()
    if collider != null:
        collider.set_deferred("disabled", true)
    destroyed.emit(object_id)
    if sprite == null:
        queue_free()
        return
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(sprite, "modulate:a", 0.0, 0.20)
    tween.tween_property(sprite, "scale", sprite.scale * 0.88, 0.20)
    tween.chain().tween_callback(queue_free)

func _persist_destroyed() -> void:
    var destroyed_objects: Array = SaveManager.get_value("destroyed_environment_objects", []).duplicate()
    if object_id not in destroyed_objects:
        destroyed_objects.append(object_id)
        SaveManager.set_value("destroyed_environment_objects", destroyed_objects, true)

func _was_destroyed() -> bool:
    var destroyed_objects: Array = SaveManager.get_value("destroyed_environment_objects", [])
    return object_id in destroyed_objects

func _background_removal_material() -> ShaderMaterial:
    var shader := Shader.new()
    shader.code = """
shader_type canvas_item;

void fragment() {
    vec4 color = texture(TEXTURE, UV);
    float brightest = max(color.r, max(color.g, color.b));
    float darkest = min(color.r, min(color.g, color.b));
    float color_range = brightest - darkest;
    bool bright_background = brightest > 0.92 && color_range < 0.07;
    bool black_background = brightest < 0.018;
    color.a = (bright_background || black_background) ? 0.0 : color.a;
    COLOR = color;
}
"""
    var material := ShaderMaterial.new()
    material.shader = shader
    return material
