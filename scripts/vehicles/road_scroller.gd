extends Node2D

## Assign this script to the RoadTexture node (Node2D).
## RoadTexture must contain a Sprite2D child named Road16Lanes30Deg.

@export var road_sprite_path: NodePath = NodePath("Road16Lanes30Deg")
@export var vehicle_path: NodePath = NodePath("../PlayerVehicle")
@export var speed_multiplier: float = 1.0
@export var repeat_width: float = 0.0

var _vehicle: Node
var _road_a: Sprite2D
var _road_b: Sprite2D
var _road_width: float = 0.0
var _start_x: float = 0.0


func _ready() -> void:
	_vehicle = get_node_or_null(vehicle_path)
	_road_a = get_node_or_null(road_sprite_path) as Sprite2D

	if _road_a == null:
		push_error("RoadScroller: Road16Lanes30Deg was not found.")
		set_process(false)
		return

	if _road_a.texture == null:
		push_error("RoadScroller: Road16Lanes30Deg has no texture.")
		set_process(false)
		return

	_start_x = _road_a.position.x

	if repeat_width > 0.0:
		_road_width = repeat_width
	else:
		_road_width = float(_road_a.texture.get_width()) * abs(_road_a.scale.x)

	if _road_width <= 0.0:
		push_error("RoadScroller: repeat width must be greater than zero.")
		set_process(false)
		return

	_road_b = Sprite2D.new()
	_road_b.name = "RoadCopy"
	_road_b.texture = _road_a.texture
	_road_b.centered = _road_a.centered
	_road_b.offset = _road_a.offset
	_road_b.scale = _road_a.scale
	_road_b.rotation = _road_a.rotation
	_road_b.skew = _road_a.skew
	_road_b.flip_h = _road_a.flip_h
	_road_b.flip_v = _road_a.flip_v
	_road_b.modulate = _road_a.modulate
	_road_b.z_index = _road_a.z_index
	_road_b.position = _road_a.position + Vector2(_road_width, 0.0)
	add_child(_road_b)


func _process(delta: float) -> void:
	var vehicle_speed: float = 0.0

	if is_instance_valid(_vehicle):
		var speed_value: Variant = _vehicle.get("longitudinal_speed")
		if speed_value != null:
			vehicle_speed = float(speed_value)

	var movement: float = -vehicle_speed * speed_multiplier * delta
	_move_and_wrap(_road_a, movement)
	_move_and_wrap(_road_b, movement)


func _move_and_wrap(road: Sprite2D, movement: float) -> void:
	road.position.x += movement

	while road.position.x < _start_x - _road_width:
		road.position.x += _road_width * 2.0

	while road.position.x > _start_x + _road_width:
		road.position.x -= _road_width * 2.0
