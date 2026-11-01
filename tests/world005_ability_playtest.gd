extends Node
const RULES=preload("res://scripts/abilities/ability_rules.gd")
const OBJECT=preload("res://scripts/abilities/lum_object.gd")
var city: Node2D
var hero: Player2D
var runtime: LumAbilityRuntime
var room: Node2D
var checks: Array=[]
var items: Array[Node]=[]
func frames(n: int) -> void:
 for i in n:
  await get_tree().physics_frame
  await get_tree().process_frame
func check(value: bool,text: String) -> void:
 checks.append({"pass":value,"check":text})
 print(("PASS " if value else "FAIL ")+text)
func config(action: String) -> Dictionary:
 var c:=RULES.default_config()
 c.action=action
 c.principle=RULES.OPERATIONS[action].principle
 c.target=RULES.OPERATIONS[action].targets[0]
 c.form=RULES.OPERATIONS[action].forms[0]
 c.power=2
 c.range=3
 return c
func object(kind: String,x: float) -> LumInteractiveObject:
 var obj:=OBJECT.new()
 obj.kind=kind
 obj.position=Vector2(x,474)
 room.add_child(obj)
 items.append(obj)
 return obj
func clean() -> void:
 runtime.clear_effects()
 for item in items:
  if is_instance_valid(item): item.queue_free()
 items.clear()
 await frames(3)
 hero.animation_preview_locked=false
 hero.global_position=room.to_global(Vector2(300,474))
 hero.velocity=Vector2.ZERO
 hero.movement.facing=1
 hero.acrobatics.release_ledge()
 runtime.cooldown=0
 await frames(3)
func cast(action: String) -> bool:
 var ok:=runtime.request_cast(config(action))
 await frames(25)
 return ok
