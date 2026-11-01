class_name TattooAbilityController
extends Node2D

const CLONE := preload("res://scripts/abilities/tattoo_clone.gd")
const WAVE := preload("res://scripts/abilities/tattoo_wave.gd")
const GRAVITY_ORB := preload("res://scripts/abilities/tattoo_gravity_orb.gd")
const CUT_TRACE := preload("res://scripts/abilities/tattoo_cut_trace.gd")
const DRAW_MAX_POINTS := 80
const DRAW_MIN_LENGTH := 42.0

var hero: Player2D
var city: Node2D
var selected_test_id := "katana"
var cut_points := PackedVector2Array()
var drawing_cut := false
var drawing_finger := -1
var pending_cut := false
var cut_preparation_left := 0.0
signal ability_activated(id: String)
var clones: Array[Node2D] = []
var portals: Array[Vector2] = []
var portal_cooldown := 0.0
var portal_body_cooldowns: Dictionary={}
var dash_followup_left := 0.0
var berserk := false
var vortex_active := false
var vortex_elapsed := 0.0
var vortex_items: Array[Node2D] = []
var vortex_was_frozen: Dictionary = {}
var cooldowns: Dictionary = {}
var status := ""
var status_left := 0.0

func setup(level: Node2D, player: Player2D) -> void:
    city = level
    hero = player
    hero.tattoo_abilities = self
    city.room_manager.room_transitioned.connect(_on_room_transition)
    SaveManager.game_loaded.connect(_on_loaded)
    hero.died.connect(_clear_transients)

func current_id() -> String:
    if hero != null and hero.developer_test_mode:
        return selected_test_id
    return TattooManager.selected_ability()

func available_ids() -> Array:
    if hero != null and hero.developer_test_mode: return TattooManager.ORDER.duplicate()
    var unlocked: Array=[]
    for id in TattooManager.ORDER:
        if TattooManager.can_use(id): unlocked.append(id)
    return unlocked

func cycle(step: int = 1) -> String:
    var ids := available_ids()
    if ids.is_empty():
        status = "Сначала нанесите татуировку в салоне"
        status_left = 2.0
        return ""
    if hero != null and hero.developer_test_mode:
        var index := ids.find(selected_test_id)
        selected_test_id = str(ids[posmod(index + step, ids.size())])
        status = _ability_label(selected_test_id)
        status_left = 2.0
        queue_redraw()
        return selected_test_id
    var id := TattooManager.cycle_ability(step)
    status = _ability_label(id)
    status_left = 2.0
    queue_redraw()
    return id

func activate_id(id: String) -> bool:
    if id.is_empty() or (not hero.developer_test_mode and not TattooManager.can_use(id)): return false
    if id != current_id():
        if hero.developer_test_mode: selected_test_id=id
        else: TattooManager.select_ability(id)
    return activate_selected()

func activate_selected() -> bool:
    var id := current_id()
    if id.is_empty() or (not hero.developer_test_mode and not TattooManager.can_use(id)):
        status = "Нет доступной татуировки"
        status_left = 2.0
        return false
    if not InputContextManager.gameplay_enabled() or hero.dead or hero.injured_mode: return false
    if float(cooldowns.get(id, 0.0)) > 0.0 and not (id == "berserk" and berserk) and not (id == "vortex" and vortex_active): return _fail("Способность перезаряжается")
    match id:
        "katana":
            var previous:=hero.combat.combo_index
            hero.combat.attack()
            return hero.combat.combo_index!=previous
        "dash":
            if hero.neon.dash_cooldown>0: return _fail("Рывок перезаряжается")
            hero.neon.dash()
            if hero.neon.dash_left > 0.0: dash_followup_left = 0.72
            return hero.neon.dash_left > 0.0
        "neon_wave": return _wave()
        "spatial_cut": return _cut_forward()
        "berserk": return _toggle_berserk()
        "clones": return _spawn_clone()
        "portals": return _place_portal()
        "gravity": return _spawn_gravity_orb()
        "thunder":
            if hero.thunder.try_activate(): return true
            return _fail(hero.thunder.last_error)
        "vortex": return _toggle_vortex()
    return false

