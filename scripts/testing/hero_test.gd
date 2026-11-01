extends Node
const RULES=preload("res://scripts/abilities/ability_rules.gd")
var city: Node2D
var hero: Player2D
var runtime: LumAbilityRuntime
var room: Node2D
var palette: PanelContainer
var status: Label
var action_label: Label
var buttons: Array[Button]=[]
var unlimited_button: Button
var damage_button: Button
var pause_time:=0.0
var touch_fingers: Dictionary={}
var seat_pose: Node2D
var seated:=false
var chosen:="Исходный порез"
var world_camera:=false
var firing:=false
var shot_left:=0.0
var advanced_row: HBoxContainer
var firing_button: Button

func _ready() -> void:
 # This build is explicitly for mechanics, not story progression.
 SaveManager.state.merge({"lum_state":4,"lum_charge":100,"tattoos":["spatial_cut","movement","perception"],"lab_principles":["space","kinetic","mechanics","protection"],"first_cut_mastered":true,"aurora_event_stage":"complete","aurora_anomaly_detected":true,"aurora_message_read":true,"current_room_id":"bedroom","player_injured":false},true)
 SaveManager.save_game()
 SaveManager.load_game()
 city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
 add_child(city)
 hero=city.player
 runtime=city.ability_runtime
 hero.developer_test_mode=true
 hero.set_injured(false)
 room=preload("res://scenes/testing/HeroTestFloor.tscn").instantiate()
 city.add_child(room)
 room.global_position=RoomManager.ROOM_ORIGIN
 room.hide()
 room.process_mode=Node.PROCESS_MODE_DISABLED
 city.room_manager.rooms["hero_test"]=room
 city.room_manager.enter_room("hero_test")
 hero.movement.facing=1
 # Keep the complex editor available in source, but out of the mechanics test UI.
 city.tattoo_lab.set_process(false)
 city.tattoo_lab.set_process_input(false)
 city.tattoo_lab.layer.hide()
 city.hud.hide()
 city.objective.hide()
 city.room_manager.ui_layer.hide()
 build_ui()

func _process(delta: float) -> void:
 pause_time=maxf(0,pause_time-delta)
 if hero==null: return
 var camera: Camera2D=hero.get_node("Camera2D")
 if not world_camera:
  camera.limit_top=-2000
  camera.limit_bottom=2000
  camera.global_position.y=minf(263.5,hero.global_position.y-110)
 if firing:
  shot_left-=delta
  if shot_left<=0:
   shot_left=1.8
   launch_projectile()
 if hero.developer_unlimited:
  runtime.trial_charge=100
  if hero.weapon.ammo<hero.weapon.magazine_size: hero.weapon.force_reload()
 status.text="%s · ЛЮМ %d" % [hero.state_name(),runtime.available_charge()]
 action_label.text=chosen
 if hero.global_position.y>700: reset_hero()

func _input(event: InputEvent) -> void:
 if event is InputEventMouseButton and event.device==InputEvent.DEVICE_ID_EMULATION:
  get_viewport().set_input_as_handled()
  return
 if event is InputEventScreenTouch:
  if not event.pressed:
   if touch_fingers.has(event.index):
    touch_fingers.erase(event.index)
    get_viewport().set_input_as_handled()
   return
  for button in buttons:
   if button.is_visible_in_tree() and button.get_global_rect().has_point(event.position):
    if pause_time<=0:
     pause_time=0.18
     touch_fingers[event.index]=true
     button.pressed.emit()
    get_viewport().set_input_as_handled()
    return
 if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_TAB:
  palette.visible=not palette.visible
  get_viewport().set_input_as_handled()

func button(text: String, callback: Callable, parent: Node) -> Button:
 var result:=Button.new()
 result.text=text
 result.custom_minimum_size=Vector2(0,44)
 result.focus_mode=Control.FOCUS_NONE
 result.pressed.connect(callback)
 parent.add_child(result)
 buttons.append(result)
 return result

