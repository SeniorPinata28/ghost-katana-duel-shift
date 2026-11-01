extends Node

const ACTOR=preload("res://scripts/sandbox/sandbox_actor.gd")
const OBJECT=preload("res://scripts/abilities/lum_object.gd")
var city: Node2D
var hero: Player2D
var expansion: Node2D
var layer: CanvasLayer
var launcher: Button
var door_button: Button
var zone_row: HBoxContainer
var objects: Array[Node]=[]
var sandbox_boss: IsolationOverseer
var current_zone:=0
var actors_paused:=false
var step_left:=0.0
var action_row: VBoxContainer
var task_label: Label
var pause_button: Button
var utility_buttons: Array[Button]=[]
var elapsed:=0.0
var previous_test_active:=false
var active: bool:
 get: return city!=null and city.test_room!=null and city.test_room.active and city.test_room.city_mode

func setup(level: Node2D, player: Player2D, district: Node2D) -> void:
 city=level
 hero=player
 expansion=district
 expansion.building_enter_requested.connect(_enter_building)
 layer=CanvasLayer.new()
 layer.layer=55
 add_child(layer)
 launcher=Button.new()
 launcher.text="ГОРОД"
 launcher.position=Vector2(1184,112)
 launcher.size=Vector2(78,34)
 launcher.add_theme_font_size_override("font_size",13)
 launcher.focus_mode=Control.FOCUS_NONE
 door_button=Button.new()
 door_button.text="ВОЙТИ В ЗДАНИЕ"
 door_button.position=Vector2(1000,192)
 door_button.size=Vector2(260,44)
 door_button.focus_mode=Control.FOCUS_NONE
 door_button.pressed.connect(expansion.request_nearest_door)
 layer.add_child(door_button)
 door_button.hide()
 launcher.pressed.connect(enter_city)
 layer.add_child(launcher)
 zone_row=HBoxContainer.new()
 zone_row.position=Vector2(20,220)
 layer.add_child(zone_row)
 for i in range(6):
  var button:=Button.new()
  button.text="ЗОНА %d" % (i+1)
  button.custom_minimum_size=Vector2(150,40)
  button.focus_mode=Control.FOCUS_NONE
  button.pressed.connect(change_zone.bind(i))
  zone_row.add_child(button)
 var reset:=Button.new()
 reset.text="СБРОС ЗОНЫ"
 reset.custom_minimum_size=Vector2(180,40)
 reset.pressed.connect(reset_targets)
 zone_row.add_child(reset)
 zone_row.hide()
 action_row=VBoxContainer.new()
 action_row.position=Vector2(20,270)
 layer.add_child(action_row)
 for spec in [["ЖИВЫЕ ЦЕЛИ",spawn_live_targets],["ПАУЗА ЦЕЛЕЙ: ВЫКЛ",toggle_pause],["ШАГ 0.1 С",step_actors]]:
  var utility:=Button.new()
  utility.text=spec[0]
  utility.custom_minimum_size=Vector2(220,40)
  utility.focus_mode=Control.FOCUS_NONE
  utility.pressed.connect(spec[1])
  action_row.add_child(utility)
  utility_buttons.append(utility)
 pause_button=utility_buttons[1]
 task_label=Label.new()
 task_label.position=Vector2(20,295)
 task_label.add_theme_font_size_override("font_size",15)
 layer.add_child(task_label)

func _process(delta: float) -> void:
 if hero==null: return
 if previous_test_active and not city.test_room.active: clear_targets()
 previous_test_active=city.test_room.active
 for shot in get_tree().get_nodes_in_group("sandbox_projectiles"):
  shot.set_physics_process(not (actors_paused and step_left<=0))
 if city.test_room.active and not city.test_room.city_mode:
  for shot in city.test_room.room.objects:
   if is_instance_valid(shot) and shot.get_script()==preload("res://scripts/testing/test_projectile.gd"):
    shot.set_physics_process(not (actors_paused and step_left<=0))
 launcher.visible=not active and not city.test_room.active and not hero.dead and hero.is_on_floor() and InputContextManager.movement_enabled()
 var near_door:=false
 if not city.test_room.active and not city.room_manager.inside:
  for building in expansion.buildings:
   if not building.closest_door(hero.global_position).is_empty(): near_door=true
 door_button.visible=near_door
 zone_row.visible=active and not city.room_manager.inside and city.test_room.tuning_panel.visible
 action_row.visible=city.test_room.active and city.test_room.tuning_panel.visible and not city.test_room.palette.visible and not city.test_room.feedback_panel.visible
 task_label.visible=active and not city.room_manager.inside and city.test_room.tuning_panel.visible
 step_left=maxf(0,step_left-delta)
 elapsed+=delta
 if city.test_room.active and ((active and not city.room_manager.inside) or not city.test_room.city_mode):
  if is_instance_valid(sandbox_boss):
   sandbox_boss.active=active and current_zone==5 and absf(hero.global_position.x-sandbox_boss.global_position.x)<800
   sandbox_boss.set_physics_process(not (actors_paused and step_left<=0))
  if elapsed>0.0:
   elapsed=0
   for item in objects:
    if not is_instance_valid(item): continue
    var near:=absf(item.global_position.x-hero.global_position.x)<1500
    item.visible=near
    var is_live: bool=item is ACTOR or item.get_script()==preload("res://scripts/testing/test_projectile.gd")
    item.process_mode=Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
    if is_live: item.set_physics_process(not (actors_paused and step_left<=0))
 else:
  for item in objects:
   if is_instance_valid(item): item.process_mode=Node.PROCESS_MODE_DISABLED

