extends Node2D
# The supplied reference sheet is sampled directly; no source art is overwritten.
var hero: Player2D
var image: Sprite2D
var elapsed := 0.0
var replacing := false
var prior_visible := true
const SHEET_PATH := "res://assets/player/neon_reference/1-Фото-1.jpg"
const POSES := [Rect2(13, 20, 322, 360), Rect2(340, 62, 325, 300), Rect2(665, 113, 311, 250), Rect2(972, 93, 308, 280), Rect2(55, 455, 429, 283), Rect2(497, 453, 363, 308), Rect2(842, 462, 422, 286)]
# Body center and feet in each cropped region keep pose changes anchored.
const CENTERS := [Vector2(180, 220), Vector2(166, 190), Vector2(164, 167), Vector2(161, 192), Vector2(256, 180), Vector2(181, 174), Vector2(269, 188)]

func setup(body: Player2D) -> void:
    hero = body
    image = Sprite2D.new()
    image.texture = load(SHEET_PATH) as Texture2D
    image.centered = false
    image.region_enabled = true
    image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    var shader := Shader.new()
    shader.code = """
shader_type canvas_item;
float key_alpha(vec4 c) {
    return c.a * (1.0 - smoothstep(0.18, 0.45, (c.g - max(c.r, c.b)) / max(c.g, 0.002)));
}
void fragment() {
    vec4 c = texture(TEXTURE, UV);
    float a = key_alpha(c);
    vec2 px = TEXTURE_PIXEL_SIZE * 2.0;
    float nearby = max(key_alpha(texture(TEXTURE, UV + vec2(px.x, 0.0))), key_alpha(texture(TEXTURE, UV - vec2(px.x, 0.0))));
    nearby = max(nearby, key_alpha(texture(TEXTURE, UV + vec2(0.0, px.y))));
    nearby = max(nearby, key_alpha(texture(TEXTURE, UV - vec2(0.0, px.y))));
    float edge = max(nearby - a, 0.0);
    float pulse = 0.5 + 0.5 * sin(TIME * 7.0);
    vec3 neon = mix(vec3(0.12, 0.85, 1.0), vec3(1.0, 0.15, 0.85), pulse);
    vec3 body = mix(c.rgb, c.rgb + neon * 0.24, pulse * 0.45);
    COLOR = vec4(mix(body, neon, edge), max(a, edge * 0.9)) * COLOR;
}

"""
    var material := ShaderMaterial.new()
    material.shader = shader
    image.material = material
    add_child(image)
    visible = false

func _process(delta: float) -> void:
    if hero == null or image == null: return
    var flying := hero.neon.is_flying() and not hero.dead and not hero.animation_preview_locked
    if flying and not replacing:
        prior_visible = hero.sprite.visible
        replacing = true
    elif not flying and replacing:
        hero.sprite.visible = prior_visible
        replacing = false
    visible = flying
    if not flying: return
    hero.sprite.visible = false
    elapsed += delta
    var speed := hero.velocity.length()
    var pose := 0
    if speed > 60.0: pose = 1
    if speed > 160.0: pose = 2
    if speed > 280.0: pose = 3
    if speed > 360.0: pose = 4 if int(elapsed * 8) % 2 == 0 else 6
    if hero.neon.is_dashing() and hero.acrobatics.flipping: pose = 5
    image.region_rect = POSES[pose]
    var facing := hero.movement.facing
    # Same body scale across poses. Tall standing body is about 240 source px.
    image.scale = Vector2(0.34 * facing, 0.34)
    image.position = Vector2(0, -42) - Vector2(CENTERS[pose].x * image.scale.x, CENTERS[pose].y * image.scale.y)
    if speed > 60.0:
        rotation = clampf(hero.velocity.y / maxf(160.0, absf(hero.velocity.x)), -0.7, 0.7) * facing
    else: rotation = 0.0
    modulate = Color(1.0, 0.9 + 0.1 * sin(elapsed * 8.0), 1.0)

func _exit_tree() -> void:
    if replacing and is_instance_valid(hero) and is_instance_valid(hero.sprite):
        hero.sprite.visible = prior_visible
