extends Node

signal library_rebuilt
signal preview_changed

const CLIP_ORDER: Array[String] = [
    "idle", "run", "crouch", "slide_stop", "jump", "fall", "wall_slide", "hang", "wall_jump",
    "flip", "dash", "attack_katana", "punch", "shoot", "injured", "neon"
]

const CLIP_DATA := {
    "idle": {"folder": "idle", "fps": 5.0, "loop": true},
    "run": {"folder": "run", "fps": 10.0, "loop": true},
    "crouch": {"folder": "crouch", "fps": 1.0, "loop": true},
    "slide_stop": {"folder": "slide_stop", "fps": 9.0, "loop": false},
    "jump": {"folder": "jump", "fps": 10.0, "loop": false},
    "fall": {"folder": "fall", "fps": 8.0, "loop": true},
    "wall_slide": {"folder": "wall_slide", "fps": 7.0, "loop": true},
    "hang": {"folder": "hang", "fps": 7.0, "loop": true},
    "wall_jump": {"folder": "wall_jump", "fps": 10.0, "loop": false},
    "flip": {"folder": "flip", "fps": 12.0, "loop": true},
    "dash": {"folder": "dash", "fps": 14.0, "loop": false},
    "attack_katana": {"folder": "attack_katana", "fps": 14.0, "loop": false},
    "punch": {"folder": "punch", "fps": 14.0, "loop": false},
    "shoot": {"folder": "shoot", "fps": 12.0, "loop": false},
    "injured": {"folder": "injured", "fps": 6.0, "loop": false},
    "neon": {"folder": "neon", "fps": 10.0, "loop": true}
}

const STATE_TO_CLIP := {
    Player2D.State.CROUCH: "crouch", Player2D.State.GROUND: "idle", Player2D.State.RUN: "run",
    Player2D.State.SLIDE_STOP: "slide_stop", Player2D.State.JUMP: "jump",
    Player2D.State.FALL: "fall", Player2D.State.WALL_SLIDE: "wall_slide",
    Player2D.State.WALL_JUMP: "wall_jump", Player2D.State.FLIP: "flip",
    Player2D.State.DASH: "dash", Player2D.State.LIGHT_DASH: "dash",
    Player2D.State.NEON: "neon", Player2D.State.KATANA_ATTACK: "attack_katana",
    Player2D.State.PISTOL_ATTACK: "shoot", Player2D.State.INJURED: "injured"
}

var body: Player2D
var sprite: AnimatedSprite2D
var manual_mode := false
var manual_clip := "idle"
var manual_paused := true
var speed_multiplier := 1.0
const HERO_VISUAL_SCALE := 0.34
const CLIP_CONTACT_SIDE := {"wall_slide":-1.0, "hang":-1.0}
const GRIP_HAND_PIXEL := Vector2(80,10)
const SHOOT_ALIGNMENT_X := 35.0
var visual_scale := HERO_VISUAL_SCALE
var visual_offset := Vector2(0.0, -37.0)
var last_state := -1
var source_counts: Dictionary = {}

func setup(owner_body: Player2D, owner_sprite: AnimatedSprite2D) -> void:
    body = owner_body
    sprite = owner_sprite
    sprite.frame_changed.connect(_on_frame_changed)
    rebuild_library()
    apply_visual_transform()

func rebuild_library() -> void:
    if sprite == null:
        return
    var library := SpriteFrames.new()
    if library.has_animation("default"):
        library.remove_animation("default")
    var run_textures := _load_sequence("run")
    source_counts.clear()
    for clip in CLIP_ORDER:
        library.add_animation(clip)
        var data: Dictionary = CLIP_DATA[clip]
        library.set_animation_loop(clip, bool(data["loop"]))
        library.set_animation_speed(clip, float(data["fps"]))
        var textures := _load_sequence(str(data["folder"]))
        source_counts[clip] = textures.size()
        if textures.is_empty():
            textures = _fallback_for_clip(clip, run_textures)
        for texture in textures:
            library.add_frame(clip, texture)
    sprite.sprite_frames = library
    sprite.speed_scale = speed_multiplier
    last_state = -1
    update_for_state(body.current_state if body != null else Player2D.State.GROUND, true)
    library_rebuilt.emit()

