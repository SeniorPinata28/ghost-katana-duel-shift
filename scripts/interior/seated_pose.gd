extends Node2D
# Original character regions articulated at the hips/knees. No replacement PNG.
const IMAGE=preload("res://assets/hero/idle/idle_01.png")
func part(region: Rect2, origin: Vector2, angle: float, tint:=Color.WHITE) -> void:
    var piece:=Sprite2D.new()
    piece.texture=IMAGE
    piece.region_enabled=true
    piece.region_rect=region
    piece.centered=false
    piece.position=origin
    piece.rotation=angle
    piece.scale=Vector2(0.34,0.34)
    piece.modulate=tint
    add_child(piece)
func _ready() -> void:
    part(Rect2(108,154,24,38),Vector2(-10,-53),-1.3,Color(0.7,0.7,0.7))
    part(Rect2(107,190,24,33),Vector2(1,-49),0.1,Color(0.7,0.7,0.7))
    part(Rect2(102,222,43,24),Vector2(-5,-39),0,Color(0.7,0.7,0.7))
    part(Rect2(108,154,24,38),Vector2(-1,-53),-1.5)
    part(Rect2(107,190,24,33),Vector2(11,-52),0)
    part(Rect2(102,222,43,24),Vector2(5,-42),0)
    part(Rect2(94,11,100,146),Vector2(-18,-100),0)
