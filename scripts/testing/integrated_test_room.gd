extends "res://scripts/testing/hero_test.gd"

var active:=false
var city_mode:=false
var reload_after_city_exit:=true
var suspended_story:Array[Dictionary]=[]
var snapshot: Dictionary={}
var ui_layer: CanvasLayer
var launcher: Button
var feedback_panel: PanelContainer
var feedback_text: TextEdit
var feedback_copy: Button
var feedback_close: Button
var feedback_context:=0
var latest_feedback:=""
var tuning_panel: PanelContainer
var tuning_labels: Dictionary={}
var feedback_state: Dictionary={}
var feedback_previous_lock:=false

func _ready() -> void:
 pass # Reuse the harness UI/actions; never create another City or Player.

func setup(level: Node2D, player: Player2D) -> void:
 city=level
 hero=player
 runtime=city.ability_runtime
 room=city.room_manager.rooms.hero_test
 build_ui()
 for child in get_children():
  if child is CanvasLayer: ui_layer=child
 ui_layer.hide()
 var return_button:=button("ВЕРНУТЬСЯ В ИГРУ",leave_test,ui_layer)
 return_button.position=Vector2(1010,16)
 return_button.size=Vector2(180,44)
 return_button.text="ВЕРНУТЬСЯ В ИГРУ"
 var notes:=button("ЗАМЕЧАНИЕ СТРОИТЕЛЮ",open_feedback,ui_layer)
 notes.position=Vector2(760,16)
 notes.size=Vector2(240,44)
 var tune:=button("НАСТРОЙКИ ДВИЖЕНИЯ",func():
  palette.hide()
  tuning_panel.visible=not tuning_panel.visible,ui_layer)
 tune.position=Vector2(480,16)
 tune.size=Vector2(270,44)
 _build_feedback()
 _build_tuning()
 var access:=CanvasLayer.new()
 access.layer=45
 add_child(access)
 launcher=Button.new()
 launcher.text="ТЕСТ"
 launcher.position=Vector2(1184,72)
 launcher.size=Vector2(78,34)
 launcher.add_theme_font_size_override("font_size",13)
 launcher.focus_mode=Control.FOCUS_NONE
 launcher.pressed.connect(enter_test)
 access.add_child(launcher)

func _process(delta: float) -> void:
 if hero==null or launcher==null: return
 launcher.visible=not active and InputContextManager.movement_enabled() and hero.is_on_floor() and not hero.dead
 if active:
  if palette.visible: tuning_panel.hide()
  super(delta)
  if advanced_row!=null: advanced_row.visible=tuning_panel.visible
  var equipped: Dictionary=runtime.equipped()
  var target: String=str(equipped.get("target","enemy"))
  action_label.text=("F: %s · %s" % [chosen,RULES.LABELS.get(target,target)]) if tuning_panel.visible else ("F: "+chosen)
  for key in tuning_labels:
   tuning_labels[key].text="%s: %.2f" % [{"run_speed":"Скорость бега","jump_velocity":"Сила прыжка","ground_friction":"Торможение","crouch_speed_factor":"Скорость приседа"}[key],absf(_tuning_value(key))]

func _input(event: InputEvent) -> void:
 if launcher==null: return
 if not active:
  if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_F8:
   enter_test()
   get_viewport().set_input_as_handled()
  elif event is InputEventScreenTouch and event.pressed and launcher.visible and launcher.get_global_rect().has_point(event.position):
   enter_test()
   get_viewport().set_input_as_handled()
  return
 if feedback_panel.visible:
  if event is InputEventKey and event.pressed and event.physical_keycode==KEY_ESCAPE:
   close_feedback()
   get_viewport().set_input_as_handled()
  elif event is InputEventScreenTouch and event.pressed:
   for item in [feedback_copy,feedback_close]:
    if item.get_global_rect().has_point(event.position):
     item.pressed.emit()
     get_viewport().set_input_as_handled()
  return # TextEdit receives normal keyboard and GUI touch events.
 super(event)

