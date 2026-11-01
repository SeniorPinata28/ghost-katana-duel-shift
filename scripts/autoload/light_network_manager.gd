extends Node

signal object_registered(network_id: String)
signal object_unregistered(network_id: String)
signal network_changed(network_id: String)
signal circuit_changed(circuit_id: String, powered: bool)

var objects: Dictionary = {}
var circuits: Dictionary = {}

func register_object(object: Node) -> void:
    if object == null:
        return
    var network_id_value: Variant = object.get("network_id")
    if network_id_value == null or str(network_id_value).is_empty():
        push_warning("LightNetworkManager: object without network_id ignored.")
        return
    var network_id := str(network_id_value)
    objects[network_id] = object
    var circuit_value: Variant = object.get("circuit_id")
    var circuit_id := "" if circuit_value == null else str(circuit_value)
    if not circuit_id.is_empty():
        if not circuits.has(circuit_id):
            circuits[circuit_id] = []
        var circuit_objects: Array = circuits[circuit_id]
        if network_id not in circuit_objects:
            circuit_objects.append(network_id)
    object_registered.emit(network_id)

func unregister_object(network_id: String) -> void:
    if not objects.has(network_id):
        return
    objects.erase(network_id)
    for circuit_id in circuits:
        var circuit_objects: Array = circuits[circuit_id]
        circuit_objects.erase(network_id)
    object_unregistered.emit(network_id)

func get_object(network_id: String) -> Node:
    var object: Variant = objects.get(network_id)
    if object is Node and is_instance_valid(object):
        return object
    return null

func set_power(network_id: String, powered: bool) -> void:
    var object := get_object(network_id)
    if object == null:
        return
    object.set("powered", powered)
    if object.has_method("refresh_state"):
        object.refresh_state()
    network_changed.emit(network_id)

func set_circuit_power(circuit_id: String, powered: bool) -> void:
    var circuit_objects: Array = circuits.get(circuit_id, [])
    for network_id in circuit_objects:
        set_power(str(network_id), powered)
    circuit_changed.emit(circuit_id, powered)

func apply_district_state(grid_state: String) -> void:
    for object_value in objects.values():
        if not is_instance_valid(object_value):
            continue
        var object := object_value as Node
        if object.has_method("apply_grid_state"):
            object.apply_grid_state(grid_state)

func nearby_power_sources(position: Vector2, radius: float) -> Array[Node2D]:
    var result: Array[Node2D] = []
    for object_value in objects.values():
        if not is_instance_valid(object_value):
            continue
        if object_value is Node2D:
            var object := object_value as Node2D
            var powered := bool(object.get("powered"))
            var output := float(object.get("local_light_output"))
            if powered and output > 0.0 and object.global_position.distance_to(position) <= radius:
                result.append(object)
    return result

func nearest_traversal_anchor(position: Vector2, radius: float) -> Node2D:
    var nearest: Node2D = null
    var nearest_distance := radius
    for object_value in objects.values():
        if not is_instance_valid(object_value) or not (object_value is Node2D):
            continue
        var object := object_value as Node2D
        if not bool(object.get("powered")) or not bool(object.get("traversal_anchor")):
            continue
        var distance := object.global_position.distance_to(position)
        if distance < nearest_distance:
            nearest = object
            nearest_distance = distance
    return nearest