func _ready() -> void:
 SaveManager.reset_save()
 city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
 add_child(city)
 await frames(20)
 hero=city.player
 city.test_room.enter_test()
 room=city.test_room.room
 runtime=city.ability_runtime
 for item in room.objects:
  if is_instance_valid(item): item.queue_free()
 room.objects.clear()
 await clean()
 var target:=object("target",420)
 check(await cast("cut") and target.health==1,"Cut produces real HP damage after preparation")
 await frames(25)
 check(target.health==1,"One boundary cannot repeat damage to same target")
 await clean()
 var before:=hero.global_position
 check(await cast("step") and hero.global_position.x>before.x+150,"Space step changes actual Player position")
 await clean()
 before=hero.global_position
 check(await cast("dash") and hero.global_position.x>before.x+50,"Kinetic dash moves actual Player through physics")
 await clean()
 target=object("guard",430)
 target.impulse_x=120
 var start:=target.position
 check(await cast("snare") and target.snare_left>0,"Snare catches moving target and sets hold duration")
 var held:=target.position.x
 await frames(15)
 check(absf(target.position.x-held)<1,"Held target actually stops horizontal movement")
 await clean()
 var crate:=object("crate",390)
 target=object("target",500)
 target.health=8
 check(await cast("impulse") and crate.position.x>410,"Impulse propels real cargo")
 await frames(30)
 check(target.health<8,"Propelled cargo damages target on collision")
 await clean()
 var device:=object("device",420)
 var gate:=preload("res://scripts/sandbox/sandbox_gate.gd").new()
 gate.device=device
 gate.plate_position=room.to_global(Vector2(850,474))
 gate.position=Vector2(600,474)
 room.add_child(gate)
 items.append(gate)
 check(await cast("toggle") and gate.open and gate.collision_layer==0,"Toggle opens a linked collision gate")
 runtime.cooldown=0
 check(await cast("jam") and device.jam_left>0 and not gate.open,"Jam disables powered mechanism and closes linked gate")
 await frames(200)
 check(gate.open,"Temporary jam expires and device resumes")
 runtime.cooldown=0
 device.active=false
 check(await cast("repair") and device.repaired and gate.open,"Repair restores device and actual passage")
 hero.developer_unlimited=false
 runtime.trial_charge=100
 var cost_before:=runtime.trial_charge
 check(not runtime.execute(config("repair")) and runtime.trial_charge==cost_before,"Repeated repair explains rejection without charging")
 hero.developer_unlimited=true
 await clean()
 target=object("target",520)
 target.health=8
 var shot=preload("res://scripts/testing/test_projectile.gd").new()
 shot.runtime=runtime
 shot.position=Vector2(450,446)
 room.add_child(shot)
 items.append(shot)
 shot.impulse_x=-220
 check(await cast("reflect"),"Reflection accepts live incoming projectile")
 await frames(40)
 check(target.health==6,"Returned projectile deals real counterattack damage")
 check(not hero.dead,"Returned projectile does not harm its new owner")
 await clean()
 shot=preload("res://scripts/testing/test_projectile.gd").new()
 shot.runtime=runtime
 shot.position=Vector2(420,446)
 room.add_child(shot)
 items.append(shot)
 shot.impulse_x=-220
 var damp:=config("dampen")
 damp.target="projectile"
 damp.form="sphere"
 runtime.execute(damp)
 await frames(3)
 check(is_instance_valid(shot) and absf(shot.impulse_x)<100,"Dampening visibly reduces projectile speed")
 await clean()
 check(await cast("barrier"),"Barrier creates a physics obstacle")
 var barrier:Node=runtime.effects.back()
 var durability:int=barrier.durability
 shot=preload("res://scripts/testing/test_projectile.gd").new()
 shot.runtime=runtime
 shot.position=Vector2(470,446)
 room.add_child(shot)
 items.append(shot)
 shot.impulse_x=-220
 await frames(35)
 check(not is_instance_valid(shot) and barrier.durability<durability,"Barrier consumes actual incoming projectile and durability")
 await clean()
 check(await cast("guard"),"Guard creates personal protection")
 var charges:=runtime.guard_charges
 shot=preload("res://scripts/testing/test_projectile.gd").new()
 shot.runtime=runtime
 shot.position=Vector2(370,446)
 room.add_child(shot)
 items.append(shot)
 shot.impulse_x=-220
 await frames(25)
 check(runtime.guard_charges==charges-1 and not hero.dead,"Personal guard absorbs actual incoming projectile")
 await clean()
 await cast("barrier")
 barrier=runtime.effects.back()
 durability=barrier.durability
 var enemy_shot:=preload("res://scripts/world/aurora_projectile.gd").new()
 enemy_shot.position=Vector2(480,446)
 room.add_child(enemy_shot)
 items.append(enemy_shot)
 await frames(22)
 check(not is_instance_valid(enemy_shot) and barrier.durability<durability,"Real Aurora projectile also consumes barrier durability")
 await clean()
 hero.developer_invulnerable=false
 enemy_shot=preload("res://scripts/world/aurora_projectile.gd").new()
 enemy_shot.position=Vector2(370,446)
 enemy_shot.reflected=true
 room.add_child(enemy_shot)
 items.append(enemy_shot)
 await frames(20)
 check(not hero.dead,"Reflected Aurora projectile safely crosses Player collision")
 hero.developer_invulnerable=true
 await clean()
 var drone=preload("res://scenes/enemies/Drone.tscn").instantiate()
 room.add_child(drone)
 items.append(drone)
 drone.global_position=hero.global_position+Vector2(120,-40)
 drone.player=hero
 check(await cast("jam") and drone.lum_snare_left>0 and not drone.slow_beam.enabled,"Mechanics disables real Aurora drone beam")
 await clean()
 var grid:=preload("res://scripts/sandbox/destructible_grid.gd").new()
 grid.texture=preload("res://assets/environment/tile_blocks/breakable_block.png")
 grid.texture_region=Rect2(188,224,876,790)
 grid.dimensions=Vector2(96,96)
 grid.position=Vector2(420,378)
 room.add_child(grid)
 items.append(grid)
 await frames(3)
 var intact:=grid.intact_count()
 check(intact==16,"24px wall is made of sixteen independent collision cells")
 var start_point:=room.to_global(Vector2(390,474))
 var end_point:=room.to_global(Vector2(550,474))
 check(not runtime._body_path_clear(start_point,end_point),"Intact wall blocks full Player capsule")
 # Create a passage at least 72px high across the entire wall, retaining top row.
 for cell in grid.cells:
  if cell.position.y>=24: cell.take_damage(99,hero)
 await frames(3)
 check(grid.intact_count()==4 and runtime._body_path_clear(start_point,end_point),"Removing local cells creates a real traversable hole")
 grid.reset_grid()
 await frames(3)
 check(grid.intact_count()==16 and not runtime._body_path_clear(start_point,end_point),"Reset restores wall image, health and collision")
 hero.global_position=room.to_global(Vector2(390,474))
 runtime.clear_effects()
 runtime.execute(config("cut"))
 await frames(8)
 check(grid.intact_count()<16,"Ability cuts real wall cells rather than only drawing a line")
 await clean()
 var expansion:Node=city.city_expansion
 var total:=0
 for grid_node in expansion.demolition_grids: total+=grid_node.intact_count()
 check(total>500,"City includes hundreds of destructible facade/deck cells")
 var replaced:=0
 for building in expansion.buildings:
  if building.has_meta("demolition_replaced"):
   replaced+=1
   check(not building.visuals.visible,"Original facade hidden behind destructible replacement")
 check(replaced==4,"Four city buildings use real destructible facades")
 city.test_room.leave_test()
 await frames(10)
 city.sandbox_controller.enter_city()
 city.sandbox_controller.change_zone(3)
 await frames(12)
 var free_spawns:=true
 for item in city.sandbox_controller.objects:
  if item is LumInteractiveObject:
   for terrain in expansion.demolition_grids:
    if Rect2(terrain.global_position,terrain.dimensions).has_point(item.global_position+Vector2(0,-24)): free_spawns=false
 check(free_spawns,"Zone four devices and actors do not spawn inside solid facades")
 var terrain:Node=expansion.demolition_grids[0]
 hero.global_position=terrain.global_position+Vector2(48,80)
 city.sandbox_controller.reset_targets()
 await frames(3)
 check(hero.global_position.distance_to(expansion.get_zone_spawn(3))<10,"Reset moves hero out of rebuilt terrain to safe zone entry")
 var failed:=0
 for item in checks:
  if not item.pass: failed+=1
 FileAccess.open("user://world005-abilities.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failed":failed},"  "))
 print("WORLD005 RESULTS ",checks.size()-failed,"/",checks.size())
 get_tree().quit(1 if failed else 0)
