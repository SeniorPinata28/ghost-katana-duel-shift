extends Node
## Scene-owned save adapter. It shares SaveManager and never writes during a test session.
var city: Node2D
var registered: Dictionary={}
var baseline: Dictionary={}
var templates: Dictionary={}
var initial_layers: Dictionary={}
var restoring:=false
var disposing:=false

func setup(level: Node2D) -> void:
    city=level
    for group in ["damageable","world_persistent"]:
        for node in get_tree().get_nodes_in_group(group):
            if not node is Node2D or not city.is_ancestor_of(node): continue
            var interior:=false
            for room in city.room_manager.rooms.values():
                if room.is_ancestor_of(node): interior=true; break
            if interior or node==city.player: continue
            register_node(node)
    SaveManager.saving.connect(capture)
    SaveManager.game_loaded.connect(restore)
    restore()

func register_node(node: Node2D) -> void:
    var key:=str(city.get_path_to(node))
    if registered.has(key): return
    registered[key]=node
    baseline[key]=_state(node)
    if node is CollisionObject2D: initial_layers[key]=node.collision_layer
    if node is CharacterBody2D or node is RigidBody2D:
        var template:=node.duplicate()
        for child in template.get_children():
            if (node is IsolationOverseer and child is Sprite2D) or (node.get_script()!=null and node.get_script().resource_path.ends_with("world_prop.gd")) or (node.get_script()!=null and node.get_script().resource_path.ends_with("lum_object.gd")) or (child.get_script()!=null and child.get_script().resource_path.ends_with("drone_slow_beam.gd")):
                child.free()
            else: child.owner=template
        var packed:=PackedScene.new()
        if packed.pack(template)==OK: templates[key]=packed
        template.free()
    node.tree_exiting.connect(_on_removed.bind(key,node))

func _state(node: Node2D) -> Dictionary:
    var result:={"x":node.position.x,"y":node.position.y}
    for property in ["health","armor","phase","active","repaired"]:
        if property in node: result[property]=node.get(property)
    return result

func _on_removed(key: String,node: Node2D) -> void:
    if disposing or restoring or SaveManager.loading or SaveManager.test_session_active or not city.is_inside_tree(): return
    if "health" in node and float(node.get("health"))<=0:
        var states: Dictionary=SaveManager.get_value("world_states",{}).duplicate(true)
        states[key]=_state(node)
        SaveManager.set_value("world_states",states)
        SaveManager.save_game()

func capture() -> void:
    if restoring or disposing or SaveManager.loading or SaveManager.test_session_active: return
    var states: Dictionary=SaveManager.get_value("world_states",{}).duplicate(true)
    for key in registered:
        var node=registered[key]
        if not is_instance_valid(node): continue
        var value:=_state(node)
        if value!=baseline[key]: states[key]=value
        else: states.erase(key)
    SaveManager.set_value("world_states",states)

func restore(force:=false) -> void:
    if (SaveManager.test_session_active and not force) or disposing: return
    restoring=true
    var states: Dictionary=SaveManager.get_value("world_states",{})
    for key in registered.keys():
        var value: Dictionary=states.get(key,baseline[key])
        var node=registered[key]
        if not is_instance_valid(node):
            if float(value.get("health",1))<=0 or not templates.has(key): continue
            var parent:Node=city if str(key).get_base_dir().is_empty() else city.get_node_or_null(str(key).get_base_dir())
            if parent==null: continue
            node=templates[key].instantiate()
            node.name=str(key).get_file()
            parent.add_child(node)
            registered[key]=node
            node.tree_exiting.connect(_on_removed.bind(key,node))
        var reviving: bool="health" in node and float(node.get("health"))<=0 and float(value.get("health",0))>0
        node.position=Vector2(float(value.x),float(value.y))
        if reviving or (node.get_parent()==city and city.room_manager.inside and node not in city.room_manager.rooms.values()):
            if node is CollisionObject2D: node.collision_layer=int(initial_layers.get(key,1))
            node.process_mode=Node.PROCESS_MODE_INHERIT
            node.show()
            if city.room_manager.inside and node.get_parent()==city:
                var found:=false
                for entry in city.room_manager.street_states:
                    if entry.node==node: entry.process_mode=Node.PROCESS_MODE_INHERIT; entry.visible=true; found=true; break
                if not found: city.room_manager.street_states.append({"node":node,"process_mode":Node.PROCESS_MODE_INHERIT,"visible":true})
                node.hide()
                node.process_mode=Node.PROCESS_MODE_DISABLED
        if node.has_method("restore_cell"):
            node.restore_cell()
            var damage:=float(node.get("health"))-float(value.get("health",node.get("health")))
            if damage>0: node.take_damage(damage)
        else:
            for property in ["health","armor","phase","active","repaired"]:
                if property in node and value.has(property): node.set(property,value[property])
            if "health" in node and float(node.get("health"))<=0:
                node.hide()
                node.process_mode=Node.PROCESS_MODE_DISABLED
                if node is CollisionObject2D: node.collision_layer=0
        if node is IsolationOverseer:
            city.boss=node
            city.boss_started=node.active or node.health<=0
            node.player=city.player
            if not node.phase_changed.is_connected(city._on_boss_phase_changed): node.phase_changed.connect(city._on_boss_phase_changed)
            if not node.defeated.is_connected(city._on_boss_defeated): node.defeated.connect(city._on_boss_defeated)
            GameManager.level_complete=bool(SaveManager.get_value("level_1_complete",false))
        if node is RigidBody2D:
            node.linear_velocity=Vector2.ZERO
            node.angular_velocity=0
    restoring=false

func _exit_tree() -> void:
    disposing=true
