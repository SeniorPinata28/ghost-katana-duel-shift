class_name CombatImpactVFX
extends Node2D

enum Kind { MISS, HIT, REFLECT }

var kind: Kind = Kind.HIT
var age := 0.0
var lifetime := 0.22
var facing := 1.0

func setup(effect_kind: Kind, direction: float) -> void:
    kind = effect_kind
    facing = direction
    lifetime = 0.14 if kind == Kind.MISS else 0.22

func _ready() -> void:
    z_index = 40
    process_mode = Node.PROCESS_MODE_ALWAYS
    _play_sound()
    queue_redraw()

func _process(delta: float) -> void:
    age += delta
    if age >= lifetime:
        queue_free()
        return
    queue_redraw()

func _draw() -> void:
    var progress := clampf(age / lifetime, 0.0, 1.0)
    var fade := 1.0 - progress
    if kind == Kind.MISS:
        var miss_color := Color(0.55, 0.72, 0.90, fade * 0.55)
        draw_arc(Vector2.ZERO, 34.0 + progress * 12.0, -0.75, 0.75, 12, miss_color, 3.0)
        return
    var color := Color("ff2bd6") if kind == Kind.HIT else Color("00e5ff")
    color.a = fade
    var radius := lerpf(8.0, 34.0, progress)
    draw_circle(Vector2.ZERO, lerpf(13.0, 2.0, progress), Color(color, fade * 0.72))
    for index in range(8):
        var angle := float(index) * TAU / 8.0 + (0.18 if kind == Kind.REFLECT else 0.0)
        var start := Vector2.from_angle(angle) * radius * 0.35
        var finish := Vector2.from_angle(angle) * radius
        draw_line(start, finish, color, 3.0 if index % 2 == 0 else 2.0)
    draw_arc(Vector2.ZERO, radius * 0.65, 0.0, TAU, 18, color, 2.0)

func _play_sound() -> void:
    if DisplayServer.get_name() == "headless":
        return
    var player := AudioStreamPlayer.new()
    player.stream = _make_sound(kind)
    player.volume_db = -8.0 if kind == Kind.MISS else -4.0
    add_child(player)
    player.play()

func _exit_tree() -> void:
    for child in get_children():
        if child is AudioStreamPlayer:
            child.stop()
            child.stream = null

func _make_sound(effect_kind: Kind) -> AudioStreamWAV:
    var sample_rate := 22050
    var duration := 0.10 if effect_kind == Kind.MISS else 0.13
    var frame_count := int(float(sample_rate) * duration)
    var frequency := 180.0
    if effect_kind == Kind.HIT:
        frequency = 92.0
    elif effect_kind == Kind.REFLECT:
        frequency = 920.0
    var bytes := PackedByteArray()
    bytes.resize(frame_count * 2)
    for frame in range(frame_count):
        var t := float(frame) / float(sample_rate)
        var envelope := pow(1.0 - float(frame) / float(frame_count), 2.2)
        var wave := sin(TAU * frequency * t)
        if effect_kind == Kind.HIT:
            wave = wave * 0.72 + sin(TAU * 47.0 * t) * 0.28
        elif effect_kind == Kind.REFLECT:
            wave = wave * 0.65 + sin(TAU * 1380.0 * t) * 0.35
        else:
            wave *= 0.38
        var sample := clampi(int(wave * envelope * 22000.0), -32768, 32767)
        bytes[frame * 2] = sample & 0xff
        bytes[frame * 2 + 1] = (sample >> 8) & 0xff
    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = sample_rate
    stream.stereo = false
    stream.data = bytes
    return stream