func enter_test() -> void:
 if active or hero.dead or not hero.is_on_floor() or not InputContextManager.movement_enabled(): return
 var rm: RoomManager=city.room_manager
 rm.persist_position()
 snapshot={"save":SaveManager.state.duplicate(true),"position":hero.global_position,"facing":hero.movement.facing,"room":rm.room_id,"ammo":hero.weapon.ammo,"injured":hero.injured_mode,"dead":hero.dead,"dev":hero.developer_test_mode,"unlimited":hero.developer_unlimited,"invulnerable":hero.developer_invulnerable,"selected":runtime.selected,"test_config":runtime.test_config.duplicate(true),"tuning":_tuning_snapshot(),"hud":city.hud.visible,"objective":city.objective.visible,"room_ui":rm.ui_layer.visible,"lab_layer":city.tattoo_lab.layer.visible,"lab_process":city.tattoo_lab.is_processing(),"lab_input":city.tattoo_lab.is_processing_input()}
 snapshot["camera_limits"]=[rm.camera.limit_left,rm.camera.limit_top,rm.camera.limit_right,rm.camera.limit_bottom]
 snapshot["aurora_alert"]=AuroraDirector.alert_level
 snapshot["aurora_lockdown"]=AuroraDirector.lockdown
 snapshot["checkpoint"]=GameManager.checkpoint
 snapshot["level_complete"]=GameManager.level_complete
 SaveManager.test_session_active=true
 SaveManager.state=SaveManager.state.duplicate(true)
 SaveManager.set_value("lab_principles",["space","kinetic","mechanics","protection"])
 LumManager.state=LumManager.LumState.COOPERATIVE
 LumManager.set_charge(100)
 hero.developer_test_mode=true
 hero.developer_unlimited=true
 hero.developer_invulnerable=true
 hero.dead=false
 hero.set_injured(false)
 active=true
 rm.enter_room("hero_test")
 hero.movement.facing=1
 hero.weapon.force_reload()
 runtime.selected=-1
 runtime.test_config={}
 chosen="Исходный порез"
 runtime.cooldown=0
 firing=false
 unlimited_button.text="РАСХОД: ВЫКЛ"
 damage_button.text="УРОН ГЕРОЮ: ВЫКЛ"
 firing_button.text="СНАРЯДЫ: ВЫКЛ"
 room.reset_targets()
 _load_tuning()
 city.tattoo_lab.set_process(false)
 city.tattoo_lab.set_process_input(false)
 city.tattoo_lab.layer.hide()
 city.hud.hide()
 city.objective.hide()
 rm.ui_layer.hide()
 ui_layer.show()
 launcher.hide()

func enter_city_test(spawn: Vector2) -> void:
 if active: return
 enter_test()
 if not active: return
 active=false
 city.room_manager.exit_room()
 active=true
 city_mode=true
 world_camera=true
 hero.global_position=spawn
 hero.velocity=Vector2.ZERO
 var camera:Camera2D=hero.get_node("Camera2D")
 camera.limit_right=18500
 camera.limit_top=-2000
 camera.limit_bottom=1000
 camera.reset_smoothing()
 suspended_story.clear()
 for child in city.get_children():
  if "story" in child.name.to_lower():
   suspended_story.append({"node":child,"mode":child.process_mode})
   child.process_mode=Node.PROCESS_MODE_DISABLED
 city.hud.hide()
 city.objective.hide()
 city.room_manager.ui_layer.show()

func reset_hero() -> void:
 if city_mode:
  city.sandbox_controller.reset_hero()
 else: super()

func reset_targets() -> void:
 if city_mode:
  city.sandbox_controller.reset_targets()
 else: super()

func launch_projectile() -> void:
 if city_mode:
  if not city.room_manager.inside: city.sandbox_controller.launch_projectile()
 else: super()

func toggle_seat() -> void:
 if city_mode:
  runtime.notify("Сидение проверяется в лапшичной или в тестовой комнате")
 else: super()

