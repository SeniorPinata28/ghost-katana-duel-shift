extends Node2D
## Cosmetic only. Movement/charge are committed by AbilityRuntime.
var from_point:=Vector2.ZERO
var to_point:=Vector2.ZERO
var hero: Player2D
var dash:=false
var left:=0.35
func _process(delta: float) -> void:
 left-=delta
 if left<=0: queue_free()
 else: queue_redraw()
func _draw() -> void:
 var end:=hero.global_position+Vector2(0,-34) if dash and is_instance_valid(hero) else to_point
 var color:=Color("ffce72") if dash else Color("8aeaff")
 color.a=clampf(left/0.35,0,1)
 var a:=to_local(from_point)
 var b:=to_local(end)
 draw_line(a,b,Color(color,0.18*color.a),20)
 draw_line(a,b,color,3)
 for t in [0.0,0.33,0.66,1.0]:
  var point:=a.lerp(b,t)
  draw_line(point+Vector2(-7,-14),point+Vector2(7,14),color,2)