func try_dash_followup() -> bool:
    if dash_followup_left<=0.0 or (not hero.developer_test_mode and not TattooManager.can_use("dash")): return false
    dash_followup_left=0.0
    hero.combat.combo_index=(hero.combat.combo_index%3)+1
    hero.combat.combo_reset_left=0.5
    hero.combat.attack_cooldown=0.30
    hero.combat.attack_active=0.36
    hero.animation.update_for_state(Player2D.State.KATANA_ATTACK,true)
    hero.combat._hit(Vector2(128,84),84.0,3)
    _confirm("РЫВОК · КОНТРАТАКА")
    return true

func _physics_process(delta: float) -> void:
    if hero.dead or hero.injured_mode or not InputContextManager.gameplay_enabled():
        _cancel_cut()
        if hero.dead or hero.injured_mode: _clear_transients()
        return
    if pending_cut:
        if hero.weapon.firing_active>0 or (hero.combat.attack_active>0 and not hero.combat.spatial_cut_pending): _cancel_cut()
        else:
            cut_preparation_left-=delta
            if cut_preparation_left<=0:
                _cancel_cut()
                var start:=hero.global_position+Vector2(hero.movement.facing*28,-34)
                _resolve_cut(PackedVector2Array([start,start+Vector2(hero.movement.facing*220,0)]))
    portal_cooldown = maxf(0.0, portal_cooldown - delta)
    for key in portal_body_cooldowns.keys():
        portal_body_cooldowns[key]=float(portal_body_cooldowns[key])-delta
        if portal_body_cooldowns[key]<=0: portal_body_cooldowns.erase(key)
    dash_followup_left = maxf(0.0, dash_followup_left - delta)
    for id in cooldowns.keys(): cooldowns[id] = maxf(0.0, float(cooldowns[id]) - delta)
    if InputContextManager.gameplay_enabled():
        if Input.is_action_just_pressed("tattoo_cycle"): cycle(1)
        if Input.is_action_just_pressed("tattoo_activate"): activate_selected()
        # The old F action remains the desktop shortcut for a straight cut.
        if Input.is_action_just_pressed("spatial_cut") and _runtime_slot_unused() and hero.has_tattoo_ability("spatial_cut"): _cut_forward()
    if vortex_active: _vortex_tick(delta)
    if not portals.is_empty() and portal_cooldown <= 0.0: _portal_tick()
    if drawing_cut: queue_redraw()

func _runtime_slot_unused() -> bool:
    var runtime := hero.get_meta("lum_runtime", null) as Node
    return runtime == null or int(runtime.get("selected")) < 0

func _cost(id: String) -> float:
    return float(TattooManager.CATALOG.get(id, {}).get("cost", 0.0))

func _pay(id: String) -> bool:
    var cost := _cost(id)
    if cost <= 0.0 or (hero.developer_test_mode and hero.developer_unlimited): return true
    if LumManager.local_charge < cost:
        status = "Недостаточно заряда: нужно %d" % int(cost)
        status_left = 2.2
        return false
    if not LumManager.spend_charge(cost): return false
    SaveManager.save_game()
    return true

func _cool(id: String, seconds: float) -> void:
    cooldowns[id] = seconds

func _fail(message: String) -> bool:
    status = message
    status_left = 2.0
    queue_redraw()
    return false

func _wave() -> bool:
    if not _pay("neon_wave"): return false
    var effect := WAVE.new()
    effect.setup(hero, hero.movement.facing, hero.neon.radius_multiplier(), hero.neon.damage_multiplier())
    city.add_child(effect)
    effect.global_position = hero.global_position + Vector2(0,-34)
    _cool("neon_wave", 0.75)
    _confirm("НЕОНОВАЯ ВОЛНА")
    return true

func _cut_forward() -> bool:
    if pending_cut or float(cooldowns.get("spatial_cut",0.0))>0 or hero.combat.attack_active>0 or hero.weapon.firing_active>0: return _fail("Дождитесь готовности")
    if not hero.can_afford_neon(_cost("spatial_cut")): return _fail("Недостаточно заряда: нужно 20")
    pending_cut=true
    cut_preparation_left=0.22
    hero.combat.preparing_spatial=true
    hero.combat.cut_facing=hero.movement.facing
    hero.combat.spatial_preparation_changed.emit(true)
    return true