func build_ui() -> void:
 var layer:=CanvasLayer.new()
 layer.layer=60
 add_child(layer)
 var box:=VBoxContainer.new()
 box.position=Vector2(20,67)
 layer.add_child(box)
 status=Label.new()
 status.add_theme_font_size_override("font_size",15)
 box.add_child(status)
 action_label=Label.new()
 box.add_child(action_label)
 var row:=HBoxContainer.new()
 box.add_child(row)
 button("ВЫБРАТЬ СПОСОБНОСТЬ",func(): palette.visible=not palette.visible,row)
 unlimited_button=button("РАСХОД: ВЫКЛ",toggle_resource,row)
 damage_button=button("УРОН ГЕРОЮ: ВЫКЛ",toggle_damage,row)
 button("ВЕРНУТЬ ГЕРОЯ",reset_hero,row)
 var row2:=HBoxContainer.new()
 advanced_row=row2
 box.add_child(row2)
 button("МИШЕНИ ЗАНОВО",reset_targets,row2)
 firing_button=button("СНАРЯДЫ: ВЫКЛ",toggle_firing,row2)
 button("НИЗКИЙ ПОТОЛОК ВКЛ/ВЫКЛ",room.toggle_obstacles,row2)
 button("СЕСТЬ / ВСТАТЬ",toggle_seat,row2)
 button("УБРАТЬ ЭФФЕКТЫ",runtime.clear_effects,row2)
 palette=PanelContainer.new()
 palette.position=Vector2(30,245)
 palette.size=Vector2(1220,250)
 layer.add_child(palette)
 var column:=VBoxContainer.new()
 palette.add_child(column)
 var text:=Label.new()
 text.text="ВСЕ 12 РЕАЛИЗОВАННЫХ ОПЕРАЦИЙ · ОДНО КАСАНИЕ ВЫБИРАЕТ · F ПРИМЕНЯЕТ"
 column.add_child(text)
 var grid:=GridContainer.new()
 grid.columns=4
 column.add_child(grid)
 for action in RULES.OPERATIONS:
  var short_names: Dictionary={"cut":"ПОРЕЗ","step":"ПРОСТРАНСТВЕННЫЙ ШАГ","snare":"УДЕРЖАНИЕ","impulse":"ИМПУЛЬС","dash":"КИНЕТИЧЕСКИЙ РЫВОК","reflect":"ОТРАЖЕНИЕ","toggle":"ПЕРЕКЛЮЧИТЬ УСТРОЙСТВО","repair":"РЕМОНТ","jam":"ОСТАНОВИТЬ УСТРОЙСТВО","barrier":"БАРЬЕР","guard":"ЩИТ ГЕРОЯ","dampen":"ПОГАСИТЬ ИМПУЛЬС"}
  var card:=button(short_names[action],choose.bind(action),grid)
  card.custom_minimum_size.x=285
 button("ГРОМОВАЯ КАТАНА · 3 ЦЕЛИ",choose_thunder,column)
 button("ИСХОДНЫЙ ПОРЕЗ",choose_legacy,column)
 button("ЗАКРЫТЬ",func(): palette.hide(),column)
 palette.hide()

func choose_bridge() -> void:
 stand_up()
 runtime.cancel_preparation()
 hero.thunder.cancel()
 hero.combat.strike_pending=false
 hero.combat.spatial_cut_pending=false
 hero.combat.preparing_spatial=false
 runtime.test_config={"action":"lum_bridge","target":"world","activation":"press"}
 runtime.selected=0
 chosen="Люм-мост · ПРОТОТИП"
 palette.hide()
 runtime.notify("Прыгните, повернитесь к свободному месту и нажмите F / СПОСОБНОСТЬ · опора 190 px на 4 сек · 20 заряда только с расходом")

