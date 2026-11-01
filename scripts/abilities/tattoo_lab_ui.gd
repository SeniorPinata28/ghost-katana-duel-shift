extends Node

const RULES=preload("res://scripts/abilities/ability_rules.gd")
var city: Node2D
var hero: Player2D
var runtime: LumAbilityRuntime
var lab_open:=false
var previous_context:=0
var config:=RULES.default_config()
var blueprint_id:=""
var version:=0
var install_slot:=0
var layer: CanvasLayer
var panel: PanelContainer
var column: VBoxContainer
var result: Label
var notice: Label
var hud: Label
var entry: Button
var reset_button: Button
var slot_buttons: Array[Button]=[]
var buttons: Array[Button]=[]
var fields: Dictionary={}
var slot_box: HBoxContainer
var slot_toggle: Button
var slot_bar_open := false
var current_feedback:=""
var design_preview: Control
var cooldown:=0.0
var touch_block:=false
var scroll: ScrollContainer
var scroll_touch:=-1
var scroll_start:=Vector2.ZERO
var scroll_dragged:=false
var touch_candidate: Button
var suppress_mouse_left:=0.0

func setup(level: Node2D, player: Player2D, executor: LumAbilityRuntime) -> void:
 city=level
 hero=player
 runtime=executor
 process_priority=-110
 _build()
 get_viewport().size_changed.connect(_resize)
 TattooManager.blueprints_changed.connect(_refresh)
 city.room_manager.room_transitioned.connect(func(_a,_b): close_lab())
 SaveManager.game_loaded.connect(close_lab)
 _refresh()

func near_studio() -> bool:
 return city.studio_station.near_studio()

func _process(delta: float) -> void:
 cooldown=maxf(0,cooldown-delta)
 suppress_mouse_left=maxf(0,suppress_mouse_left-delta)
 entry.visible=not lab_open and near_studio() and InputContextManager.movement_enabled()
 var in_arena: bool=city.room_manager.room_id in ["lab","yard"]
 reset_button.visible=in_arena and not lab_open and InputContextManager.gameplay_enabled()
 slot_toggle.visible=not lab_open and InputContextManager.gameplay_enabled()
 slot_toggle.text="СХЕМЫ ▴" if slot_bar_open else "СХЕМЫ"
 slot_box.visible=not lab_open and slot_bar_open and InputContextManager.gameplay_enabled()
 hud.visible=false
 if lab_open and Input.is_action_just_pressed("ui_cancel"): close_lab()

func _input(event: InputEvent) -> void:
 if event is InputEventKey and event.pressed and not event.echo:
  if event.physical_keycode==KEY_T and not lab_open:
   open_lab()
   get_viewport().set_input_as_handled()
  elif not lab_open and InputContextManager.gameplay_enabled() and event.physical_keycode in [KEY_0,KEY_1,KEY_2,KEY_3]:
   select_slot(int(event.physical_keycode)-int(KEY_1))
   get_viewport().set_input_as_handled()
 if event is InputEventScreenDrag and event.index==scroll_touch and lab_open:
  if event.position.distance_to(scroll_start)>12: scroll_dragged=true
  if scroll_dragged: scroll.scroll_vertical-=int(event.relative.y)
  get_viewport().set_input_as_handled()
  return
 if event is InputEventScreenTouch:
  if not event.pressed:
   if event.index==scroll_touch:
    var activate: Button=touch_candidate
    var dragged:=scroll_dragged
    scroll_touch=-1
    touch_candidate=null
    suppress_mouse_left=0.5
    if not dragged and is_instance_valid(activate) and _point_visible(activate,event.position) and cooldown<=0:
     cooldown=0.18
     activate.pressed.emit()
    get_viewport().set_input_as_handled()
   touch_block=false
   return
  if lab_open and scroll.get_global_rect().has_point(event.position):
   scroll_touch=event.index
   scroll_start=event.position
   scroll_dragged=false
   touch_candidate=null
   suppress_mouse_left=0.5
   for button in buttons:
    if is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled and _point_visible(button,event.position):
     touch_candidate=button
     break
   get_viewport().set_input_as_handled()
   return
  for button in buttons:
   if is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled and _point_visible(button,event.position):
    if cooldown<=0:
     cooldown=0.18
     touch_block=true
     suppress_mouse_left=0.5
     button.pressed.emit()
    get_viewport().set_input_as_handled()
    return
 if event is InputEventMouseButton and event.device==InputEvent.DEVICE_ID_EMULATION and (lab_open or touch_block or suppress_mouse_left>0): get_viewport().set_input_as_handled()

