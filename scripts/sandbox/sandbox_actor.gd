extends LumInteractiveObject

var hero: Player2D
var runtime: LumAbilityRuntime
var airborne:=false
var patrol_direction:=1.0
var patrol_radius:=100.0
var shooting_left:=2.0
var sprite: Sprite2D
var spawn_point:=Vector2.ZERO
var slow_beam: Node2D

func _ready() -> void:
 kind="guard"
 super()
 health=8
 spawn_point=global_position
 sprite=Sprite2D.new()
 sprite.texture=load("res://assets/enemies/aurora/drone_idle.png" if airborne else "res://assets/enemies/aurora/shooter_idle.png") as Texture2D
 sprite.region_enabled=true
 sprite.region_rect=Rect2(33,35,1360,898) if airborne else Rect2(114,68,205,188)
 sprite.scale=Vector2.ONE*(80.0/1360.0 if airborne else 90.0/188.0)
 sprite.position=Vector2(0,-32)
 add_child(sprite)
 if airborne:
  slow_beam=preload("res://scripts/world/drone_slow_beam.gd").new()
  slow_beam.position=Vector2(0,-25)
  slow_beam.hero=hero
  add_child(slow_beam)

func _physics_process(delta: float) -> void:
 if hero==null or not hero.developer_test_mode or not InputContextManager.gameplay_enabled(): return
 jam_left=maxf(0,jam_left-delta)
 if slow_beam!=null: slow_beam.enabled=health>0 and snare_left<=0 and jam_left<=0
 if jam_left>0:
  velocity=Vector2.ZERO
  queue_redraw()
  return
 if health<=0:
  sprite.modulate=Color(0.4,0.4,0.4,0.7)
  velocity=Vector2.ZERO
  return
 snare_left=maxf(0,snare_left-delta)
 if absf(global_position.x-spawn_point.x)>patrol_radius:
  patrol_direction=-1.0 if global_position.x>spawn_point.x else 1.0
 velocity.x=(patrol_direction*45.0+impulse_x) if snare_left<=0 else 0.0
 if airborne:
  velocity.y=0
 else: velocity.y=minf(700,velocity.y+1500*delta)
 move_and_slide()
 if is_on_wall(): patrol_direction*=-1
 impulse_x=move_toward(impulse_x,0,260*delta)
 sprite.flip_h=patrol_direction<0
 shooting_left-=delta
 if not airborne and shooting_left<=0 and global_position.distance_to(hero.global_position)<650 and snare_left<=0:
  shooting_left=2.2
  var projectile:=preload("res://scripts/testing/test_projectile.gd").new()
  projectile.runtime=runtime
  projectile.add_to_group("sandbox_projectiles")
  get_parent().add_child(projectile)
  projectile.global_position=global_position+Vector2(0,-28)
  projectile.impulse_x=signf(hero.global_position.x-global_position.x)*220
 if global_position.y>750:
  global_position=spawn_point
  velocity=Vector2.ZERO
 queue_redraw()

func lum_capabilities() -> Array:
 var result:=super.lum_capabilities()
 if airborne: result.append_array(["device","jam","toggle","repair"])
 return result

func lum_apply(operation: String, data: Dictionary, source: Player2D, direction: float) -> bool:
 if airborne and operation in ["jam","toggle","repair"]:
  if operation=="repair":
   if health>=8: return false
   health=8
   show_result("ДРОН ПОЧИНЕН")
  else:
   jam_left=float(data.seconds)
   show_result("ЛУЧ ОТКЛЮЧЁН")
  return true
 return super.lum_apply(operation,data,source,direction)

func _draw() -> void:
 draw_rect(Rect2(-23,-78,46,5),Color("413949"))
 draw_rect(Rect2(-23,-78,46*float(health)/8.0,5),Color("f5ad6d"))
 if jam_left>0: draw_string(ThemeDB.fallback_font,Vector2(-48,-90),"ЛУЧ ОТКЛЮЧЁН",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("78edb7"))
 if feedback_left>0: draw_string(ThemeDB.fallback_font,Vector2(-48,-105),feedback_text,HORIZONTAL_ALIGNMENT_LEFT,-1,13,feedback_color)
 if snare_left>0: draw_arc(Vector2(0,-30),40,0,TAU,24,Color("bd91ff"),2)
