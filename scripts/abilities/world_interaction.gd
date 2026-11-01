class_name LumWorldInteraction
extends RefCounted

static func capabilities(target: Node) -> Array:
 if target.has_method("lum_capabilities"): return target.lum_capabilities()
 var result: Array = []
 if target is Player2D: result.append("self")
 elif target.has_method("take_damage"): result.append("enemy")
 if target.has_method("apply_melee_impulse"): result.append("impulse")
 if target.has_method("reflect_from_player"): result.append("projectile")
 if target.has_method("apply_lum_snare"): result.append("snare")
 if target is AuroraDrone: result.append_array(["device","jam","toggle"])
 if target is AuroraProjectile: result.append("dampen")
 if target is RigidBody2D: result.append_array(["world","movable","impulse","dampen"])
 return result

static func supports(target: Node, operation: String) -> bool:
 var caps:=capabilities(target)
 if operation=="cut": return target.has_method("take_damage") and (not "health" in target or float(target.get("health"))>0)
 return operation in caps

static func target_point(target: Node2D) -> Vector2:
 if target.has_method("lum_target_point"): return target.lum_target_point()
 if target is AuroraProjectile or "destructible" in capabilities(target): return target.global_position
 return target.global_position+Vector2(0,-24)

static func compatible(target: Node, category: String, owner_node: Node) -> bool:
 if not is_instance_valid(target) or target.is_queued_for_deletion(): return false
 if category == "self": return target==owner_node
 if target == owner_node: return false
 return category in capabilities(target)

static func apply(target: Node2D, operation: String, data: Dictionary, owner_node: Player2D, direction: float) -> bool:
 if target.has_method("lum_apply"): return target.lum_apply(operation,data,owner_node,direction)
 match operation:
  "cut":
   if target.has_method("take_damage"):
    target.take_damage(int(data.damage),owner_node)
    return true
  "impulse":
   if target is RigidBody2D:
    target.apply_central_impulse(Vector2(direction,-0.2)*float(data.impulse))
    return true
   if target.has_method("apply_melee_impulse"):
    target.apply_melee_impulse(owner_node.global_position,float(data.impulse))
    return true
  "snare":
   if target.has_method("apply_lum_snare"):
    target.apply_lum_snare(float(data.seconds))
    return true
  "jam","toggle":
   if target is AuroraDrone:
    target.apply_lum_snare(float(data.seconds))
    return true
  "dampen":
   if target is AuroraProjectile and target.speed>5:
    target.speed*=maxf(0.05,1-float(data.config.power)/3.0)
    return true
  "reflect":
   if target.has_method("reflect_from_player"):
    target.reflect_from_player(owner_node,direction)
    return true
 return false

static func active(target: Node) -> bool:
 return is_instance_valid(target) and target.is_inside_tree() and not target.is_queued_for_deletion() and target.can_process()

static func visible_from(origin: Vector2, target: Node2D, source: Node2D) -> bool:
 if not active(target): return false
 var query:=PhysicsRayQueryParameters2D.create(origin,target_point(target))
 var excluded: Array[RID]=[]
 if source is CollisionObject2D: excluded.append(source.get_rid())
 for candidate in source.get_tree().get_nodes_in_group("damageable"):
  if candidate==target or not candidate is CollisionObject2D: continue
  if "destructible" in capabilities(candidate) or "world" in capabilities(candidate): continue
  excluded.append(candidate.get_rid())
 query.exclude=excluded
 var hit:=source.get_world_2d().direct_space_state.intersect_ray(query)
 return hit.is_empty() or hit.collider==target