func _cancel_cut() -> void:
    if pending_cut:
        hero.combat.preparing_spatial=false
        hero.combat.spatial_preparation_changed.emit(false)
    pending_cut=false
    cut_preparation_left=0.0

func _resolve_cut(points: PackedVector2Array) -> bool:
    if not InputContextManager.gameplay_enabled() or hero.dead or not hero.has_tattoo_ability("spatial_cut"): return false
    if float(cooldowns.get("spatial_cut",0.0))>0: return _fail("Разрез перезаряжается")
    if points.size()<2: return _fail("Линия слишком короткая")
    if points[0].distance_to(hero.global_position)>NeonLineManager.CONFIG.length*hero.neon.radius_multiplier()+68: return _fail("Линия слишком далеко")
    var total:=0.0
    for index in range(1,points.size()): total+=points[index-1].distance_to(points[index])
    if total<DRAW_MIN_LENGTH: return _fail("Линия слишком короткая")
    var line:=NeonLineManager.create_drawn_spatial_cut(points,hero)
    if line==null: return false
    _cool("spatial_cut",0.3)
    ability_activated.emit("spatial_cut")
    _confirm("ПРОСТРАНСТВЕННЫЙ РАЗРЕЗ")
    return true

func _point_segment_distance(point: Vector2, a: Vector2, b: Vector2) -> float:
    var line := b-a
    if line.length_squared() < 0.001: return point.distance_to(a)
    var t := clampf((point-a).dot(line)/line.length_squared(),0.0,1.0)
    return point.distance_to(a+line*t)

func _toggle_berserk() -> bool:
    if not berserk and not _pay("berserk"): return false
    berserk = not berserk
    if berserk: _cool("berserk",0.4)
    _confirm("БЕРСЕРК ВКЛЮЧЁН" if berserk else "БЕРСЕРК ОТКЛЮЧЁН")
    return true

func damage_multiplier() -> float:
    return 2.0 if berserk else 1.0

func _spawn_clone() -> bool:
    if not _pay("clones"): return false
    for index in range(clones.size()-1,-1,-1):
        if not is_instance_valid(clones[index]): clones.remove_at(index)
    var clone := CLONE.new()
    clone.source = hero
    clone.attack_damage = maxf(1.0,2.0*hero.neon.damage_multiplier()*damage_multiplier())
    city.add_child(clone)
    clone.global_position = hero.global_position + Vector2(-hero.movement.facing*28,-4)
    clones.append(clone)
    _cool("clones",1.0)
    _confirm("КЛОН СОЗДАН · активных %d" % clones.size())
    return true

func _place_portal() -> bool:
    if portals.size()==1:
        if hero.global_position.distance_to(portals[0])<80: return _fail("Второй портал должен быть дальше")
        portals.append(hero.global_position)
        _confirm("ПАРА ПОРТАЛОВ ГОТОВА")
    else:
        if not _pay("portals"): return false
        portals=[hero.global_position]
        _confirm("ПЕРВЫЙ ПОРТАЛ · разместите второй")
    queue_redraw()
    return true

