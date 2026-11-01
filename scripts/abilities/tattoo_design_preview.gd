extends Control
var config: Dictionary={}
func _ready() -> void:
 custom_minimum_size=Vector2(700,130)
 mouse_filter=Control.MOUSE_FILTER_IGNORE
func _draw() -> void:
 var color:=Color("75e2dc")
 var font:=ThemeDB.fallback_font
 draw_circle(Vector2(70,25),14,Color("a3adbf"))
 draw_line(Vector2(70,40),Vector2(70,85),Color("a3adbf"),18)
 draw_line(Vector2(70,50),Vector2(40,78),Color("a3adbf"),8)
 draw_line(Vector2(70,50),Vector2(100,78),Color("a3adbf"),8)
 draw_line(Vector2(70,80),Vector2(50,115),Color("a3adbf"),9)
 draw_line(Vector2(70,80),Vector2(90,115),Color("a3adbf"),9)
 var zone:=str(config.get("zone","arm"))
 var marker: Vector2={"arm":Vector2(95,72),"shoulder":Vector2(83,48),"chest":Vector2(70,55),"back":Vector2(70,66),"legs":Vector2(85,102),"head":Vector2(70,25)}.get(zone,Vector2(95,72))
 draw_circle(marker,7,color)
 var center:=Vector2(200,65)
 match config.get("drawing","slash"):
  "slash":
   draw_line(center+Vector2(-25,-35),center+Vector2(25,35),color,5,true)
   draw_line(center+Vector2(-25,5),center+Vector2(10,-10),color,3,true)
  "ring":
   draw_arc(center,35,0,TAU,40,color,4,true)
   draw_line(center+Vector2(-45,0),center+Vector2(45,0),color,3,true)
  "rune":
   draw_polyline(PackedVector2Array([center+Vector2(-28,30),center+Vector2(0,-35),center+Vector2(28,30),center+Vector2(-28,0),center+Vector2(28,0)]),color,4,true)
 draw_string(font,Vector2(270,52),"Рисунок и зона сохраняются отдельно от механики.",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color.WHITE)
 draw_string(font,Vector2(270,80),"Маркер показывает выбранный канал на теле.",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("a3adbf"))
