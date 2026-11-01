extends Control

var texture := preload("res://assets/hero/idle/idle_01.png")
func _ready() -> void:
    custom_minimum_size=Vector2(170,135)
    mouse_filter=Control.MOUSE_FILTER_IGNORE
func _process(_delta: float) -> void: queue_redraw()
func _draw() -> void:
    draw_rect(Rect2(0,0,170,130),Color("111d2a"))
    draw_texture_rect_region(texture,Rect2(20,8,112,112),Rect2(142,123,24,24))
    var owned := TattooManager.owned_tattoos()
    if not owned.is_empty():
        var selected := TattooManager.selected_ability()
        var palette := {"katana":Color("ff507f"),"dash":Color("ffce72"),"neon_wave":Color("45f5e5"),"spatial_cut":Color("62cdd5"),"berserk":Color("ff4778"),"clones":Color("cb79ff"),"portals":Color("8f74ff"),"gravity":Color("ba79ff"),"thunder":Color("8cecff"),"vortex":Color("65cad2")}
        var color: Color=palette.get(selected,Color("65cad2"))
        draw_polyline(PackedVector2Array([Vector2(57,33),Vector2(82,56),Vector2(73,67),Vector2(94,90)]),Color("152738"),9,true)
        draw_polyline(PackedVector2Array([Vector2(57,33),Vector2(82,56),Vector2(73,67),Vector2(94,90)]),color,5,true)
        draw_circle(Vector2(132,22),14,Color(color,0.25))
        draw_arc(Vector2(132,22),14,0,TAU,24,color,2,true)
        draw_string(ThemeDB.fallback_font,Vector2(123,26),str(owned.size()),HORIZONTAL_ALIGNMENT_CENTER,18,12,color)
        draw_string(ThemeDB.fallback_font,Vector2(7,128),"НАНЕСЕНО · %02d" % owned.size(),HORIZONTAL_ALIGNMENT_LEFT,160,11,Color("e9efff"))
    else:
        draw_string(ThemeDB.fallback_font,Vector2(8,128),"РУКА · БЕЗ РИСУНКА",HORIZONTAL_ALIGNMENT_LEFT,160,11,Color("e9efff"))