func _portal_tick() -> void:
    if portals.size()!=2: return
    var bodies: Array=[hero]
    bodies.append_array(get_tree().get_nodes_in_group("gravity_objects"))
    bodies.append_array(get_tree().get_nodes_in_group("enemies"))
    var seen: Dictionary={}
    for body in bodies:
        if not body is PhysicsBody2D or not LumWorldInteraction.active(body) or seen.has(body.get_instance_id()): continue
        var id: int=body.get_instance_id()
        seen[id]=true
        if float(portal_body_cooldowns.get(id,0))>0: continue
        var speed: Vector2=body.linear_velocity if body is RigidBody2D else body.velocity
        if speed.length()<15: continue
        if body is RigidBody2D and (body.freeze or body.mass>40): continue
        for index in 2:
            if body.global_position.distance_to(portals[index])>26: continue
            var destination: Vector2=portals[1-index]+Vector2(0,-44)
            var query:=PhysicsShapeQueryParameters2D.new()
            var shape:=CapsuleShape2D.new()
            shape.radius=18
            shape.height=68 if body==hero else 52
            query.shape=shape
            query.transform=Transform2D(0,destination+Vector2(0,-32 if body==hero else -12))
            query.exclude=[body.get_rid()]
            if not body.get_world_2d().direct_space_state.intersect_shape(query).is_empty():
                portal_body_cooldowns[id]=0.4
                _fail("Выход портала заблокирован")
                break
            body.global_position=destination
            speed=speed.limit_length(700) # Transport preserves momentum, never amplifies a portal loop.
            if body is RigidBody2D: body.linear_velocity=speed
            else: body.velocity=speed
            portal_body_cooldowns[id]=0.6
            if body==hero: portal_cooldown=0.5
            _confirm("ПЕРЕХОД ЧЕРЕЗ ПОРТАЛ")
            break

func _spawn_gravity_orb() -> bool:
    if not _pay("gravity"): return false
    var orb := GRAVITY_ORB.new()
    orb.setup(hero,hero.movement.facing)
    city.add_child(orb)
    orb.global_position = hero.global_position + Vector2(hero.movement.facing*24,-34)
    _cool("gravity",1.1)
    _confirm("ГРАВИТАЦИОННАЯ СФЕРА")
    return true

func _toggle_vortex() -> bool:
    if not vortex_active:
        var compatible:=false
        for node in get_tree().get_nodes_in_group("gravity_objects")+get_tree().get_nodes_in_group("vortex_small_objects"):
            if LumWorldInteraction.active(node) and node is Node2D and node.global_position.distance_to(hero.global_position)<190.0 and LumWorldInteraction.visible_from(hero.global_position+Vector2(0,-32),node,hero): compatible=true; break
        if not compatible: return _fail("Рядом нет доступных подвижных предметов")
        if not _pay("vortex"): return false
    vortex_active = not vortex_active
    if vortex_active:
        vortex_elapsed = 0.0
        _cool("vortex",0.4)
        _confirm("ВИХРЬ ВКЛЮЧЁН")
    else:
        _release_vortex_items()
        _confirm("ВИХРЬ ВЫКЛЮЧЁН")
    return true

func _vortex_tick(delta: float) -> void:
    vortex_elapsed += delta
    var bodies := get_tree().get_nodes_in_group("vortex_small_objects")
    bodies.append_array(get_tree().get_nodes_in_group("gravity_objects"))
    for node in bodies:
        if not node is Node2D or not LumWorldInteraction.active(node) or not LumWorldInteraction.visible_from(hero.global_position+Vector2(0,-32),node,hero): continue
        var body := node as Node2D
        if not vortex_items.has(body) and vortex_items.size() < 8 and body.global_position.distance_to(hero.global_position) < 190.0:
            vortex_items.append(body)
            if body is RigidBody2D:
                vortex_was_frozen[body.get_instance_id()]={"kind":"rigid","freeze":body.freeze}
                body.freeze=true
            elif "vortex_held" in body:
                vortex_was_frozen[body.get_instance_id()]={"kind":"character","held":body.get("vortex_held"),"velocity":body.get("velocity")}
                body.set("vortex_held",true)
            else:
                vortex_items.erase(body)
    for i in range(vortex_items.size()-1,-1,-1):
        var body := vortex_items[i]
        if not is_instance_valid(body):
            vortex_items.remove_at(i)
            continue
        var angle := vortex_elapsed*3.8 + TAU*float(i)/maxf(1.0,float(vortex_items.size()))
        var desired:=hero.global_position+Vector2(cos(angle),sin(angle))*62.0+Vector2(0,-28)
        if body is PhysicsBody2D:
            var already_excepted: bool=hero in body.get_collision_exceptions()
            if not already_excepted: body.add_collision_exception_with(hero)
            body.move_and_collide(desired-body.global_position)
            if not already_excepted: body.remove_collision_exception_with(hero)
        else: body.global_position=desired

