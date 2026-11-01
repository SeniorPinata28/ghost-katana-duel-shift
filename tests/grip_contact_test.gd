extends Node
var hero: Player2D
var checks: Array=[]
class FixtureRuntime:
 extends Node
 var selected:=-1
func frames(n: int) -> void:
 for i in n:
  await get_tree().physics_frame
  await get_tree().process_frame
func check(value: bool, label: String) -> void:
 checks.append({"pass":value,"check":label})
 print(("PASS " if value else "FAIL ")+label)
func block(at: Vector2, size: Vector2) -> StaticBody2D:
 var body:=StaticBody2D.new()
 body.position=at
 var collider:=CollisionShape2D.new()
 var shape:=RectangleShape2D.new()
 shape.size=size
 collider.shape=shape
 body.add_child(collider)
 add_child(body)
 return body
func hand_position() -> Vector2:
 var texture:=hero.sprite.sprite_frames.get_frame_texture("wall_slide",hero.sprite.frame)
 var anchor: Vector2=Vector2(80,10)-texture.get_size()*0.5
 if hero.sprite.flip_h: anchor.x=-anchor.x
 return hero.sprite.to_global(anchor)
func place(point: Vector2, facing: float) -> void:
 hero.animation_preview_locked=true
 hero.acrobatics.release_ledge()
 hero.acrobatics.ledge_release_left=0
 hero.global_position=point
 hero.movement.facing=facing
 hero.velocity=Vector2(0,20)
func _ready() -> void:
 if not InputMap.has_action("spatial_cut"): InputMap.add_action("spatial_cut")
 InputContextManager.set_context(InputContextManager.Context.GAMEPLAY)
 hero=preload("res://scenes/actors/Player.tscn").instantiate()
 add_child(hero)
 var runtime:=FixtureRuntime.new()
 add_child(runtime)
 hero.set_meta("lum_runtime",runtime)
 hero.animation_preview_locked=true
 var right=block(Vector2(400,350),Vector2(200,300))
 var left=block(Vector2(600,350),Vector2(200,300))
 await frames(3)
 place(Vector2(280,260),1)
 hero.acrobatics._try_grab_ledge()
 hero.current_state=Player2D.State.WALL_SLIDE
 hero._update_visual()
 check(hero.acrobatics.ledge_hanging,"Right wall actual horizontal normal and same-body top grab")
 check(hero.sprite.flip_h,"Right wall uses source gripping-hand side rather than nose direction")
 check(hand_position().distance_to(Vector2(300,200))<0.02,"Right gripping hand is on exact wall corner")
 hero.animation_preview_locked=false
 Input.action_press("move_left")
 await frames(10)
 check(hero.acrobatics.ledge_hanging and hero.movement.facing==1,"Away input cannot rotate right hang")
 check(hero.sprite.frame==0 and not hero.sprite.is_playing(),"Hang holds real grip frame; release poses do not loop")
 check(hand_position().distance_to(Vector2(300,200))<0.02,"Hand stays anchored during away input")
 Input.action_release("move_left")
 Input.action_press("move_down")
 await frames(2)
 check(not hero.acrobatics.ledge_hanging,"Down releases ledge immediately")
 await frames(5)
 check(not hero.acrobatics.ledge_hanging and hero.acrobatics.ledge_release_left>0,"Drop does not immediately regrab")
 Input.action_release("move_down")
 place(Vector2(720,260),-1)
 hero.acrobatics._try_grab_ledge()
 hero.current_state=Player2D.State.WALL_SLIDE
 hero._update_visual()
 check(hero.acrobatics.ledge_hanging,"Left wall actual horizontal normal and same-body top grab")
 check(not hero.sprite.flip_h,"Left wall keeps original left gripping hand")
 check(hand_position().distance_to(Vector2(700,200))<0.02,"Left gripping hand is on exact wall corner")
 hero.animation_preview_locked=false
 Input.action_press("move_right")
 await frames(10)
 check(hero.acrobatics.ledge_hanging and hero.movement.facing==-1,"Away input cannot rotate left hang")
 Input.action_release("move_right")
 Input.action_press("jump")
 await frames(3)
 check(not hero.acrobatics.ledge_hanging and hero.global_position.y<200,"Jump climbs above left ledge without body penetrating wall")
 Input.action_release("jump")
 # Ordinary wall slide obtains its side from real collision normal, not stale movement facing.
 place(Vector2(282,360),-1)
 hero.velocity=Vector2(100,100)
 hero.move_and_slide()
 check(hero.is_on_wall_only() and hero.get_wall_normal().x<-.7,"Fixture obtains real right wall normal")
 hero.current_state=Player2D.State.WALL_SLIDE
 hero._update_visual()
 check(hero.sprite.flip_h,"Wall slide follows actual right contact despite away facing")
 place(Vector2(718,360),1)
 hero.velocity=Vector2(-100,100)
 hero.move_and_slide()
 check(hero.is_on_wall_only() and hero.get_wall_normal().x>.7,"Fixture obtains real left wall normal")
 hero.current_state=Player2D.State.WALL_SLIDE
 hero._update_visual()
 check(not hero.sprite.flip_h,"Wall slide follows actual left contact despite away facing")
 # A separate overhead collider cannot impersonate the wall's own top.
 right.queue_free()
 left.queue_free()
 await frames(2)
 var side=block(Vector2(400,360),Vector2(200,280)) # top220
 var cap=block(Vector2(330,205),Vector2(50,30)) # top190, extends toward hero
 await frames(2)
 place(Vector2(280,270),1)
 hero.acrobatics._try_grab_ledge()
 check(not hero.acrobatics.ledge_hanging,"Separate cap/wall colliders are not accepted as one ledge")
 side.queue_free()
 cap.queue_free()
 await frames(2)
 # Actual upward surface can never be treated as a side wall.
 var floor=block(Vector2(280,230),Vector2(200,20))
 await frames(2)
 place(Vector2(280,260),1)
 hero.acrobatics._try_grab_ledge()
 check(not hero.acrobatics.ledge_hanging,"Top/floor contact is not accepted as horizontal wall")
 floor.queue_free()
 var fail_count:=0
 for result in checks:
  if not result.pass: fail_count+=1
 var output:=FileAccess.open("user://grip-contact-tests.json",FileAccess.WRITE)
 output.store_string(JSON.stringify({"checks":checks,"failed":fail_count},"  "))
 print("GRIP RESULTS ",checks.size()-fail_count,"/",checks.size())
 get_tree().quit(1 if fail_count else 0)