func toggle_slot_bar() -> void:
 slot_bar_open=not slot_bar_open

func select_slot(slot: int) -> void:
 runtime.cancel_preparation()
 runtime.selected=slot if slot>=0 and slot<=2 and not TattooManager.slot_config(slot).is_empty() else -1
 _refresh()

func open_lab() -> void:
 if lab_open or not near_studio() or not InputContextManager.movement_enabled(): return
 city.studio_station.force_close()
 city.room_manager._settle_player()
 runtime.cancel_preparation()
 previous_context=InputContextManager.context
 InputContextManager.set_context(InputContextManager.Context.STORY)
 lab_open=true
 panel.show()
 current_feedback="Соберите собственную схему. Рисунок не увеличивает силу сам по себе."
 _refresh()

func close_lab() -> void:
 if not lab_open: return
 lab_open=false
 panel.hide()
 InputContextManager.set_context(previous_context)

func _button(text_value: String, callback: Callable, parent: Node) -> Button:
 var button:=Button.new()
 button.text=text_value
 button.custom_minimum_size=Vector2(0,46)
 button.add_theme_font_size_override("font_size",17)
 button.pressed.connect(callback)
 parent.add_child(button)
 buttons.append(button)
 return button

func _build() -> void:
 layer=CanvasLayer.new()
 layer.layer=40
 add_child(layer)
 entry=_button("T · TATTOO LAB",open_lab,layer)
 slot_toggle=_button("СХЕМЫ",toggle_slot_bar,layer)
 slot_toggle.position=Vector2(18,68)
 slot_toggle.custom_minimum_size=Vector2(104,34)
 slot_toggle.add_theme_font_size_override("font_size",13)
 hud=Label.new()
 hud.position=Vector2(24,120)
 hud.add_theme_font_size_override("font_size",14)
 hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
 layer.add_child(hud)
 var slots:=HBoxContainer.new()
 slot_box=slots
 slots.position=Vector2(132,68)
 layer.add_child(slots)
 for i in range(3): slot_buttons.append(_button("",select_slot.bind(i),slots))
 _button("0 · КАТАНА / ПОРЕЗ",select_slot.bind(-1),slots)
 reset_button=_button("СБРОСИТЬ ИСПЫТАНИЕ",reset_arena,layer)
 panel=PanelContainer.new()
 var style:=StyleBoxFlat.new()
 style.bg_color=Color("101a2b")
 style.border_color=Color("71d6ce")
 style.set_border_width_all(2)
 style.set_content_margin_all(14)
 panel.add_theme_stylebox_override("panel",style)
 layer.add_child(panel)
 var outer:=VBoxContainer.new()
 panel.add_child(outer)
 var title:=Label.new()
 title.text="NEON LUM · TATTOO LAB · ОДИНОЧНАЯ ИГРА"
 title.add_theme_font_size_override("font_size",22)
 outer.add_child(title)
 _button("ВЕРНУТЬСЯ В САЛОН · ESC",close_lab,outer)
 scroll=ScrollContainer.new()
 scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
 outer.add_child(scroll)
 column=VBoxContainer.new()
 column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 scroll.add_child(column)
 _button("ИССЛЕДОВАТЬ 4 ПРИНЦИПА ПОСЛЕ ПЕРВОГО ИСПЫТАНИЯ",research,column)
 var grid:=GridContainer.new()
 grid.columns=2
 column.add_child(grid)
 for key in ["principle","action","target","form","activation","modifier","zone","drawing","power","duration","range"]:
  var label:=Label.new()
  label.text={"principle":"Принцип","action":"Действие","target":"Цель","form":"Форма","activation":"Активация","modifier":"Модификатор","zone":"Зона тела","drawing":"Рисунок","power":"Мощность","duration":"Длительность","range":"Дальность"}[key]
  grid.add_child(label)
  var button:=_button("",cycle_field.bind(key),grid)
  button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  fields[key]=button
 design_preview=preload("res://scripts/abilities/tattoo_design_preview.gd").new()
 column.add_child(design_preview)
 result=Label.new()
 result.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 result.custom_minimum_size=Vector2(700,110)
 column.add_child(result)
 var row:=HBoxContainer.new()
 column.add_child(row)
 _button("НОВЫЙ ЧЕРТЁЖ",save_new,row)
 _button("СОХРАНИТЬ ВЕРСИЮ",save_version,row)
 _button("ОТКРЫТЬ ЧЕРТЁЖ / ВЕРСИЮ",cycle_blueprint,column)
 _button("СЛОТ НАНЕСЕНИЯ: ПЕРЕКЛЮЧИТЬ 1/2/3",cycle_install_slot,column)
 _button("НАНЕСТИ СОХРАНЁННУЮ ВЕРСИЮ",install,column)
 _button("ПОЛИГОН · ТЕСТОВЫЙ ЗАПАС 100",enter_training,column)
 notice=Label.new()
 notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 column.add_child(notice)
 var catalog:=Label.new()
 catalog.text="КАТАЛОГ ПРИНЦИПОВ\n"
 for key in RULES.PRINCIPLES:
  catalog.text+=RULES.PRINCIPLES[key]+(" — исполнение доступно\n" if key in ["space","kinetic","mechanics","protection"] else " — будущий модуль, запуск заблокирован\n")
 column.add_child(catalog)
 panel.hide()
 _resize()