func _release_vortex_items() -> void:
    for body in vortex_items:
        if not is_instance_valid(body): continue
        var state: Dictionary=vortex_was_frozen.get(body.get_instance_id(),{})
        if state.get("kind")=="rigid":
            body.freeze=bool(state.get("freeze",false))
        elif state.get("kind")=="character":
            body.set("vortex_held",bool(state.get("held",false)))
            body.set("velocity",state.get("velocity",Vector2.ZERO))
    vortex_items.clear()
    vortex_was_frozen.clear()

func _input(event: InputEvent) -> void:
    if current_id() != "spatial_cut" or not InputContextManager.gameplay_enabled() or hero.dead: return
    var viewport_size := get_viewport().get_visible_rect().size
    if event is InputEventScreenTouch:
        if event.pressed and event.position.y < viewport_size.y*0.72 and not drawing_cut and not _touch_on_controls(event.position):
            cut_points.clear()
            var world_point: Vector2 = get_viewport().get_canvas_transform().affine_inverse()*event.position
            cut_points.append(world_point)
            drawing_cut = true
            drawing_finger=event.index
            get_viewport().set_input_as_handled()
        elif not event.pressed and drawing_cut and event.index==drawing_finger:
            drawing_cut = false
            if cut_points.size()>1: _resolve_cut(cut_points)
            cut_points.clear()
            queue_redraw()
            get_viewport().set_input_as_handled()
    elif event is InputEventScreenDrag and drawing_cut and event.index==drawing_finger and cut_points.size()<DRAW_MAX_POINTS:
        var world_point: Vector2 = get_viewport().get_canvas_transform().affine_inverse()*event.position
        if world_point.distance_to(cut_points[-1])>=7.0: cut_points.append(world_point)
        queue_redraw()
        get_viewport().set_input_as_handled()

func _on_room_transition(_from: String,to: String) -> void:
    if to != "city":
        _clear_transients()

func _on_loaded() -> void:
    _clear_transients()
    berserk = false

func _clear_transients() -> void:
    _cancel_cut()
    dash_followup_left=0.0
    berserk=false
    for effect in get_tree().get_nodes_in_group("tattoo_transient"):
        if effect.get("hero")==hero: effect.queue_free()
    for clone in clones:
        if is_instance_valid(clone): clone.queue_free()
    clones.clear()
    portals.clear()
    portal_body_cooldowns.clear()
    drawing_cut = false
    cut_points.clear()
    vortex_active = false
    _release_vortex_items()
    if is_instance_valid(hero) and hero.thunder != null: hero.thunder.cancel()
    queue_redraw()

func _confirm(message: String) -> void:
    status = message
    ability_activated.emit(current_id())
    status_left = 1.1
    queue_redraw()

func _ability_label(id: String) -> String:
    return str(TattooManager.CATALOG.get(id,{}).get("name","Нет способности"))

func _process(delta: float) -> void:
    if status_left > 0.0:
        status_left = maxf(0.0,status_left-delta)
        queue_redraw()

func _draw() -> void:
    if not cut_points.is_empty():
        var local := PackedVector2Array()
        for point in cut_points: local.append(to_local(point))
        draw_polyline(local,Color(0.25,0.9,1.0,0.45),12.0,true)
        draw_polyline(local,Color(0.8,1.0,1.0,0.95),3.0,true)
    for point in portals:
        draw_arc(to_local(point),24.0,0.0,TAU,32,Color(0.9,0.2,1.0,0.85),4.0,true)
        draw_arc(to_local(point),16.0,0.0,TAU,32,Color(0.3,0.9,1.0,0.85),2.0,true)
    if status_left > 0.0:
        var id := current_id()
        draw_string(ThemeDB.fallback_font,to_local(hero.global_position+Vector2(-100,-108)),status,HORIZONTAL_ALIGNMENT_CENTER,240,14,Color(0.7,1.0,0.94,clampf(status_left,0.25,1.0)))

func _touch_on_controls(point: Vector2) -> bool:
    var controls:=city.get_node_or_null("MobileControls")
    return controls!=null and controls.owns_screen_point(point)

func _exit_tree() -> void:
    _clear_transients()
