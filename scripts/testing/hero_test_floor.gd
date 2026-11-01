extends Node2D
const OBJECT=preload("res://scripts/abilities/lum_object.gd")
var runtime: LumAbilityRuntime
var active_area:=false
var obstacles:=false
var roof: StaticBody2D
var objects: Array=[]
func _ready() -> void:
 var marker:=Marker2D.new()
 marker.name="EntrySpawn"
 marker.position=Vector2(180,474)
 add_child(marker)
 solid(Vector2(490,490),Vector2(980,32))
 solid(Vector2(8,260),Vector2(16,460))
 solid(Vector2(973,260),Vector2(16,460))
 roof=solid(Vector2(480,395),Vector2(100,70))
 roof.get_child(0).disabled=true
 reset_targets()
func solid(point: Vector2,size_value: Vector2) -> StaticBody2D:
 var body:=StaticBody2D.new()
 body.position=point
 var collision:=CollisionShape2D.new()
 var shape:=RectangleShape2D.new()
 shape.size=size_value
 collision.shape=shape
 body.add_child(collision)
 add_child(body)
 return body
func reset_targets() -> void:
 for object in objects:
  if is_instance_valid(object):
   remove_child(object)
   object.queue_free()
 objects.clear()
 for spec in [["crate",650],["target",760],["device",860],["projectile",910]]:
  var object:=OBJECT.new()
  object.kind=spec[0]
  object.position=Vector2(spec[1],474)
  add_child(object)
  objects.append(object)
 var gate:=preload("res://scripts/sandbox/sandbox_gate.gd").new()
 gate.device=objects[2]
 gate.cargo=objects[0]
 gate.plate_position=to_global(Vector2(900,474))
 gate.position=Vector2(945,474)
 add_child(gate)
 objects.append(gate)
 queue_redraw()
func toggle_obstacles() -> void:
 obstacles=not obstacles
 roof.get_child(0).set_deferred("disabled",not obstacles)
 queue_redraw()
func interaction_at(_hero: Player2D) -> String: return ""
func _draw() -> void:
 draw_rect(Rect2(0,-1500,981,1990),Color("101b2a"))
 draw_rect(Rect2(0,474,981,16),Color("48677c"))
 for x in range(30,980,50): draw_line(Vector2(x,474),Vector2(x,482),Color("b7dce7"),1)
 var font:=ThemeDB.fallback_font

 if obstacles:
  draw_rect(Rect2(430,360,100,70),Color("826486"))
  draw_string(font,Vector2(390,340),"ПРИСЕД",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHITE)
 draw_line(Vector2(250,435),Vector2(280,435),Color("cfac7c"),7)
 draw_line(Vector2(253,438),Vector2(253,474),Color("cfac7c"),5)
 draw_line(Vector2(278,438),Vector2(278,474),Color("cfac7c"),5)

