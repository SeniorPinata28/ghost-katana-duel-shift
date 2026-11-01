extends Node
const RULES=preload("res://scripts/abilities/ability_rules.gd")
var checks: Array=[]
var city: Node2D
var hero: Player2D
var runtime: LumAbilityRuntime
var manager: RoomManager
var lab: Node
var output:="user://tattoo-lab-results.json"
func check(ok: bool,label: String) -> void:
 checks.append({"pass":ok,"check":label})
 print(("PASS " if ok else "FAIL ")+label)
func frames(count: int) -> void:
 for i in count:
  await get_tree().physics_frame
  await get_tree().process_frame
func configuration(action: String) -> Dictionary:
 var c:=RULES.default_config()
 var op: Dictionary=RULES.OPERATIONS[action]
 c.principle=op.principle
 c.action=action
 c.target=op.targets[0]
 c.form=op.forms[0]
 return c
func _ready() -> void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--test-output="): output=arg.trim_prefix("--test-output=")
 SaveManager.reset_save()
 InputContextManager.set_context(InputContextManager.Context.GAMEPLAY)
 city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
 add_child(city)
 hero=city.player
 hero.died.disconnect(city._on_death)
 manager=city.room_manager
 runtime=city.ability_runtime
 lab=city.tattoo_lab
 await frames(10)
 check(manager.room_id=="bedroom","Fresh save starts in bedroom")
 var c:=configuration("impulse")
 check(not RULES.compile(c,[]).ok,"Locked principles cannot compile")
 check(not TattooManager.research_lab(lab),"Research blocked away from bench and before story")
 manager.enter_room("tattoo")
 hero.global_position=manager.room.to_global(Vector2(550,474))
 await frames(5)
 lab.open_lab()
 check(lab.lab_open,"Tattoo Lab opens at actual workbench")
 check(not TattooManager.research_lab(lab),"Research blocked before Lum contact and training")
 LumManager.unlock_basic_connection()
 SaveManager.set_value("first_cut_mastered",true)
 check(TattooManager.research_lab(lab),"Four principles unlock through existing story prerequisites")
 var known:=TattooManager.lab_principles()
 check(known.size()==4 and RULES.PRINCIPLES.size()==16,"Catalogue covers all sixteen principles; four are executable")
 var allowed:=0
 for action in RULES.OPERATIONS:
  if RULES.compile(configuration(action),known).ok: allowed+=1
 check(allowed==12,"All twelve operations compile with compatible targets/forms")
 c=configuration("cut")
 c.target="self"
 check(not RULES.compile(c,known).ok,"Spatial cut cannot target self")
 c=configuration("repair")
 c.modifier="trap"
 check(not RULES.compile(c,known).ok,"Unsupported action/modifier is rejected")
 c=configuration("impulse")
 c.power=INF
 check(not RULES.compile(c,known).ok,"Non-finite parameters rejected")
 c=configuration("impulse")
 var cheap:=RULES.compile(c,known)
 c.power=2
 check(RULES.compile(c,known).cost>cheap.cost,"Power increases charge cost")
 c=configuration("impulse")
 c.drawing="rune"
 check(RULES.compile(c,known).cost==cheap.cost,"Visual drawing does not increase power or cost")
 c=configuration("impulse")
 var saved:=TattooManager.save_blueprint(c,lab)
 check(saved.ok,"Custom blueprint saves at workbench")
 var id:=str(saved.id)
 c.power=2
 var revised:=TattooManager.save_blueprint(c,lab,id)
 check(revised.ok and revised.version==2 and TattooManager.blueprint_config(id,1).power==1,"Blueprint revisions preserve previous configuration")
 check(TattooManager.install_blueprint(id,1,0,lab).ok,"Applying saved version installs first custom tattoo")
 var fixed:=TattooManager.slot_config(0)
 c.power=3
 TattooManager.save_blueprint(c,lab,id)
 check(TattooManager.slot_config(0)==fixed,"New revision does not silently mutate installed tattoo")
 lab.close_lab()
 manager.enter_room("lab")
 await frames(10)
 check(get_tree().get_nodes_in_group("player").size()==1 and hero.is_on_floor(),"Training uses one Player with working floor")
 check(runtime.trial_charge==100,"Training has independent test budget")
 var story_charge:=LumManager.local_charge
 # Each operation runs against actual physics objects, not simulated results.
 for action in ["cut","snare","impulse","toggle","repair","jam","dampen","reflect","barrier","guard","step","dash"]:
  manager.room.reset_arena()
  await frames(4)
  hero.global_position=manager.room.to_global(Vector2(120,474))
  hero.movement.facing=1
  hero.velocity=Vector2.ZERO
  var cfg:=configuration(action)
  var target: Node2D
  if action in ["cut","snare"]: target=manager.room.objects.target
  elif action in ["impulse","dampen"]: target=manager.room.objects.crate
  elif action in ["toggle","repair","jam"]: target=manager.room.objects.device
  elif action=="reflect":
   target=preload("res://scripts/abilities/lum_object.gd").new()
   target.kind="projectile"
   manager.room.add_child(target)
   target.position=Vector2(210,474)
   target.impulse_x=-100
  if target!=null:
   for other in manager.room.objects.values():
    if other!=target: other.position.x=800
   target.position=Vector2(210,474)
  await frames(4)
  if action=="dampen": target.impulse_x=180
  runtime.cooldown=0
  var before:=hero.global_position
  var success:=runtime.execute(cfg)
  await frames(10)
  var effective:=success
  match action:
   "cut": effective=success and target.health==2
   "snare": effective=success and target.snare_left>0
   "impulse": effective=success and target.hits.has("impulse") and target.position.x>210
   "toggle": effective=success and target.active
   "repair": effective=success and target.repaired
   "jam": effective=success and target.jam_left>0
   "dampen": effective=success and target.hits.has("dampen")
   "reflect": effective=success and target.hits.has("reflect")
   "barrier": effective=success and runtime.effects.size()==1 and runtime.effects[0].body!=null
   "guard": effective=success and runtime.absorb_hit() and not runtime.absorb_hit()
   "step": effective=success and hero.global_position.x>before.x+50
   "dash": effective=success and hero.global_position.x>before.x+30
  check(effective,"Actual operation: "+action)
  if action=="reflect" and is_instance_valid(target): target.queue_free()
 check(LumManager.local_charge==story_charge,"Training never consumes story charge")
 # Contact once and delayed application.
 manager.room.reset_arena()
 await frames(4)
 hero.global_position=manager.room.to_global(Vector2(120,474))
 hero.movement.facing=1
 manager.room.objects.target.position=Vector2(210,474)
 c=configuration("cut")
 runtime.execute(c)
 await frames(18)
 var target_health: int=manager.room.objects.target.health
 await frames(25)
 check(target_health==2 and manager.room.objects.target.health==2,"Boundary damages target once, not each physics tick")
 manager.room.reset_arena()
 await frames(3)
 manager.room.objects.device.position=Vector2(210,474)
 c=configuration("toggle")
 c.modifier="delay"
 runtime.execute(c)
 await frames(15)
 check(not manager.room.objects.device.active,"Delayed effect does not act before delay")
 await frames(45)
 check(manager.room.objects.device.active,"Delayed effect activates after delay")
 manager.room.reset_arena()
 await frames(3)
 c=configuration("impulse")
 c.modifier="trap"
 runtime.execute(c)
 await frames(15)
 check(not manager.room.objects.crate.hits.has("impulse"),"Contact trap arms without touching distant object")
 manager.room.objects.crate.position=Vector2(240,474)
 await frames(25)
 check(manager.room.objects.crate.hits.has("impulse"),"Armed trap reacts to compatible object entering its area")
 # A cut remains in place while impulse drives crate through it.
 manager.room.reset_arena()
 await frames(3)
 manager.room.objects.target.position.x=800
 manager.room.objects.crate.position.x=210
 await frames(3)
 c=configuration("cut")
 c.target="movable"
 runtime.execute(c)
 c=configuration("impulse")
 runtime.execute(c)
 await frames(15)
 check(manager.room.objects.crate.hits.has("cut") and manager.room.objects.crate.hits.has("impulse"),"Two different abilities combine on same movable object")
 # Abort and rejection preserve charge.
 var charge:=runtime.trial_charge
 c=configuration("toggle")
 manager.room.objects.device.position=Vector2(900,474)
 check(not runtime.execute(c) and runtime.trial_charge==charge,"No compatible point target: no charge spent")
 runtime.trial_charge=0
 check(not runtime.request_cast(configuration("cut")),"Insufficient charge rejects cast")
 runtime.trial_charge=100
 runtime.cooldown=0
 runtime.request_cast(configuration("cut"))
 manager.enter_room("tattoo")
 await frames(4)
 check(runtime.pending.is_empty() and runtime.effects.is_empty(),"Room transition cancels preparation and removes effects")
 manager.enter_room("yard")
 await frames(5)
 # Three routes are earned by real operations; collection still requires passage.
 for route in ["mechanics","kinetic","space"]:
  manager.room.reset_arena()
  await frames(4)
  runtime.clear_effects()
  LumManager.set_charge(100)
  hero.global_position=manager.room.to_global(Vector2(390,474))
  hero.velocity=Vector2.ZERO
  hero.movement.facing=1
  if route=="mechanics":
   c=configuration("toggle")
   runtime.execute(c)
  elif route=="kinetic":
   hero.global_position=manager.room.to_global(Vector2(280,474))
   c=configuration("impulse")
   runtime.execute(c)
  else:
   hero.global_position=manager.room.to_global(Vector2(420,474))
   c=configuration("cut")
   c.power=3
   c.duration=1
   c.range=2
   runtime.execute(c)
  await frames(55)
  check(manager.room.gate_open and manager.room.solution==route,"Different build opens same gate: "+route)
 # Active load cap.
 manager.enter_room("lab")
 await frames(5)
 runtime.clear_effects()
 runtime.trial_charge=100
 for i in 4: runtime.execute(configuration("guard"))
 var remaining:=runtime.trial_charge
 check(not runtime.execute(configuration("guard")) and runtime.trial_charge==remaining,"Active effect limit rejects fifth effect without spending")
 manager.enter_room("tattoo")
 await frames(4)
 hero.global_position=manager.room.to_global(Vector2(550,474))
 lab.open_lab()
 var denied:=TattooManager.save_blueprint(configuration("dash"),null)
 check(not denied.ok,"UI cannot save through invalid station")
 lab.close_lab()
 SaveManager.save_game()
 SaveManager.load_game()
 await frames(8)
 check(TattooManager.slot_config(0).get("power")==fixed.power and TattooManager.slot_config(0).get("action")==fixed.action and TattooManager.blueprints().size()==1,"Blueprint versions and installed tattoo survive actual disk reload")
 check(get_tree().get_nodes_in_group("player").size()==1,"Disk reload never duplicates Player")
 var failed:=0
 for item in checks:
  if not item.pass: failed+=1
 var file:=FileAccess.open(output,FileAccess.WRITE)
 file.store_string(JSON.stringify({"checks":checks,"total":checks.size(),"failed":failed},"  "))
 print("RESULT %d checks; %d failed" % [checks.size(),failed])
 get_tree().quit(1 if failed else 0)
