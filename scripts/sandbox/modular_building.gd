class_name SandboxModularBuilding
extends Node2D

@export var layout_id: String=""
var specification: Dictionary={}
var visuals: Node2D
var door_markers: Array[Marker2D]=[]

func configure(spec: Dictionary) -> void:
 specification=spec.duplicate(true)
 layout_id=str(spec.id)
 position=Vector2(float(spec.x),620)
 visuals=Node2D.new()
 visuals.name="EditableVisuals"
 visuals.z_index=-5
 add_child(visuals)
 var width: float=float(spec.get("width",440))
 var height: float=float(spec.get("height",280))
 var image:=Sprite2D.new()
 image.name="Facade"
 image.texture=load(str(spec.get("texture","res://assets/home.png.png"))) as Texture2D
 image.region_enabled=true
 var source: Array=spec.get("region",[0,600,1186,1047])
 image.region_rect=Rect2(float(source[0]),float(source[1]),float(source[2]),float(source[3]))
 image.scale=Vector2(width/float(source[2]),height/float(source[3]))
 image.position=Vector2(0,-height*0.5)
 image.modulate=Color.from_string(str(spec.get("tint","ffffff")),Color.WHITE)
 visuals.add_child(image)
 _platform("MainRoof",Vector2(0,-height),Vector2(width*0.70,16),true)
 # Small one-way ledges form an ordinary-jump route to every roof.
 var steps: int=ceili(height/75.0)
 for i in range(steps):
  var step_y: float=-height*float(i+1)/float(steps)
  var step_x: float=-width*0.5+float(i)*52.0
  _platform("RoofAccess_%02d" % i,Vector2(step_x,step_y),Vector2(105,12),true)
  _roof_sprite(Vector2(step_x,step_y+7),Vector2(105,15))
 _roof_sprite(Vector2(0,-height+8),Vector2(width*0.70,20))
 var title:=Label.new()
 title.name="BuildingName"
 title.text=str(spec.get("name",layout_id))
 title.position=Vector2(-width*0.5,-height-55)
 title.add_theme_font_size_override("font_size",18)
 visuals.add_child(title)
 var doors: Array=spec.get("doors",[])
 for i in doors.size():
  var entry: Dictionary=doors[i]
  var marker:=Marker2D.new()
  marker.name="Door_%02d" % i
  marker.position=Vector2(float(entry.get("x",0)),0)
  marker.set_meta("room_id",str(entry.get("room_id","tattoo")))
  add_child(marker)
  door_markers.append(marker)
  var plate:=Label.new()
  plate.text="E · "+str(entry.get("label","Войти"))
  plate.position=marker.position+Vector2(-70,-100)
  plate.add_theme_font_size_override("font_size",14)
  visuals.add_child(plate)

func _platform(label: String, point: Vector2, dimensions: Vector2, one_way: bool) -> void:
 var body:=StaticBody2D.new()
 body.name=label
 body.position=point+Vector2(0,dimensions.y*0.5)
 var collision:=CollisionShape2D.new()
 var shape:=RectangleShape2D.new()
 shape.size=dimensions
 collision.shape=shape
 collision.one_way_collision=one_way
 collision.one_way_collision_margin=6
 body.add_child(collision)
 add_child(body)

func _roof_sprite(point: Vector2, dimensions: Vector2) -> void:
 var image:=Sprite2D.new()
 image.texture=preload("res://assets/environment/modular_rooftops/roof_straight.png")
 image.region_enabled=true
 image.region_rect=Rect2(145,247,1690,267)
 image.scale=dimensions/Vector2(1690,267)
 image.position=point
 visuals.add_child(image)

func set_visual_active(value: bool) -> void:
 if visuals!=null: visuals.visible=value

func closest_door(hero_position: Vector2) -> String:
 for marker in door_markers:
  if marker.global_position.distance_to(hero_position)<68:
   return str(marker.get_meta("room_id",""))
 return ""
