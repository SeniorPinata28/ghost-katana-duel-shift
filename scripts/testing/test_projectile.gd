extends LumInteractiveObject
var runtime: LumAbilityRuntime
var ttl:=6.0
func _ready() -> void:
 kind="projectile"
 super()
 collision_layer=0
 for child in get_children():
  if child is CollisionShape2D:
   var shape:=CircleShape2D.new()
   shape.radius=8
   child.shape=shape
   child.position=Vector2.ZERO
func _physics_process(delta: float) -> void:
 if not InputContextManager.gameplay_enabled(): return
 ttl-=delta
 if ttl<=0:
  queue_free()
  return
 velocity=Vector2(impulse_x,0)
 move_and_slide()
 for i in get_slide_collision_count():
  var body:=get_slide_collision(i).get_collider()
  if body is Player2D and not hits.has("reflect"):
   var previous_charges:=runtime.guard_charges
   body.take_hit(signf(impulse_x))
   if runtime.guard_charges==previous_charges: runtime.notify("ПОПАДАНИЕ СНАРЯДА")
   queue_free()
   return
 if hits.has("reflect"):
  for i in get_slide_collision_count():
   var target:=get_slide_collision(i).get_collider()
   if target!=null and not target is Player2D and target.has_method("take_damage"):
    target.take_damage(2,runtime.hero)
    runtime.notify("ОТРАЖЕНИЕ → попадание, −2 HP")
    queue_free()
    return
 if is_on_wall():
  for effect in runtime.effects:
   if is_instance_valid(effect) and effect.action=="barrier" and effect.global_position.distance_to(global_position+Vector2(0,-24))<90:
    effect.durability-=1
    if effect.durability<=0: effect.queue_free()
    runtime.notify("Барьер остановил снаряд")
  queue_free()
  return
 if not hits.has("reflect") and global_position.distance_to(runtime.hero.global_position+Vector2(0,-28))<25:
  var previous_charges:=runtime.guard_charges
  runtime.hero.take_hit(-1)
  if runtime.guard_charges==previous_charges: runtime.notify("Попадание учебного снаряда" if runtime.hero.developer_invulnerable else "Попадание снаряда")
  queue_free()


func lum_target_point() -> Vector2:
 return global_position

func _draw() -> void:
 var reflected:=hits.has("reflect")
 var color:=Color("79ffe6") if reflected else Color("ff6e9e")
 draw_circle(Vector2.ZERO,8,color)
 draw_circle(Vector2.ZERO,12,Color(color,0.2))
 draw_line(Vector2.ZERO,Vector2(-signf(impulse_x)*25,0),color,3)
