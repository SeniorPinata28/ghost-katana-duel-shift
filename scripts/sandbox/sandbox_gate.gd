extends LumInteractiveObject
var device: LumInteractiveObject
var cargo: LumInteractiveObject
var plate_position:=Vector2.ZERO
var open:=false
func _ready() -> void:
 kind="gate"
 super()
func _process(_delta: float) -> void:
 var on_plate: bool=is_instance_valid(cargo) and absf(cargo.global_position.x-plate_position.x)<60 and absf(cargo.global_position.y-plate_position.y)<20
 open=(is_instance_valid(device) and device.active and device.jam_left<=0) or on_plate
 collision_layer=0 if open else 1
 queue_redraw()
func _draw() -> void:
 draw_rect(Rect2(-12,-180,24,180),Color(0.3,0.9,0.7,0.25) if open else Color("725a9e"))
 draw_string(ThemeDB.fallback_font,Vector2(-70,-195),"ПРОХОД ОТКРЫТ" if open else "УЗЕЛ ИЛИ ГРУЗ НА ПЛИТЕ",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)
 var p:=to_local(plate_position)
 draw_rect(Rect2(p+Vector2(-55,-5),Vector2(110,5)),Color("ddac53"))
