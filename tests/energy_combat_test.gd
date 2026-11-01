extends Node
const OBJECT=preload("res://scripts/abilities/lum_object.gd")
var city: Node2D
var hero: Player2D
var checks: Array=[]
func frames(n: int) -> void:
 for i in n:
  await get_tree().physics_frame
  if is_instance_valid(hero) and hero.animation_preview_locked: hero.weapon.tick(1.0/60.0)
  await get_tree().process_frame
func check(ok: bool, label: String) -> void:
 checks.append({"pass":ok,"check":label})
 print(("PASS " if ok else "FAIL ")+label)
func target_at(local: Vector2) -> Node2D:
 var target:=OBJECT.new()
 target.kind="target"
 target.health=100
 target.position=local
 city.test_room.room.add_child(target)
 target.home=local
 target.set_physics_process(false)
 return target
func wall_at(local: Vector2) -> StaticBody2D:
 var wall:=StaticBody2D.new()
 wall.position=local
 var shape:=CollisionShape2D.new()
 var rectangle:=RectangleShape2D.new()
 rectangle.size=Vector2(20,160)
 shape.shape=rectangle
 wall.add_child(shape)
 city.test_room.room.add_child(wall)
 return wall
func shot() -> Bullet2D:
 hero.weapon.cooldown=0
 hero.weapon.shoot()
 hero.weapon.tick(0.06)
 for node in city.get_children():
  if node is Bullet2D and not node.is_queued_for_deletion(): return node
 return null
func _ready() -> void:
 SaveManager.reset_save()
 city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
 add_child(city)
 await frames(20)
 city.test_room.reload_after_city_exit=false
 city.test_room.enter_test()
 await frames(5)
 hero=city.player
 hero.animation_preview_locked=true
 hero.global_position=city.test_room.room.to_global(Vector2(150,474))
 hero.movement.facing=1
 for item in city.test_room.room.objects:
  if is_instance_valid(item): item.position.x=3000
 var elevated=target_at(Vector2(340,420))
 var straight=target_at(Vector2(430,474))
 await frames(3)
 var aim: Vector2=hero.weapon._get_aim_direction()
 var desired: Vector2=(straight.global_position+Vector2(0,-24)-hero.weapon._muzzle_global_position(Vector2.RIGHT)).normalized()
 check(aim.dot(desired)>0.999,"Semi assist prefers closest forward angular target")
 Input.action_press("aim_up")
 check(hero.weapon._get_aim_direction()==Vector2.UP,"Manual upward aim overrides assist")
 Input.action_release("aim_up")
 var wall=wall_at(Vector2(250,430))
 await frames(3)
 check(hero.weapon._get_aim_direction()==Vector2.RIGHT,"Wall blocks aim assist")
 var bullet=shot()
 check(is_instance_valid(bullet),"Energy attack creates projectile on press/timed hand contact")
 await frames(25)
 check(straight.health==100 and elevated.health==100,"Energy bolt does not shoot through wall")
 wall.queue_free()
 elevated.queue_free()
 straight.queue_free()
 await frames(3)
 var near=target_at(Vector2(300,474))
 await frames(2)
 var saved_ammo: int=hero.weapon.ammo
 shot()
 await frames(20)
 check(near.health==99,"Base energy hit remains1damage")
 check(hero.weapon.ammo==saved_ammo,"Legacy ammo save value preserved by energy fists")
 near.queue_free()
 await frames(2)
 hero.neon.flight_left=8
 hero.neon.neon_body=true
 var first=target_at(Vector2(300,474))
 var second=target_at(Vector2(380,474))
 await frames(2)
 bullet=shot()
 check(is_instance_valid(bullet) and bullet.explosive and bullet.explosion_radius==184,"Neon attack doubles impact radius")
 check(is_instance_valid(bullet) and bullet.explosion_damage==8,"Neon attack quadruples damage")
 await frames(25)
 check(first.health==92 and second.health==92,"Powered energy impact damages multiple visible targets")
 first.queue_free()
 second.queue_free()
 await frames(2)
 var covered=target_at(Vector2(370,474))
 wall=wall_at(Vector2(330,430))
 var exposed=target_at(Vector2(290,474))
 await frames(2)
 shot()
 await frames(25)
 check(exposed.health<100 and covered.health==100,"Powered area impact respects blocking wall")
 hero.neon.cancel_flight()
 hero.weapon.cooldown=0
 check(hero.weapon.ammo==saved_ammo,"Powered shots keep old save format and ammo")
 # Real collision query verifies melee reach/damage and wall protection.
 exposed.queue_free()
 covered.queue_free()
 wall.queue_free()
 await frames(2)
 var melee_target=target_at(Vector2(235,474))
 await frames(2)
 hero.combat._hit(Vector2(96,70),54,1)
 check(melee_target.health==99,"Normal katana damage unchanged")
 hero.neon.flight_left=8
 hero.combat._hit(Vector2(96,70),54,1)
 check(melee_target.health==95,"Neon katana applies4xdamage")
 wall=wall_at(Vector2(190,430))
 await frames(2)
 hero.combat._hit(Vector2(96,70),54,1)
 check(melee_target.health==95,"Expanded katana cannot hit through wall")
 check(hero.thunder.damage==45,"Thunder base45preserved")
 wall.queue_free()
 melee_target.queue_free()
 await frames(2)
 var thunder_target=target_at(Vector2(550,474))
 thunder_target.health=400
 await frames(2)
 hero.animation_preview_locked=false
 hero.weapon.firing_active=0
 hero.thunder.cooldown_left=0
 hero.thunder.cancel()
 check(hero.thunder.try_activate(),"Neon Thunder acquires real target400px away")
 check(hero.neon.is_flying(),"Thunder keeps neon flight active")
 for i in range(20): hero.thunder.tick(1.0/60.0)
 check(thunder_target.health==220,"Expanded Neon Thunder actually deals180damage")
 city.test_room.leave_test()
 await frames(3)
 check(not SaveManager.test_session_active,"Test exit restores save barrier")
 var failed:=0
 for result in checks:
  if not result.pass: failed+=1
 var file:=FileAccess.open("user://energy-combat-tests.json",FileAccess.WRITE)
 file.store_string(JSON.stringify({"checks":checks,"failed":failed},"  "))
 print("ENERGY RESULTS ",checks.size()-failed,"/",checks.size())
 get_tree().quit(1 if failed else 0)
