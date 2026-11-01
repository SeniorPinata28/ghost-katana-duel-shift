extends Node

signal line_created(line: NeonLine2D)
signal contour_created(line: NeonLine2D)
signal spatial_cut_created(line: NeonLine2D)
signal spatial_cut_failed(reason: String)
signal lines_cleared

const CONFIG: SpatialCutConfig=preload("res://resources/balance/spatial_cut.tres")
const LINE_SCRIPT := preload("res://scripts/world/neon_line_2d.gd")

var active_lines: Array[NeonLine2D] = []

func create_line(points: PackedVector2Array, owner_node: Node = null, contour := false) -> NeonLine2D:
    if points.size() < 2:
        return null
    var line := LINE_SCRIPT.new() as NeonLine2D
    line.configure(points, owner_node, contour)
    var scene := owner_node.get_parent() if is_instance_valid(owner_node) else get_tree().current_scene
    if scene == null:
        return null
    line.top_level = true
    scene.add_child(line)
    line.global_position = Vector2.ZERO
    active_lines.append(line)
    line.tree_exited.connect(_on_line_removed.bind(line))
    if contour:
        contour_created.emit(line)
    else:
        line_created.emit(line)
    return line

func create_spatial_cut(start: Vector2, finish: Vector2, owner_node: Player2D) -> NeonLine2D:
    var scaled_finish:=start+(finish-start).limit_length(CONFIG.length)*owner_node.neon.radius_multiplier()
    return create_drawn_spatial_cut(PackedVector2Array([start,scaled_finish]),owner_node)

func create_drawn_spatial_cut(raw: PackedVector2Array, owner_node: Player2D) -> NeonLine2D:
    if raw.size()<2 or owner_node.dead or not InputContextManager.gameplay_enabled() or not owner_node.has_tattoo_ability("spatial_cut"): return null
    var maximum:=CONFIG.length*owner_node.neon.radius_multiplier()
    var points:=PackedVector2Array([raw[0]])
    var remaining:=maximum
    var exclusions: Array[RID]=[owner_node.get_rid()]
    for target in get_tree().get_nodes_in_group("damageable"):
        if target is CollisionObject2D:
            if target.has_method("lum_capabilities") and "destructible" in target.lum_capabilities(): continue
            exclusions.append(target.get_rid())
    for index in range(1,raw.size()):
        var start:=points[-1]
        var segment: Vector2=(raw[index]-start).limit_length(remaining)
        if segment.length()<0.1: continue
        var finish:=start+segment
        var query:=PhysicsRayQueryParameters2D.create(start,finish)
        query.exclude=exclusions
        query.hit_from_inside=true
        var hit:=owner_node.get_world_2d().direct_space_state.intersect_ray(query)
        if not hit.is_empty(): finish=hit.position-segment.normalized()*minf(3.0,start.distance_to(hit.position))
        if start.distance_to(finish)>0.1: points.append(finish)
        remaining-=start.distance_to(finish)
        if not hit.is_empty() or remaining<0.1: break
    if points.size()<2 or maximum-remaining<12.0:
        spatial_cut_failed.emit("СТЕНА СЛИШКОМ БЛИЗКО")
        return null
    if not owner_node.can_afford_neon(CONFIG.cost):
        spatial_cut_failed.emit("НЕДОСТАТОЧНО ЗАРЯДА: НУЖНО 20")
        return null
    var line:=LINE_SCRIPT.new() as NeonLine2D
    line.configure(points,owner_node,false)
    line.spatial_cut=true
    line.lifetime=CONFIG.lifetime
    line.damage=roundi(CONFIG.damage*owner_node.neon.damage_multiplier())
    if owner_node.get_parent()==null or not owner_node.spend_neon_charge(CONFIG.cost):
        line.free()
        return null
    line.top_level=true
    owner_node.get_parent().add_child(line)
    line.global_position=Vector2.ZERO
    var spatial: Array[NeonLine2D]=[]
    for existing in active_lines:
        if is_instance_valid(existing) and existing.spatial_cut and not existing.is_queued_for_deletion(): spatial.append(existing)
    if spatial.size()>=CONFIG.limit:
        active_lines.erase(spatial[0])
        spatial[0].queue_free()
    active_lines.append(line)
    line.tree_exited.connect(_on_line_removed.bind(line))
    SaveManager.save_game()
    spatial_cut_created.emit(line)
    line_created.emit(line)
    return line

func create_anchor_contour(center: Vector2, radius: float, owner_node: Node = null) -> NeonLine2D:
    var candidates: Array[Node2D] = []
    for source in LightNetworkManager.nearby_power_sources(center, radius):
        if bool(source.get("traversal_anchor")):
            candidates.append(source)
    if candidates.size() < 3:
        return null
    candidates.sort_custom(func(a: Node2D, b: Node2D) -> bool:
        return a.global_position.distance_to(center) < b.global_position.distance_to(center)
    )
    candidates = candidates.slice(0, 3)
    candidates.sort_custom(func(a: Node2D, b: Node2D) -> bool:
        return (a.global_position - center).angle() < (b.global_position - center).angle()
    )
    var points := PackedVector2Array()
    for candidate in candidates:
        points.append(candidate.global_position)
    points.append(candidates[0].global_position)
    return create_line(points, owner_node, true)

func clear_lines() -> void:
    for line in active_lines:
        if is_instance_valid(line):
            line.queue_free()
    active_lines.clear()
    lines_cleared.emit()

func close_contour(points: PackedVector2Array, tolerance := 36.0) -> bool:
    return points.size() >= 4 and points[0].distance_to(points[points.size() - 1]) <= tolerance

func _on_line_removed(line: NeonLine2D) -> void:
    active_lines.erase(line)
