extends StaticBody2D
## One destructible collision cell. Texture regions preserve the supplied city artwork.
@export var health := 3.0
@export var tile_size := Vector2(48,48)
var broken := false
var debris_left := 0.0
var collider: CollisionShape2D
var sprite: Sprite2D
var cell_texture: Texture2D
var source_region := Rect2()
var original_health := 3

func _ready() -> void:
 original_health=health
 add_to_group("damageable")
 add_to_group("lum_interactable")
 add_to_group("sandbox_destructible")
 collision_layer=1
 collision_mask=0
 collider=CollisionShape2D.new()
 var shape:=RectangleShape2D.new()
 shape.size=tile_size
 collider.shape=shape
 add_child(collider)
 sprite=Sprite2D.new()
 sprite.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
 sprite.texture=cell_texture if cell_texture!=null else preload("res://assets/environment/tile_blocks/breakable_block.png")
 sprite.region_enabled=true
 sprite.region_rect=source_region if source_region.has_area() else Rect2(188,224,876,790)
 sprite.scale=tile_size/sprite.region_rect.size
 set_process(false)
 add_child(sprite)

func lum_capabilities() -> Array:
 return ["damage","destructible"] if not broken else []

func lum_apply(operation: String, data: Dictionary, source: Player2D, _direction: float) -> bool:
 if operation!="cut" or broken: return false
 take_damage(int(data.get("damage",1)),source)
 return true

func take_damage(amount: float, _source: Node=null) -> void:
 if broken: return
 health=maxf(0,health-amount)
 if health<=0:
  broken=true
  collision_layer=0
  collider.set_deferred("disabled",true)
  sprite.hide()
  debris_left=0.35
  set_process(true)
  remove_from_group("damageable")
 else: sprite.modulate=Color(1,0.65,0.65)
 queue_redraw()

func _process(delta: float) -> void:
 if debris_left>0:
  debris_left=maxf(0,debris_left-delta)
  queue_redraw()
  if debris_left<=0: set_process(false)

func _draw() -> void:
 if debris_left<=0: return
 for i in range(5):
  var offset:=Vector2((i-2)*10, -20+float(i%2)*12)*(1.35-debris_left)
  draw_rect(Rect2(offset,Vector2(5,5)),Color(0.9,0.55,0.65,debris_left/0.35))

func restore_cell() -> void:
 broken=false
 health=original_health
 collision_layer=1
 collider.set_deferred("disabled",false)
 sprite.show()
 sprite.modulate=Color.WHITE
 debris_left=0
 if not is_in_group("damageable"): add_to_group("damageable")
 queue_redraw()
