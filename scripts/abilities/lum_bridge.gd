extends Node2D

const WIDTH:=190.0
const THICKNESS:=12.0
const LIFETIME:=4.0
const COST:=20.0
const FORWARD:=130.0
const BELOW_FEET:=20.0
var action:="bridge"
var delay_left:=0.0
var hero: Player2D
var age:=0.0
var body: StaticBody2D

static func placement(player: Player2D, previous: Node=null) -> Dictionary:
 var center:=player.global_position+Vector2(player.movement.facing*FORWARD,BELOW_FEET+THICKNESS*0.5)
 var shape:=RectangleShape2D.new()
 shape.size=Vector2(WIDTH,THICKNESS)
 var query:=PhysicsShapeQueryParameters2D.new()
 query.shape=shape
 query.transform=Transform2D(0,center)
 query.collision_mask=1
 query.collide_with_bodies=true
 query.collide_with_areas=false
 var excluded: Array[RID]=[player.get_rid()]
 if is_instance_valid(previous) and is_instance_valid(previous.body): excluded.append(previous.body.get_rid())
 query.exclude=excluded
 if not player.get_world_2d().direct_space_state.intersect_shape(query,1).is_empty():
  return {"ok":false,"reason":"Мосту нужно свободное место: прыгните или отойдите от стены; заряд сохранён"}
 return {"ok":true,"center":center}

func _ready() -> void:
 name="LumBridge"
 body=StaticBody2D.new()
 body.name="OneWaySupport"
 body.collision_layer=1
 body.collision_mask=1
 var collision:=CollisionShape2D.new()
 collision.name="CollisionShape2D"
 var shape:=RectangleShape2D.new()
 shape.size=Vector2(WIDTH,THICKNESS)
 collision.shape=shape
 collision.one_way_collision=true
 collision.one_way_collision_margin=5
 body.add_child(collision)
 add_child(body)
 var visual:=Sprite2D.new()
 visual.texture=preload("res://assets/environment/modular_rooftops/roof_straight.png")
 visual.region_enabled=true
 visual.region_rect=Rect2(145,247,1690,267)
 visual.scale=Vector2(WIDTH/1690.0,THICKNESS/267.0)
 visual.modulate=Color("8cfff3")
 add_child(visual)
 z_index=3

func _physics_process(delta: float) -> void:
 age+=delta
 if not is_instance_valid(hero) or hero.dead or age>=LIFETIME:
  queue_free()
  return
 modulate.a=clampf((LIFETIME-age)/0.7,0,1) if age>LIFETIME-0.7 else 1.0
 queue_redraw()

func _draw() -> void:
 var reveal:=clampf(age/0.12,0,1)
 var half:=WIDTH*0.5*reveal
 draw_line(Vector2(-half,-THICKNESS*0.5),Vector2(half,-THICKNESS*0.5),Color("b4fff3"),3)