func leave_test() -> void:
 if not active: return
 if city.sandbox_controller!=null: city.sandbox_controller.clear_targets()
 var was_city:=city_mode
 city_mode=false
 world_camera=false
 close_feedback()
 stand_up()
 firing=false
 for item in room.objects:
  if is_instance_valid(item) and item.kind=="projectile": item.queue_free()
 runtime.clear_effects()
 NeonLineManager.clear_lines()
 city.room_manager._settle_player()
 palette.hide()
 tuning_panel.hide()
 ui_layer.hide()
 active=false # Transition guard now permits the return.
 var restored: Dictionary=snapshot.save.duplicate(true)
 var source:=str(snapshot.room)
 if source=="city": city.room_manager.exit_room()
 else: city.room_manager.enter_room(source)
 if snapshot.has("camera_limits"):
  var limits:Array=snapshot.camera_limits
  var cam:Camera2D=hero.get_node("Camera2D")
  cam.limit_left=limits[0]
  cam.limit_top=limits[1]
  cam.limit_right=limits[2]
  cam.limit_bottom=limits[3]
  cam.reset_smoothing()
 SaveManager.state=restored
 LumManager._load_saved_state()
 NarrativeStateManager._load_saved_state()
 DistrictStateManager.load_from_save()
 LightNetworkManager.apply_district_state(DistrictStateManager.grid_state)
 hero.developer_test_mode=snapshot.dev
 hero.developer_unlimited=snapshot.unlimited
 hero.developer_invulnerable=snapshot.invulnerable
 hero.dead=snapshot.dead
 hero.set_injured(snapshot.injured)
 hero.weapon.ammo=snapshot.ammo
 hero.weapon.ammo_changed.emit(hero.weapon.ammo,hero.weapon.magazine_size)
 hero.global_position=snapshot.position
 hero.velocity=Vector2.ZERO
 hero.movement.facing=snapshot.facing
 runtime.selected=snapshot.selected
 runtime.test_config=snapshot.test_config.duplicate(true)
 _apply_tuning(snapshot.tuning)
 city.tattoo_lab.set_process(snapshot.lab_process)
 city.tattoo_lab.set_process_input(snapshot.lab_input)
 city.tattoo_lab.layer.visible=snapshot.lab_layer
 city.hud.visible=snapshot.hud
 city.objective.visible=snapshot.objective
 city.room_manager.ui_layer.visible=snapshot.room_ui
 GameManager.checkpoint=snapshot.get("checkpoint",GameManager.checkpoint)
 GameManager.level_complete=snapshot.get("level_complete",false)
 AuroraDirector.set_alert(float(snapshot.get("aurora_alert",0)))
 AuroraDirector.set_lockdown(bool(snapshot.get("aurora_lockdown",false)))
 for entry in suspended_story:
  if is_instance_valid(entry.node): entry.node.process_mode=entry.mode
 suspended_story.clear()
 city.room_manager.sandbox_return_position=Vector2.INF
 if city.get_node_or_null("WorldStateStore")!=null: city.get_node("WorldStateStore").restore(true)
 SaveManager.test_session_active=false
 SaveManager.save_game()
 snapshot={}
 if was_city and reload_after_city_exit: get_tree().call_deferred("reload_current_scene")

func _build_feedback() -> void:
 feedback_panel=PanelContainer.new()
 feedback_panel.position=Vector2(80,90)
 feedback_panel.size=Vector2(1120,510)
 ui_layer.add_child(feedback_panel)
 var column:=VBoxContainer.new()
 feedback_panel.add_child(column)
 var label:=Label.new()
 label.text="ЗАМЕЧАНИЕ СТРОИТЕЛЮ · Опиши действие, ожидаемый результат и проблему.\nТекст + состояние можно скопировать и отправить в наш чат. Агент не наблюдает iPad автоматически."
 column.add_child(label)
 feedback_text=TextEdit.new()
 feedback_text.placeholder_text="Например: держу приседание и веду стик вправо — герой неожиданно встаёт…"
 feedback_text.custom_minimum_size=Vector2(1000,280)
 column.add_child(feedback_text)
 feedback_copy=Button.new()
 feedback_copy.text="СОХРАНИТЬ И СКОПИРОВАТЬ ОТЧЁТ"
 feedback_copy.custom_minimum_size.y=48
 feedback_copy.pressed.connect(capture_feedback)
 column.add_child(feedback_copy)
 feedback_close=Button.new()
 feedback_close.text="ВЕРНУТЬСЯ К ТЕСТУ"
 feedback_close.custom_minimum_size.y=48
 feedback_close.pressed.connect(close_feedback)
 column.add_child(feedback_close)
 feedback_panel.hide()

func open_feedback() -> void:
 if not active or feedback_panel.visible: return
 feedback_copy.text="СОХРАНИТЬ И СКОПИРОВАТЬ ОТЧЁТ"
 palette.hide()
 tuning_panel.hide()
 feedback_context=InputContextManager.context
 feedback_state={"state":hero.state_name(),"position":str(room.to_local(hero.global_position)),"velocity":str(hero.velocity),"crouch":hero.crouch.is_crouching,"config":runtime.equipped()}
 feedback_previous_lock=hero.animation_preview_locked
 hero.animation_preview_locked=true
 city.room_manager._settle_player()
 runtime.cancel_preparation()
 InputContextManager.set_context(InputContextManager.Context.STORY)
 feedback_panel.show()
 feedback_text.grab_focus()

func close_feedback() -> void:
 if feedback_panel==null or not feedback_panel.visible: return
 feedback_panel.hide()
 feedback_text.release_focus()
 hero.animation_preview_locked=feedback_previous_lock
 InputContextManager.set_context(feedback_context)