func choose_thunder() -> void:
 stand_up()
 runtime.cancel_preparation()
 hero.thunder.cancel()
 runtime.test_config={"action":"thunder_katana","target":"enemy","activation":"press"}
 runtime.selected=0
 chosen="Громовая катана"
 palette.hide()
 runtime.notify("Подойдите к врагам на 260 px · F / СПОСОБНОСТЬ · 45 урона · перезарядка 1 с")

func choose(action: String) -> void:
 hero.thunder.cancel()
 stand_up()
 runtime.cancel_preparation()
 hero.combat.strike_pending=false
 hero.combat.spatial_cut_pending=false
 hero.combat.preparing_spatial=false
 var config:=RULES.default_config()
 var op: Dictionary=RULES.OPERATIONS[action]
 config.principle=op.principle
 config.action=action
 config.target=op.targets[0]
 config.form=op.forms[0]
 config.range=3
 config.power=2
 if action in ["snare","dampen"]: config.form="sphere"
 if action=="dampen": config.target="projectile"
 runtime.test_config=config
 runtime.selected=0
 chosen=str(op.name)
 palette.hide()
 runtime.notify("%s · %s" % [chosen,RULES.TEST_HINTS.get(action,"F — применить")])

func choose_legacy() -> void:
 hero.thunder.cancel()
 runtime.cancel_preparation()
 runtime.test_config={}
 runtime.selected=-1
 chosen="Исходный порез"
 palette.hide()

func toggle_resource() -> void:
 hero.developer_unlimited=not hero.developer_unlimited
 unlimited_button.text="РАСХОД: ВЫКЛ" if hero.developer_unlimited else "РАСХОД: ВКЛ"
 LumManager.set_charge(100)
 runtime.trial_charge=100

func toggle_damage() -> void:
 hero.developer_invulnerable=not hero.developer_invulnerable
 damage_button.text="УРОН ГЕРОЮ: ВЫКЛ" if hero.developer_invulnerable else "УРОН ГЕРОЮ: ВКЛ"

func reset_hero() -> void:
 stand_up()
 runtime.clear_effects()
 city.room_manager._settle_player()
 hero.restore_at_checkpoint()
 hero.global_position=room.get_node("EntrySpawn").global_position
 hero.movement.facing=1
 hero.combat.attack_cooldown=0
 hero.neon.dash_cooldown=0
 runtime.cooldown=0
 LumManager.set_charge(100)
 runtime.trial_charge=100
 InputContextManager.set_context(InputContextManager.Context.GAMEPLAY)

func reset_targets() -> void:
 runtime.clear_effects()
 room.reset_targets()
 LumManager.set_charge(100)
 runtime.trial_charge=100

func toggle_seat() -> void:
 if seated:
  stand_up()
  return
 if hero.global_position.distance_to(room.to_global(Vector2(265,474)))>65:
  runtime.notify("Для сидения подойдите к стулу слева")
  return
 city.room_manager._settle_player()
 InputContextManager.set_context(InputContextManager.Context.STORY)
 seated=true
 hero.global_position=room.to_global(Vector2(265,474))
 hero.movement.facing=1
 hero.sprite.hide()
 seat_pose=preload("res://scripts/interior/seated_pose.gd").new()
 hero.add_child(seat_pose)

func stand_up() -> void:
 if not seated: return
 seated=false
 if is_instance_valid(seat_pose): seat_pose.queue_free()
 hero.sprite.show()
 InputContextManager.set_context(InputContextManager.Context.GAMEPLAY)

func toggle_firing() -> void:
 firing=not firing
 firing_button.text="СНАРЯДЫ: ВКЛ" if firing else "СНАРЯДЫ: ВЫКЛ"
 shot_left=0

func launch_projectile() -> void:
 if not InputContextManager.gameplay_enabled(): return
 var projectile:=preload("res://scripts/testing/test_projectile.gd").new()
 projectile.runtime=runtime
 room.add_child(projectile)
 projectile.position=Vector2(minf(930,room.to_local(hero.global_position).x+260),hero.global_position.y-30)
 projectile.impulse_x=-220
 room.objects.append(projectile)
