extends Node2D
## A texture sliced into real independent collision cells. Destroying a cell removes
## its image and collider, not an overlay in front of an indestructible facade.
const CELL=preload("res://scripts/sandbox/destructible_block.gd")
var cells: Array[Node2D]=[]
var dimensions:=Vector2(432,288)
var texture: Texture2D
var texture_region:=Rect2()
var cell_size:=24.0
var cell_health:=3
var tint:=Color.WHITE

func _ready() -> void:
 add_to_group("sandbox_demolition_grid")
 var columns:=ceili(dimensions.x/cell_size)
 var rows:=ceili(dimensions.y/cell_size)
 for row in rows:
  for column in columns:
   var start:=Vector2(column*cell_size,row*cell_size)
   var extent:=Vector2(minf(cell_size,dimensions.x-start.x),minf(cell_size,dimensions.y-start.y))
   var block:=CELL.new()
   block.name="Cell_%d_%d" % [column,row]
   block.tile_size=extent
   block.health=cell_health
   block.cell_texture=texture
   var uv_start:=start/dimensions
   var uv_size:=extent/dimensions
   block.source_region=Rect2(texture_region.position+uv_start*texture_region.size,uv_size*texture_region.size)
   block.position=start+extent*0.5
   add_child(block)
   block.sprite.modulate=tint
   cells.append(block)

func reset_grid() -> void:
 for cell in cells:
  cell.restore_cell()
  cell.sprite.modulate=tint

func damage_circle(point: Vector2, radius: float, damage: int, source: Node=null) -> int:
 var count:=0
 for cell in cells:
  if cell.broken: continue
  # Closest point on each cell, not only its centre, handles small explosions.
  var local:=cell.to_local(point)
  var half:Vector2=cell.tile_size*0.5
  var nearest:=Vector2(clampf(local.x,-half.x,half.x),clampf(local.y,-half.y,half.y))
  if local.distance_to(nearest)<=radius:
   cell.take_damage(damage,source)
   count+=1
 return count

func intact_count() -> int:
 var count:=0
 for cell in cells:
  if not cell.broken: count+=1
 return count
