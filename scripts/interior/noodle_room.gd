extends Node2D

# The street Player is moved here; this scene never owns a second Player.
const SPAWN := Vector2(126, 474)
const EXIT_ZONE := Rect2(24, 354, 72, 120)
const TALK_ZONE := Rect2(410, 374, 160, 100)
const OWNER_IMAGE := preload("res://assets/environment/noodle_episode/noodle_owner.png")

var owner_sprite: Sprite2D
var work_time := 0.0

func _ready() -> void:
    owner_sprite = Sprite2D.new()
    owner_sprite.name = "NoodleOwner"
    owner_sprite.texture = OWNER_IMAGE
    owner_sprite.region_enabled = true
    owner_sprite.region_rect = Rect2(105, 17, 737, 1490)
    owner_sprite.centered = false
    owner_sprite.scale = Vector2(76.0 / 737.0, 152.0 / 1490.0)
    owner_sprite.position = Vector2(471, 167)
    owner_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    var shader := Shader.new()
    shader.code = """
shader_type canvas_item;
void fragment() {
    vec4 base = texture(TEXTURE, UV) * COLOR;
    // Remove the translucent reference aura; hide the body behind the counter.
    base.a = smoothstep(0.25, 0.65, base.a);
    float source_y = UV.y * 1536.0;
    if (source_y > 17.0 + 1490.0 * 0.81) { base.a = 0.0; }
    COLOR = base;
}
"""
    var material := ShaderMaterial.new()
    material.shader = shader
    owner_sprite.material = material
    add_child(owner_sprite)

func _process(delta: float) -> void:
    # Quiet prepared behaviour: working at the counter, resting during dialogue.
    if InputContextManager.context == InputContextManager.Context.ROOM:
        work_time += delta
        owner_sprite.position.y = 167.0 + sin(work_time * 1.7) * 0.5

func interaction_at(player: Player2D) -> String:
    var feet := to_local(player.global_position)
    if feet.x > 850: return "noodle_home"
    if absf(feet.x-390) < 65: return "seat"
    var body := Rect2(feet + Vector2(-18, -68), Vector2(36, 68))
    if EXIT_ZONE.intersects(body):
        return "exit"
    if TALK_ZONE.has_point(feet + Vector2(0, -34)):
        return "owner"
    return ""
