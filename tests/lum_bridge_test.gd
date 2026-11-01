extends Node
var city: Node2D
var hero: Player2D
var checks: Array=[]
func check(value: bool, label: String) -> void:
 checks.append({"pass":value,"check":label})
 print(("PASS " if value else "FAIL ")+label)
func frames(n: int) -> void:
 for i in n:
  await get_tree().physics_frame
  await get_tree().process_frame
func bridge() -> Node:
 for effect in city.ability_runtime.effects:
  if is_instance_valid(effect) and not effect.is_queued_for_deletion() and effect.action=="bridge": return effect
 return null
func _ready() -> void:
 SaveManager.reset_save()
 city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
 add_child(city)
 await frames(15)
 var controller=city.test_room
 controller.reload_after_city_exit=false
 controller.enter_test()
 await frames(10)
 var original_player=city.player
 hero=city.player
 var runtime=city.ability_runtime
 var room=controller.room
 controller.choose_bridge()
 check(runtime.equipped().action=="lum_bridge","Quick card selects bridge through shared runtime")
 check(runtime.equipped().target=="world","Bridge reports world target")
 controller.toggle_resource()
 hero.animation_preview_locked=true
 hero.global_position=room.to_global(Vector2(180,474))
 runtime.cooldown=0
 check(not runtime.request_cast(runtime.equipped()),"Ground placement refused")
 check(runtime.trial_charge==100,"Failed ground placement spends nothing")
 hero.global_position=room.to_global(Vector2(180,230))
 runtime.cooldown=0
 check(runtime.request_cast(runtime.equipped()),"Free airborne space creates bridge")
 var support=bridge()
 check(is_instance_valid(support),"Bridge exists")
 check(runtime.trial_charge==80,"Resource mode spends exactly20")
 var support_position: Vector2=support.global_position
 hero.global_position=room.to_global(Vector2(180,474))
 runtime.cooldown=0
 check(not runtime.request_cast(runtime.equipped()) and bridge()==support,"Invalid replacement keeps old bridge")
 check(runtime.trial_charge==80,"Invalid replacement preserves charge")
 hero.global_position=room.to_global(Vector2(180,230))
 runtime.cooldown=0
 runtime.trial_charge=0
 check(not runtime.request_cast(runtime.equipped()) and bridge()==support,"Insufficient resource preserves old bridge")
 check(runtime.trial_charge==0,"Insufficient resource does not go negative")
 runtime.trial_charge=80
 # Let actual Player gravity and move_and_slide land on the new body.
 hero.global_position=Vector2(support_position.x,support_position.y-120)
 hero.velocity=Vector2(0,80)
 hero.animation_preview_locked=false
 await frames(35)
 check(hero.is_on_floor() and absf(hero.global_position.y-(support_position.y-6))<3,"Actual Player lands on one-way bridge")
 # Start below the body, launch vertically, prove one-way underside is passable.
 hero.global_position=Vector2(support_position.x,support_position.y+100)
 hero.velocity=Vector2(0,-900)
 await frames(13)
 check(hero.global_position.y<support_position.y-6,"Actual Player jumps through bridge from below")
 await frames(230)
 check(bridge()==null,"Bridge expires after4seconds")
 hero.animation_preview_locked=true
 hero.global_position=room.to_global(Vector2(180,230))
 runtime.cooldown=0
 hero.developer_unlimited=true
 var charge_before: float=runtime.trial_charge
 check(runtime.request_cast(runtime.equipped()),"Unlimited mode creates bridge")
 check(runtime.trial_charge==charge_before,"Unlimited mode does not spend")
 await frames(2)
 # Concrete Thunder refusal reasons; damage must remain the user parameter45.
 hero.animation_preview_locked=false
 hero.thunder.cooldown_left=0.7
 check(not hero.thunder.try_activate() and "0.7" in hero.thunder.last_error,"Thunder cooldown explains remaining seconds")
 hero.thunder.cooldown_left=0
 hero.crouch.is_crouching=true
 check(not hero.thunder.try_activate() and "присед" in hero.thunder.last_error,"Thunder crouch refusal is explicit")
 hero.crouch.is_crouching=false
 for item in room.objects:
  if is_instance_valid(item): item.position.x=3000
 hero.global_position=room.to_global(Vector2(180,230))
 check(not hero.thunder.try_activate() and "Нет доступных врагов" in hero.thunder.last_error,"Thunder missing-target refusal is explicit")
 check(hero.thunder.damage==45,"Thunder damage45 preserved")
 controller.leave_test()
 await frames(3)
 check(bridge()==null,"Room transition removes bridge")
 check(city.player==original_player,"One shared Player preserved")
 check(not SaveManager.test_session_active,"Save barrier restored after exit")
 var failed:=0
 for result in checks:
  if not result.pass: failed+=1
 var output:=FileAccess.open("user://lum_bridge_test.json",FileAccess.WRITE)
 output.store_string(JSON.stringify({"checks":checks,"failed":failed},"  "))
 print("BRIDGE RESULTS ",checks.size()-failed,"/",checks.size())
 get_tree().quit(0 if failed==0 else 1)