func choices(key: String) -> Array:
 match key:
  "principle": return RULES.PRINCIPLES.keys()
  "action":
   var list: Array=[]
   for action in RULES.OPERATIONS:
    if RULES.OPERATIONS[action].principle==config.principle: list.append(action)
   return list
  "target": return ["self","enemy","movable","device","projectile","world"]
  "form": return ["point","beam","sphere"]
  "activation": return ["press","release"]
  "modifier": return ["none","delay","trap"]
  "zone": return RULES.ZONES
  "drawing": return RULES.DRAWINGS
 return [1,2,3]

func cycle_field(key: String) -> void:
 var list:=choices(key)
 if list.is_empty(): return
 var index:=list.find(config[key])
 config[key]=list[(index+1)%list.size()]
 if key=="principle":
  var actions:=choices("action")
  if not actions.is_empty(): config.action=actions[0]
 if key in ["principle","action"] and RULES.OPERATIONS.has(config.action) and RULES.OPERATIONS[config.action].principle==config.principle:
  config.target=RULES.OPERATIONS[config.action].targets[0]
  config.form=RULES.OPERATIONS[config.action].forms[0]
 _refresh()

func _refresh() -> void:
 if result==null: return
 design_preview.config=config
 design_preview.queue_redraw()
 for key in fields:
  var value: Variant=config[key]
  var label:=str(value)
  if key=="principle": label=str(RULES.PRINCIPLES.get(value,value))
  elif key=="action": label=str(RULES.OPERATIONS.get(value,{}).get("name",value))
  else: label=str(RULES.LABELS.get(value,value))
  fields[key].text=label+"  ›"
 var checked:=RULES.compile(config,TattooManager.lab_principles())
 result.text=(str(checked.description)+"\nСтоимость %d · сложность %d/10 · три рисунка вместе ≤24\nДальность %d px · время %.1f с · урон %d (только для границы)" % [checked.cost,checked.load,checked.reach,checked.seconds,checked.damage]) if checked.ok else "НЕ ДОПУСТИМО:\n"+"\n".join(checked.errors)
 notice.text=current_feedback+"\nЧертёж: %s · версия %d · слот %d\nИзменение рисунка не меняет урон. Перенанесение бесплатно.\nT — открыть у стола; Tab / Shift+Tab и Enter — кнопки." % [blueprint_id if blueprint_id!="" else "не сохранён",version,install_slot+1]
 for i in slot_buttons.size():
  var c:=TattooManager.slot_config(i)
  slot_buttons[i].text="%d · %s%s" % [i+1,str(RULES.OPERATIONS.get(c.get("action",""),{}).get("name","ПУСТО")).left(18)," ✓" if runtime.selected==i else ""]