func _input(event: InputEvent) -> void:
 if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_F9:
  enter_city()
  get_viewport().set_input_as_handled()
 if event is InputEventScreenTouch and event.pressed:
  if door_button.visible and door_button.get_global_rect().has_point(event.position):
   expansion.request_nearest_door()
   get_viewport().set_input_as_handled()
   return
  if action_row.visible:
   for button in utility_buttons:
    if button.get_global_rect().has_point(event.position):
     button.pressed.emit()
     get_viewport().set_input_as_handled()
     return
  if launcher.visible and launcher.get_global_rect().has_point(event.position):
   enter_city()
   get_viewport().set_input_as_handled()
  elif zone_row.visible:
   for button in zone_row.get_children():
    if button.get_global_rect().has_point(event.position):
     button.pressed.emit()
     get_viewport().set_input_as_handled()
     break

func enter_city() -> void:
 if city.test_room.active or hero.dead or not hero.is_on_floor() or not InputContextManager.movement_enabled(): return
 current_zone=0
 city.test_room.enter_city_test(expansion.get_zone_spawn(0))
 if active: reset_targets()

func change_zone(index: int) -> void:
 if not active or city.room_manager.inside: return
 current_zone=clampi(index,0,5)
 city.ability_runtime.clear_effects()
 NeonLineManager.clear_lines()
 city.room_manager._settle_player()
 hero.global_position=expansion.get_zone_spawn(current_zone)
 hero.movement.facing=1
 expansion.activate_zone(current_zone)
 reset_targets()

func reset_hero() -> void:
 city.test_room.stand_up()
 city.ability_runtime.clear_effects()
 city.room_manager._settle_player()
 hero.restore_at_checkpoint()
 hero.global_position=expansion.get_zone_spawn(current_zone)
 hero.movement.facing=1
 city.ability_runtime.cooldown=0
 LumManager.set_charge(100)
 city.ability_runtime.trial_charge=100
 InputContextManager.set_context(InputContextManager.Context.GAMEPLAY)

func clear_targets() -> void:
 for candidate in expansion.get_children():
  if candidate is AuroraProjectile:
   expansion.remove_child(candidate)
   candidate.queue_free()
 for shot in get_tree().get_nodes_in_group("sandbox_projectiles"):
  if shot.get_parent()!=null: shot.get_parent().remove_child(shot)
  shot.queue_free()
 for item in objects:
  if is_instance_valid(item):
   if item.get_parent()!=null: item.get_parent().remove_child(item)
   item.queue_free()
 objects.clear()
 if is_instance_valid(sandbox_boss):
  if sandbox_boss.get_parent()!=null: sandbox_boss.get_parent().remove_child(sandbox_boss)
  sandbox_boss.queue_free()
 sandbox_boss=null

