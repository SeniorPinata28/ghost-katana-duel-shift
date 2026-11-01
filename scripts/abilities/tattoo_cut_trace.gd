extends Node2D
var points := PackedVector2Array()
var age := 0.0
func _process(delta: float) -> void:
    age += delta
    if age >= 0.28: queue_free()
    queue_redraw()
func _draw() -> void:
    var local := PackedVector2Array()
    for point in points: local.append(to_local(point))
    var alpha := clampf(1.0-age/0.28,0.0,1.0)
    if local.size()>1:
        draw_polyline(local,Color(0.65,0.2,1.0,alpha*0.5),12.0,true)
        draw_polyline(local,Color(0.78,1.0,1.0,alpha),3.0,true)
