extends Node2D
var age:=0.0
func _process(delta: float) -> void:
    age+=delta
    queue_redraw()
func _draw() -> void:
    draw_circle(Vector2(0,0),16,Color("db755b"))
    draw_ellipse_fallback()
    for i in 3:
        draw_arc(Vector2(i*9-9,-18-fmod(age*12,15)),5,-1.5,1.4,8,Color(0.9,0.95,1,0.45),1)
func draw_ellipse_fallback() -> void:
    draw_rect(Rect2(-18,-7,36,8),Color("e8d6ad"))
    draw_line(Vector2(-12,-4),Vector2(10,-4),Color("dfbd65"),3)
    draw_line(Vector2(3,-13),Vector2(24,-23),Color("edb078"),2)
