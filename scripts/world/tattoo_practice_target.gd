extends StaticBody2D

var confirmed := false

func _ready() -> void:
    confirmed=bool(SaveManager.get_value("first_cut_mastered",false))
    add_to_group("damageable")
    var collider := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = Vector2(36, 64)
    collider.shape = shape
    collider.position = Vector2(0, -32)
    add_child(collider)
    queue_redraw()

func take_damage(_amount: int, _source: Node = null) -> void:
    # Ordinary hits cannot certify the spatial tattoo.
    queue_redraw()

func receive_spatial_cut(_amount: int, _source: Node = null) -> void:
    if bool(SaveManager.get_value("first_cut_mastered",false)):
        return
    confirmed = true
    SaveManager.set_value("first_cut_mastered", true)
    NarrativeStateManager.set_beat("first_cut_mastered")
    SaveManager.save_game()
    queue_redraw()

func _draw() -> void:
    var color := Color("7cffbd") if confirmed else Color("b9fbff")
    draw_circle(Vector2(0,-74),5,Color("ff567c"))
    draw_rect(Rect2(-18, -64, 36, 64), Color("152438"))
    draw_rect(Rect2(-18, -64, 36, 64), color, false, 2)
    draw_line(Vector2(-12, -46), Vector2(12, -22), color, 3)
    draw_string(ThemeDB.fallback_font, Vector2(-48, -76), "ГОТОВО" if confirmed else "МИШЕНЬ", HORIZONTAL_ALIGNMENT_CENTER, 96, 11, color)

func _process(_delta: float) -> void:
    var saved:=bool(SaveManager.get_value("first_cut_mastered",false))
    if saved!=confirmed: confirmed=saved; queue_redraw()