func update_for_state(state: int, force_restart := false) -> void:
    if sprite == null or manual_mode:
        return
    var clip := str(STATE_TO_CLIP.get(state, "idle"))
    if state == Player2D.State.PISTOL_ATTACK and body != null and body.weapon != null:
        clip = "punch" # Both close punches and energy fists use the supplied fist frames.
    if body!=null and body.acrobatics.ledge_hanging: clip="hang"
    if body != null and body.neon != null and body.neon.neon_body and state == Player2D.State.GROUND and source_frame_count("neon") > 0:
        clip = "neon"
    if force_restart or state != last_state or sprite.animation != clip:
        sprite.play(clip)
        sprite.frame = 0
    elif not sprite.is_playing() and sprite.sprite_frames.get_animation_loop(clip):
        sprite.play(clip)
    sprite.speed_scale = speed_multiplier
    if body!=null and body.acrobatics.ledge_hanging:
        sprite.frame=0
        sprite.pause()
    _apply_clip_alignment(clip)
    last_state = state

func _apply_clip_alignment(clip: String) -> void:
    if sprite == null:
        return
    if clip in CLIP_CONTACT_SIDE and body!=null:
        var wall_facing: float=body.acrobatics.ledge_facing if body.acrobatics.ledge_hanging else body.movement.facing
        if not body.acrobatics.ledge_hanging and body.is_on_wall_only(): wall_facing=-signf(body.get_wall_normal().x)
        sprite.flip_h=wall_facing*float(CLIP_CONTACT_SIDE[clip])<0
        if body.acrobatics.ledge_hanging:
            var texture:=sprite.sprite_frames.get_frame_texture(clip,sprite.frame)
            var anchor: Vector2=(GRIP_HAND_PIXEL-texture.get_size()*0.5)*visual_scale
            if sprite.flip_h: anchor.x=-anchor.x
            sprite.position=body.to_local(body.acrobatics.ledge_surface)-anchor
            return
    var horizontal_offset := 0.0
    if clip == "shoot":
        horizontal_offset = -SHOOT_ALIGNMENT_X if sprite.flip_h else SHOOT_ALIGNMENT_X
    sprite.position = visual_offset + Vector2(horizontal_offset, 0.0)

func set_manual_mode(enabled: bool) -> void:
    manual_mode = enabled
    if enabled:
        _show_manual_clip(true)
    else:
        last_state = -1
        update_for_state(body.current_state if body != null else Player2D.State.GROUND, true)
    preview_changed.emit()

func select_clip(step: int) -> void:
    var current_index := CLIP_ORDER.find(manual_clip)
    if current_index < 0:
        current_index = 0
    current_index = wrapi(current_index + step, 0, CLIP_ORDER.size())
    manual_clip = CLIP_ORDER[current_index]
    _show_manual_clip(true)
    preview_changed.emit()

func select_clip_by_name(clip: String) -> void:
    if clip not in CLIP_ORDER:
        return
    manual_clip = clip
    _show_manual_clip(true)
    preview_changed.emit()

func toggle_manual_playback() -> void:
    manual_paused = not manual_paused
    _show_manual_clip(false)
    preview_changed.emit()

func step_frame(step: int) -> void:
    if sprite == null:
        return
    manual_paused = true
    sprite.pause()
    var count := sprite.sprite_frames.get_frame_count(manual_clip)
    if count <= 0:
        return
    sprite.frame = wrapi(sprite.frame + step, 0, count)
    preview_changed.emit()

func adjust_speed(delta_value: float) -> void:
    speed_multiplier = clampf(speed_multiplier + delta_value, 0.20, 2.50)
    if sprite != null:
        sprite.speed_scale = speed_multiplier
    preview_changed.emit()


func adjust_vertical_offset(delta_value: float) -> void:
    visual_offset.y = clampf(visual_offset.y + delta_value, -90.0, 10.0)
    apply_visual_transform()
    preview_changed.emit()