func reset_targets() -> void:
 city.ability_runtime.clear_effects()
 for grid in expansion.demolition_grids:
  if Rect2(grid.global_position,grid.dimensions).grow(36).has_point(hero.global_position):
   city.room_manager._settle_player()
   hero.global_position=expansion.get_zone_spawn(current_zone)
   break
 expansion.reset_destructible_sector()
 clear_targets()
 var base: Vector2=expansion.get_zone_spawn(current_zone)
 var tasks: Array[String]=["ДВИЖЕНИЕ: катана, прыжок, присед и воздействие на груз", "КРЫШИ: ступени и воздушная цель; проверьте наведение", "КИНЕТИКА: направьте металлические грузы через собственную границу", "РАЗРУШЕНИЕ: справа фасады из ячеек24px. Проложите проход или перелетите крышу; СБРОС ЗОНЫ восстанавливает стены", "ЗАЩИТА: отражайте снаряды и проверяйте барьер под огнём", "БОСС: прочитайте подготовку атаки и испытайте разные схемы"]
 task_label.text=tasks[current_zone]
 var presets: Array=[[["crate",170],["device",290],["target",410]],[["crate",170],["target",410]],[["crate",170],["crate",270],["target",410]],[["crate",60],["device",105]],[["target",70],["crate",115]],[["crate",170],["device",290]]]
 var device: LumInteractiveObject
 var cargo: LumInteractiveObject
 for spec in presets[current_zone]:
  var object:=OBJECT.new()
  object.kind=spec[0]
  expansion.add_child(object)
  object.global_position=_outside_demolition(base+Vector2(float(spec[1]),0))
  object.home=object.position
  objects.append(object)
  if object.kind=="device": device=object
  if object.kind=="crate": cargo=object
 if current_zone in [0,3,5]:
  var gate:=preload("res://scripts/sandbox/sandbox_gate.gd").new()
  gate.device=device
  gate.cargo=cargo
  gate.plate_position=_outside_demolition(base+Vector2(580,0))
  expansion.add_child(gate)
  gate.global_position=_outside_demolition(base+Vector2(650,0))
  objects.append(gate)
 for i in range(3 if current_zone==4 else 2):
  var actor:=ACTOR.new()
  actor.hero=hero
  actor.runtime=city.ability_runtime
  actor.airborne=current_zone==1 or (i==1 and current_zone!=4)
  actor.position=expansion.to_local(_outside_demolition(base+Vector2(600+i*250,-130 if i==1 else 0)))
  expansion.add_child(actor)
  objects.append(actor)
 if current_zone==5:
  sandbox_boss=preload("res://scenes/enemies/Boss.tscn").instantiate()
  expansion.add_child(sandbox_boss)
  sandbox_boss.global_position=base+Vector2(1100,0)
  sandbox_boss.activate(hero)
 city.ability_runtime.trial_charge=100

func launch_projectile() -> void:
 if not active or city.room_manager.inside or not InputContextManager.gameplay_enabled(): return
 var projectile:=preload("res://scripts/testing/test_projectile.gd").new()
 projectile.runtime=city.ability_runtime
 projectile.add_to_group("sandbox_projectiles")
 expansion.add_child(projectile)
 projectile.global_position=hero.global_position+Vector2(300,-28)
 projectile.impulse_x=-220
 objects.append(projectile)

func _enter_building(room_id: String) -> void:
 if city.test_room.active:
  city.ability_runtime.notify("Сначала завершите тест кнопкой ВЕРНУТЬСЯ В ИГРУ; затем можно войти в помещение")
  return
 city.room_manager.sandbox_return_position=hero.global_position
 city.room_manager.enter_room(room_id)

func spawn_live_targets() -> void:
 if not city.test_room.active: return
 if active:
  reset_targets()
  return
 var room: Node2D=city.test_room.room
 for item in objects:
  if is_instance_valid(item): item.queue_free()
 objects.clear()
 for i in range(2):
  var actor:=ACTOR.new()
  actor.hero=hero
  actor.runtime=city.ability_runtime
  actor.airborne=i==1
  actor.position=Vector2(510 if i==0 else 800,474-(100 if i==1 else 0))
  actor.patrol_radius=60.0
  room.add_child(actor)
  room.objects.append(actor)
  objects.append(actor)

func toggle_pause() -> void:
 actors_paused=not actors_paused
 pause_button.text="ПАУЗА ЦЕЛЕЙ: ВКЛ" if actors_paused else "ПАУЗА ЦЕЛЕЙ: ВЫКЛ"
 elapsed=1

func step_actors() -> void:
 actors_paused=true
 step_left=0.1
 pause_button.text="ПАУЗА ЦЕЛЕЙ: ВКЛ"
 elapsed=1

func _build_demolition_route(base: Vector2) -> void:
 # A local barrier and ceiling form a small demolition passage, not a destructible city.
 for column in range(2):
  for row in range(3):
   _demolition_tile(base+Vector2(1120+column*48,-24-row*48))
 for column in range(5):
  _demolition_tile(base+Vector2(1216+column*48,-168))
 var sign_label:=Label.new()
 sign_label.text="СТЕНА → ТАЙНИК"
 sign_label.position=expansion.to_local(base+Vector2(1020,-245))
 sign_label.add_theme_font_size_override("font_size",12)
 expansion.add_child(sign_label)
 objects.append(sign_label)
 var cache:=OBJECT.new()
 cache.kind="crate"
 expansion.add_child(cache)
 cache.global_position=base+Vector2(1370,0)
 cache.home=cache.position
 objects.append(cache)

func _demolition_tile(point: Vector2) -> void:
 var block:=preload("res://scripts/sandbox/destructible_block.gd").new()
 expansion.add_child(block)
 block.global_position=point
 objects.append(block)


func _outside_demolition(point: Vector2) -> Vector2:
 var result:=point
 for grid in expansion.demolition_grids:
  if Rect2(grid.global_position,grid.dimensions).grow(20).has_point(result+Vector2(0,-30)):
   result.x=grid.global_position.x+grid.dimensions.x+40
 return result
