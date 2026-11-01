extends Node2D

signal building_enter_requested(room_id: String)
signal zone_changed(index: int)

const LAYOUT_PATH="res://resources/sandbox/city_layout.json"
var city: Node2D
var hero: Player2D
var zones: Array[Dictionary]=[]
var buildings: Array[Node2D]=[]
var active_zone:=-1
var culling_left:=0.0
var initialized:=false
var demolition_grids:Array[Node2D]=[]
var door_cooldown:=0.0

func setup(level: Node2D, player: Player2D) -> void:
 if initialized: return
 initialized=true
 city=level
 hero=player
 var layout: Variant=JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
 if not layout is Dictionary:
  push_error("Sandbox city layout is invalid")
  return
 for zone in layout.zones: zones.append(zone)
 var indexed: Dictionary={}
 for spec in layout.buildings: indexed[str(spec.id)]=spec
 for candidate in get_children():
  if candidate is SandboxModularBuilding and indexed.has(candidate.layout_id):
   candidate.configure(indexed[candidate.layout_id])
   buildings.append(candidate)
 _build_ground(float(layout.ground_start),float(layout.ground_end))
 _build_destructible_sector()
 for index in range(6):
  var prop:=preload("res://scripts/world/world_prop.gd").new()
  prop.name="StreetProp_%d" % index
  prop.material_id="metal" if index%2 else "wood"
  prop.position=Vector2(5350+index*1100,600)
  add_child(prop)
 for i in zones.size():
  var marker:=Marker2D.new()
  marker.name="ZoneSpawn_%02d" % i
  marker.position=Vector2(float(zones[i].spawn_x),620)
  add_child(marker)
 set_process(true)
 queue_redraw()

func _process(delta: float) -> void:
 if hero==null: return
 door_cooldown=maxf(0,door_cooldown-delta)
 culling_left-=delta
 if culling_left<=0:
  culling_left=0.2
  for building in buildings:
   building.set_visual_active(absf(building.global_position.x-hero.global_position.x)<2300 and not building.has_meta("demolition_replaced"))
  for grid in demolition_grids:
   grid.visible=absf(grid.global_position.x-hero.global_position.x)<2300
 var current:=-1
 for i in zones.size():
  if hero.global_position.x>=float(zones[i].left) and hero.global_position.x<float(zones[i].right): current=i
 if current!=active_zone: activate_zone(current)
 if current>=0 and door_cooldown<=0 and InputContextManager.gameplay_enabled() and Input.is_action_just_pressed("interact"):
  request_nearest_door()

func request_nearest_door() -> bool:
 if hero==null or door_cooldown>0: return false
 for building in buildings:
  if absf(building.global_position.x-hero.global_position.x)>600: continue
  var destination: String=building.closest_door(hero.global_position)
  if not destination.is_empty():
   if not InputContextManager.consume_interaction(): return false
   door_cooldown=0.25
   building_enter_requested.emit(destination)
   return true
 return false

func activate_zone(index: int) -> void:
 active_zone=index if index>=0 and index<zones.size() else -1
 zone_changed.emit(active_zone)

func get_zone_spawn(index: int) -> Vector2:
 if zones.is_empty(): return Vector2(5500,620)
 var zone: Dictionary=zones[clampi(index,0,zones.size()-1)]
 return to_global(Vector2(float(zone.spawn_x),620))

func _build_ground(start: float, finish: float) -> void:
 var body:=StaticBody2D.new()
 body.name="ContinuousStreet"
 body.position=Vector2((start+finish)*0.5,670)
 var shape:=RectangleShape2D.new()
 shape.size=Vector2(finish-start,100)
 var collider:=CollisionShape2D.new()
 collider.name="CollisionShape2D"
 collider.shape=shape
 body.add_child(collider)
 add_child(body)
 var end:=StaticBody2D.new()
 end.name="SandboxBoundary"
 end.position=Vector2(finish+16,0)
 var wall:=CollisionShape2D.new()
 var wall_shape:=RectangleShape2D.new()
 wall_shape.size=Vector2(32,4000)
 wall.shape=wall_shape
 end.add_child(wall)
 add_child(end)

func _draw() -> void:
 if not initialized: return
 draw_rect(Rect2(4900,620,13300,100),Color("192736"))
 draw_line(Vector2(4900,620),Vector2(18200,620),Color("45b8c8"),3)
 var font:=ThemeDB.fallback_font
 for zone in zones:
  var left: float=float(zone.left)
  draw_line(Vector2(left,150),Vector2(left,620),Color(0.2,0.8,0.8,0.30),2)
  draw_string(font,Vector2(left+20,125),str(zone.name),HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color(0.61,0.92,0.88,0.72))

func _build_destructible_sector() -> void:
 # Four existing facades are replaced entirely. No intact facade/roof remains behind holes.
 for building in buildings:
  if building.global_position.x<11800 or building.global_position.x>15300: continue
  if demolition_grids.size()>=4: break
  var spec:Dictionary=building.specification
  var width:float=float(spec.get("width",440))
  var height:float=float(spec.get("height",280))
  building.set_meta("demolition_replaced",true)
  building.visuals.hide()
  for child in building.get_children():
   if child is StaticBody2D:
    child.collision_layer=0
    for shape in child.get_children():
     if shape is CollisionShape2D: shape.set_deferred("disabled",true)
  var region:Array=spec.get("region",[0,600,1186,1047])
  var grid:=preload("res://scripts/sandbox/destructible_grid.gd").new()
  grid.name="Facade_"+str(spec.get("id",demolition_grids.size()))
  grid.texture=load(str(spec.get("texture","res://assets/home.png.png"))) as Texture2D
  grid.texture_region=Rect2(float(region[0]),float(region[1]),float(region[2]),float(region[3]))
  grid.dimensions=Vector2(width,height)
  grid.tint=Color.from_string(str(spec.get("tint","ffffff")),Color.WHITE)
  grid.position=building.position+Vector2(-width*0.5,-height)
  add_child(grid)
  demolition_grids.append(grid)
  var label:=Label.new()
  label.text=""
  label.position=building.position+Vector2(-width*0.5,-height-40)
  label.add_theme_font_size_override("font_size",14)
  add_child(label)
 # Elevated decks can be shot through from below or broken to drop safely onto street.
 for point in [Vector2(12480,410),Vector2(14650,390)]:
  var deck:=preload("res://scripts/sandbox/destructible_grid.gd").new()
  deck.name="Deck_%d" % int(point.x)
  deck.texture=preload("res://assets/environment/modular_rooftops/roof_straight.png")
  deck.texture_region=Rect2(145,247,1690,267)
  deck.dimensions=Vector2(576,48)
  deck.position=point
  add_child(deck)
  demolition_grids.append(deck)

func reset_destructible_sector() -> void:
 for grid in demolition_grids:
  if is_instance_valid(grid): grid.reset_grid()