func reset_alignment() -> void:
    visual_scale = HERO_VISUAL_SCALE
    visual_offset = Vector2(0.0, -37.0)
    speed_multiplier = 1.0
    apply_visual_transform()
    if sprite != null:
        sprite.speed_scale = speed_multiplier
    preview_changed.emit()

func apply_visual_transform() -> void:
    if sprite == null:
        return
    sprite.scale = Vector2(visual_scale, visual_scale)
    _apply_clip_alignment(str(sprite.animation))

func _on_frame_changed() -> void:
    if sprite!=null and sprite.sprite_frames!=null and sprite.sprite_frames.has_animation(sprite.animation):
        _apply_clip_alignment(str(sprite.animation))

func get_current_clip() -> String:
    if manual_mode:
        return manual_clip
    return str(STATE_TO_CLIP.get(body.current_state if body != null else Player2D.State.GROUND, "idle"))

func source_frame_count(clip: String) -> int:
    return int(source_counts.get(clip, 0))

func displayed_frame_count() -> int:
    if sprite == null:
        return 0
    return sprite.sprite_frames.get_frame_count(get_current_clip())

func status_text() -> String:
    if sprite == null:
        return "АНИМАЦИЯ НЕ ГОТОВА"
    var clip := get_current_clip()
    var count := sprite.sprite_frames.get_frame_count(clip)
    var source_count := source_frame_count(clip)
    var frame_number := mini(sprite.frame + 1, maxi(1, count))
    var source_label := "%d PNG" % source_count if source_count > 0 else "ЗАГЛУШКА ИЗ RUN"
    return "%s  ·  КАДР %d/%d  ·  %s  ·  СКОРОСТЬ %.2fx  ·  МАСШТАБ %.3f  ·  Y %.0f" % [
        clip.to_upper(), frame_number, count, source_label, speed_multiplier, visual_scale, visual_offset.y
    ]

func _show_manual_clip(restart: bool) -> void:
    if sprite == null:
        return
    if restart or sprite.animation != manual_clip:
        sprite.animation = manual_clip
        sprite.frame = 0
    sprite.speed_scale = speed_multiplier
    if manual_paused:
        sprite.pause()
    else:
        sprite.play(manual_clip)

func _load_sequence(folder: String) -> Array[Texture2D]:
    var textures: Array[Texture2D] = []
    var directory_path := "res://assets/hero/%s" % folder
    var directory := DirAccess.open(directory_path)
    if directory == null:
        return textures
    var names := PackedStringArray()
    directory.list_dir_begin()
    var file_name := directory.get_next()
    while file_name != "":
        if not directory.current_is_dir() and _is_canonical_frame_name(folder, file_name):
            names.append(file_name)
        file_name = directory.get_next()
    directory.list_dir_end()
    names.sort()
    for name in names:
        var path := "%s/%s" % [directory_path, name]
        var texture := load(path) as Texture2D
        if texture != null:
            textures.append(texture)
    return textures

func _is_canonical_frame_name(folder: String, file_name: String) -> bool:
    var expression := RegEx.new()
    expression.compile("^%s_[0-9]{2}\\.png$" % folder)
    return expression.search(file_name.to_lower()) != null

func _fallback_for_clip(clip: String, run_textures: Array[Texture2D]) -> Array[Texture2D]:
    var result: Array[Texture2D] = []
    if run_textures.is_empty():
        return result
    var indices: Array[int] = [0]
    match clip:
        "run", "flip", "attack_katana":
            indices = []
            for index in range(run_textures.size()):
                indices.append(index)
        "jump", "wall_jump":
            indices = [mini(2, run_textures.size() - 1)]
        "fall", "wall_slide":
            indices = [mini(4, run_textures.size() - 1)]
        "dash", "crouch", "slide_stop", "injured":
            indices = [mini(5, run_textures.size() - 1)]
        "shoot", "punch":
            indices = [mini(1, run_textures.size() - 1)]
        _:
            indices = [0]
    for index in indices:
        result.append(run_textures[clampi(index, 0, run_textures.size() - 1)])
    return result
