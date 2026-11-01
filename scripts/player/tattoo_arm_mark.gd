extends Node2D
# Coordinates refer to source animation pixels, so the mark follows the hand.
var anchors: Dictionary
var sprite: AnimatedSprite2D
var elapsed := 0.0
var activation_left:=0.0
var low_effects:=false

func _ready() -> void:
    NeonLineManager.spatial_cut_created.connect(_on_cut)
    low_effects=bool(SaveManager.get_value("reduced_effects",false))
    sprite = get_parent() as AnimatedSprite2D
    anchors = JSON.parse_string(FileAccess.get_file_as_string("res://resources/tattoos/hand_anchors.json"))
    var shader := Shader.new()
    shader.code = """shader_type canvas_item;
uniform sampler2D hand_frame;
uniform vec2 frame_size;
uniform vec2 anchor_pixel;
varying vec2 local_point;
void vertex(){ local_point=VERTEX; }
void fragment(){
 vec4 skin=texture(hand_frame,(anchor_pixel+local_point)/frame_size);
 float mask=step(0.45,skin.r)*step(0.33,skin.g)*step(skin.g,0.81)*step(0.078,skin.r-skin.g)*step(0.078,skin.g-skin.b);
 COLOR.a*=skin.a*mask;
} """
    var ink_material := ShaderMaterial.new()
    ink_material.shader = shader
    material = ink_material

func _process(delta: float) -> void:
    var hero:=sprite.get_parent() as Player2D
    if hero.tattoo_abilities!=null and not hero.tattoo_abilities.ability_activated.is_connected(_on_ability):
        hero.tattoo_abilities.ability_activated.connect(_on_ability)
    elapsed += delta
    activation_left=maxf(0,activation_left-delta)
    visible = not TattooManager.owned_tattoos().is_empty()
    var clip := str(sprite.animation)
    if not visible or not anchors.has(clip) or sprite.frame >= anchors[clip].size():
        visible = false
        return
    var entry: Dictionary = anchors[clip][sprite.frame]
    var point := Vector2(entry.point[0], entry.point[1])
    var texture := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
    var offset := point - texture.get_size() * 0.5
    transform=Transform2D(Vector2(-1 if sprite.flip_h else 1,0),Vector2(0,1),Vector2(-offset.x if sprite.flip_h else offset.x,offset.y))
    material.set_shader_parameter("hand_frame", texture)
    material.set_shader_parameter("frame_size", texture.get_size())
    material.set_shader_parameter("anchor_pixel", point)
    queue_redraw()

func _draw() -> void:
    var hero := sprite.get_parent() as Player2D
    var id := TattooManager.selected_ability()
    var palette := {"katana":Color("ff507f"),"dash":Color("ffce72"),"neon_wave":Color("45f5e5"),"spatial_cut":Color("62cdd5"),"berserk":Color("ff4778"),"clones":Color("cb79ff"),"portals":Color("8f74ff"),"gravity":Color("ba79ff"),"thunder":Color("8cecff"),"vortex":Color("65cad2")}
    var color: Color = palette.get(id,Color("62cdd5"))
    if hero != null and hero.tattoo_abilities != null and hero.tattoo_abilities.berserk: color=Color("ff315d")
    if hero != null and hero.combat.preparing_spatial and LumManager.local_charge>=20: color=Color("62cdd5")
    if activation_left>0: color=Color("dcffff")
    var strokes := {"katana":PackedVector2Array([Vector2(-4,-6),Vector2(4,6)]),"dash":PackedVector2Array([Vector2(-5,4),Vector2(0,-5),Vector2(5,4)]),"neon_wave":PackedVector2Array([Vector2(-6,-4),Vector2(-2,0),Vector2(-6,4),Vector2(0,-4),Vector2(4,0),Vector2(0,4)]),"spatial_cut":PackedVector2Array([Vector2(-4,-6),Vector2(1,-1),Vector2(-1,1),Vector2(4,6)]),"berserk":PackedVector2Array([Vector2(-5,-4),Vector2(0,-1),Vector2(5,-4),Vector2(0,5),Vector2(-5,-4)]),"clones":PackedVector2Array([Vector2(-5,0),Vector2(-2,-4),Vector2(1,0),Vector2(4,-4)]),"portals":PackedVector2Array([Vector2(-5,0),Vector2(-2,-4),Vector2(2,-4),Vector2(5,0),Vector2(2,4),Vector2(-2,4),Vector2(-5,0)]),"gravity":PackedVector2Array([Vector2(-5,-4),Vector2(0,4),Vector2(5,-4)]),"thunder":PackedVector2Array([Vector2(2,-6),Vector2(-2,0),Vector2(2,0),Vector2(-2,6)]),"vortex":PackedVector2Array([Vector2(-5,-4),Vector2(0,-2),Vector2(5,-4),Vector2(3,3),Vector2(-4,3)])}
    var stroke: PackedVector2Array = strokes.get(id,strokes["spatial_cut"])
    if not low_effects: draw_polyline(stroke,Color(color,0.26),6.0,true)
    draw_polyline(stroke,color,2.5,true)
    if hero != null and hero.tattoo_abilities != null and hero.tattoo_abilities.berserk and not low_effects:
        draw_arc(Vector2.ZERO,9.0,0.0,TAU,20,Color(1.0,0.1,0.3,0.38),3.0,true)

func _on_cut(line: NeonLine2D) -> void:
    if line.owner_node == sprite.get_parent(): activation_left=0.15

func _on_ability(_id: String) -> void:
    activation_left=0.22