func research() -> void:
 current_feedback="Открыты пространство, кинетика, механика и защита. Это экспериментальные схемы, не разгадка происхождения Люма." if TattooManager.research_lab(self) else "Сначала установите связь с Люмом, нанесите первый рисунок и испытайте его на уличной мишени."
 _refresh()

func save_new() -> void:
 var saved:=TattooManager.save_blueprint(config,self)
 if saved.ok:
  blueprint_id=saved.id
  version=saved.version
 current_feedback="Чертёж сохранён" if saved.ok else "; ".join(saved.errors)
 _refresh()

func save_version() -> void:
 if blueprint_id.is_empty():
  current_feedback="Сначала создайте новый чертёж"
 else:
  var saved:=TattooManager.save_blueprint(config,self,blueprint_id)
  if saved.ok: version=saved.version
  current_feedback="Добавлена версия; установленные рисунки сохраняют прежнюю версию до перенанесения" if saved.ok else "; ".join(saved.errors)
 _refresh()

func cycle_blueprint() -> void:
 var refs: Array=[]
 for item in TattooManager.blueprints():
  for v in item.versions.size(): refs.append({"id":item.id,"version":v+1})
 if refs.is_empty():
  current_feedback="Чертежей пока нет"
 else:
  var index:=-1
  for i in refs.size():
   if refs[i].id==blueprint_id and refs[i].version==version: index=i
  var ref: Dictionary=refs[(index+1)%refs.size()]
  blueprint_id=ref.id
  version=ref.version
  config=TattooManager.blueprint_config(blueprint_id,version)
  current_feedback="Версия открыта для просмотра и повторного нанесения"
 _refresh()

func cycle_install_slot() -> void:
 install_slot=(install_slot+1)%3
 _refresh()

func install() -> void:
 if config!=TattooManager.blueprint_config(blueprint_id,version):
  current_feedback="Сначала сохраните изменения новой версией"
 else:
  var outcome:=TattooManager.install_blueprint(blueprint_id,version,install_slot,self)
  current_feedback="Рисунок нанесён. Выберите слот %d и нажмите F в городе или на полигоне." % (install_slot+1) if outcome.ok else "; ".join(outcome.errors)
 _refresh()

func enter_training() -> void:
 if not LumManager.has_neon_access() or TattooManager.lab_principles().is_empty():
  current_feedback="Сначала исследуйте принципы"
  _refresh()
  return
 close_lab()
 city.room_manager.enter_room("lab")

func reset_arena() -> void:
 if city.room_manager.room_id not in ["lab","yard"]: return
 city.room_manager.room.reset_arena()
 runtime.notify("Испытание сброшено"+("; учебный запас восстановлен" if runtime.sandbox() else "; сюжетный заряд не восстанавливается"))

func _resize() -> void:
 var size:=get_viewport().get_visible_rect().size
 panel.position=Vector2(28,20)
 panel.size=Vector2(size.x-56,size.y-40)
 entry.position=Vector2(size.x-255,120)
 entry.size=Vector2(230,52)
 reset_button.position=Vector2(size.x-310,220)
 reset_button.size=Vector2(285,48)

func _point_visible(button: Button, point: Vector2) -> bool:
 if not button.get_global_rect().has_point(point): return false
 var parent:=button.get_parent()
 while parent!=null:
  if parent is Control and parent.clip_contents and not parent.get_global_rect().has_point(point): return false
  parent=parent.get_parent()
 return true
