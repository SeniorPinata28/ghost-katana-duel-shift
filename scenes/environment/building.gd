extends StaticBody2D

@export var floor_texture: Texture2D

func _ready() -> void:
	var sprite := Sprite2D.new()
	sprite.texture = floor_texture
	sprite.centered = true
	add_child(sprite)