extends Node
class Target:
 extends StaticBody2D
 var hp:=100
 func _ready()->void:
  add_to_group("damageable")
  var c:=CollisionShape2D.new()
  var s:=RectangleShape2D.new()
  s.size=Vector2(30,60)
  c.shape=s
  c.position.y=-30
  add_child(c)
 func take_damage(amount:int,_source:Node=null)->void:hp-=amount
var checks:Array=[]
func frames(n:int)->void:
 for i in n:
  await get_tree().physics_frame
  await get_tree().process_frame
func check(ok:bool,label:String)->void:
 checks.append({"pass":ok,"check":label})
 print(("PASS " if ok else "FAIL ")+label)
func _ready()->void:
 SaveManager.reset_save()
 var city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
 add_child(city)
 await frames(20)
 var hero:Player2D=city.player
 city.test_room.enter_test()
 await frames(10)
 var bridge_card:=false
 var crouch_card:=false
 for button in city.test_room.buttons:
  bridge_card=bridge_card or "ЛЮМ-МОСТ" in button.text
  crouch_card=crouch_card or "ПРИСЕД" in button.text
 check(not bridge_card,"Rejected bridge absent from normal ability menu")
 check(not crouch_card,"Crouching is not a selectable tattoo ability")
 hero.global_position=city.test_room.room.to_global(Vector2(180,300))
 hero.velocity=Vector2.ZERO
 hero.movement.facing=1
 hero.neon.activate_neon_flight()
 var target:=Target.new()
 city.test_room.room.add_child(target)
 target.global_position=hero.global_position+Vector2(350,0)
 await frames(3)
 hero.combat.charged_neon_cut()
 await frames(28)
 var line:NeonLine2D
 for candidate in NeonLineManager.active_lines:
  if candidate.spatial_cut:line=candidate
 check(line!=null,"Actual animation contact creates spatial line during flight")
 if line!=null:
  check(is_equal_approx(line.points[0].distance_to(line.points[1]),440),"Flight legacy cut has actual440px length")
  check(line.damage==8 and target.hp==92,"Extended line deals actual amplified damage")
 city.ability_runtime.clear_effects()
 NeonLineManager.clear_lines()
 target.hp=100
 var config:Dictionary=LumAbilityRules.default_config()
 config.range=2
 check(city.ability_runtime.execute(config),"Custom cut executes in flight")
 await frames(5)
 check(target.hp==92,"Custom effect actual reach and damage amplified")
 city.ability_runtime.clear_effects()
 var tile:=preload("res://scripts/sandbox/destructible_block.gd").new()
 tile.health=20
 city.test_room.room.add_child(tile)
 tile.global_position=hero.global_position+Vector2(130,-32)
 await frames(3)
 check(city.ability_runtime.execute(config),"Custom cut can be cast against destructible wall")
 await frames(5)
 check(tile.health==12,"Custom cut damages front destructible block")
 check(target.hp==92,"Intact destructible wall blocks damage behind it")
 city.ability_runtime.clear_effects()
 tile.queue_free()
 target.queue_free()
 hero.neon.cancel_flight()
 hero.global_position=city.test_room.room.to_global(Vector2(180,474))
 hero.velocity=Vector2.ZERO
 await frames(10)
 var passage:=preload("res://scripts/sandbox/destructible_block.gd").new()
 city.test_room.room.add_child(passage)
 passage.position=Vector2(310,450)
 await frames(3)
 Input.action_press("move_right")
 await frames(60)
 check(city.test_room.room.to_local(hero.global_position).x<290,"Intact demolition block actually stops walking Player")
 passage.take_damage(99,hero)
 await frames(60)
 Input.action_release("move_right")
 check(city.test_room.room.to_local(hero.global_position).x>350,"Player actually walks through destroyed block")
 hero.apply_external_slow(123,0.45,1.0)
 city.test_room.leave_test()
 await frames(5)
 check(hero.get_external_speed_factor()==1.0 and not hero.neon.is_flying(),"Exit clears transient slow and flight")
 check(not SaveManager.test_session_active,"Exit restores normal save writes")
 var failed:int=checks.filter(func(c):return not c.pass).size()
 var f:=FileAccess.open("/workspace/hero003-integration.json",FileAccess.WRITE)
 f.store_string(JSON.stringify({"checks":checks,"failed":failed,"total":checks.size()},"  "))
 get_tree().quit(1 if failed else 0)