func capture_feedback() -> void:
 var record:={"build":"MECHANICS-011","time_utc":Time.get_datetime_string_from_system(true),"comment":feedback_text.text,"captured_context":feedback_state,"room":city.room_manager.room_id,"player_state":hero.state_name(),"position":str(room.to_local(hero.global_position)),"facing":hero.movement.facing,"crouch":hero.crouch.is_crouching,"selected_ability":chosen,"config":runtime.equipped(),"unlimited":hero.developer_unlimited,"damage_enabled":not hero.developer_invulnerable,"tuning":_tuning_snapshot()}
 latest_feedback=JSON.stringify(record,"  ")
 var file:=FileAccess.open("user://builder_feedback_latest.json",FileAccess.WRITE)
 if file!=null: file.store_string(latest_feedback)
 var history_path:="user://builder_feedback_history.jsonl"
 var history:=FileAccess.open(history_path,FileAccess.READ_WRITE if FileAccess.file_exists(history_path) else FileAccess.WRITE)
 if history!=null:
  history.seek_end()
  history.store_line(JSON.stringify(record))
 if DisplayServer.get_name()!="headless": DisplayServer.clipboard_set(latest_feedback)
 feedback_copy.text="ОТЧЁТ СОХРАНЁН И СКОПИРОВАН · ВСТАВЬ В ЧАТ"

func _build_tuning() -> void:
 tuning_panel=PanelContainer.new()
 tuning_panel.position=Vector2(260,270)
 tuning_panel.size=Vector2(800,280)
 ui_layer.add_child(tuning_panel)
 var column:=VBoxContainer.new()
 tuning_panel.add_child(column)
 for key in ["run_speed","jump_velocity","ground_friction","crouch_speed_factor"]:
  var row:=HBoxContainer.new()
  column.add_child(row)
  tuning_labels[key]=Label.new()
  tuning_labels[key].custom_minimum_size=Vector2(470,44)
  row.add_child(tuning_labels[key])
  var minus:=button("−",adjust_tuning.bind(key,-1),row)
  var plus:=button("+",adjust_tuning.bind(key,1),row)
  minus.custom_minimum_size.x=80
  plus.custom_minimum_size.x=80
 button("ЗАКРЫТЬ НАСТРОЙКИ",func(): tuning_panel.hide(),column)
 tuning_panel.hide()

func _tuning_value(key: String) -> float:
 return float(hero.acrobatics.get(key)) if key=="jump_velocity" else float(hero.movement.get(key))

func _tuning_snapshot() -> Dictionary:
 var result: Dictionary={}
 for key in ["run_speed","jump_velocity","ground_friction","crouch_speed_factor"]: result[key]=_tuning_value(key)
 return result

func _apply_tuning(values: Dictionary) -> void:
 for key in values:
  if key=="jump_velocity": hero.acrobatics.set(key,float(values[key]))
  else: hero.movement.set(key,float(values[key]))

func adjust_tuning(key: String, direction: int) -> void:
 var step: float={"run_speed":15.0,"jump_velocity":-25.0,"ground_friction":150.0,"crouch_speed_factor":0.05}[key]
 var bounds: Vector2={"run_speed":Vector2(90,600),"jump_velocity":Vector2(-1100,-200),"ground_friction":Vector2(300,6000),"crouch_speed_factor":Vector2(0.15,0.9)}[key]
 var values:=_tuning_snapshot()
 values[key]=clampf(float(values[key])+step*direction,bounds.x,bounds.y)
 _apply_tuning(values)
 var file:=FileAccess.open("user://test_room_tuning.json",FileAccess.WRITE)
 if file!=null: file.store_string(JSON.stringify(values))

func _load_tuning() -> void:
 if not FileAccess.file_exists("user://test_room_tuning.json"): return
 var data: Variant=JSON.parse_string(FileAccess.get_file_as_string("user://test_room_tuning.json"))
 if data is Dictionary:
  for key in _tuning_snapshot():
   if data.has(key) and (data[key] is float or data[key] is int) and is_finite(float(data[key])):
    var value: float=float(data[key])
    var limits: Vector2={"run_speed":Vector2(90,600),"jump_velocity":Vector2(-1100,-200),"ground_friction":Vector2(300,6000),"crouch_speed_factor":Vector2(0.15,0.9)}[key]
    _apply_tuning({key:clampf(value,limits.x,limits.y)})

func _exit_tree() -> void:
 if active and snapshot.has("save"):
  SaveManager.state=snapshot.save.duplicate(true)
  SaveManager.test_session_active=false
  LumManager.state=int(SaveManager.get_value("lum_state",0)) as LumManager.LumState
  LumManager.local_charge=float(SaveManager.get_value("lum_charge",0))
  LumManager.influence=float(SaveManager.get_value("lum_influence",0))
