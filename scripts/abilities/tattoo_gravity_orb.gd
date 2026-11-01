extends Node2D
var hero: Player2D
var direction := 1.0
var age := 0.0
var travel_left := 0.22
var radius := 150.0
var hit_ids: Dictionary = {}

func setup(source: Player2D, facing: float) -> void:
    hero=source
    direction=facing
    z_index=14

func _ready() -> void:
    add_to_group("tattoo_transient")

func _physics_process(delta: float) -> void:
    if not is_instance_valid(hero) or hero.dead: queue_free(); return
    age += delta
    if travel_left>0.0:
        var step := minf(travel_left,delta)
        var finish:=global_position+Vector2(direction*(300.0/0.22)*step,0)
        var query:=PhysicsRayQueryParameters2D.create(global_position,finish,1)
        var excluded: Array[RID]=[hero.get_rid()]
        for candidate in get_tree().get_nodes_in_group("damageable"):
            if candidate is CollisionObject2D and "destructible" not in LumWorldInteraction.capabilities(candidate): excluded.append(candidate.get_rid())
        query.exclude=excluded
        var hit:=get_world_2d().direct_space_state.intersect_ray(query)
        if hit.is_empty(): global_position=finish
        else: global_position=hit.position-Vector2(direction*3,0); travel_left=0
        travel_left -= step
    var visited: Dictionary={}
    for group in ["damageable","gravity_objects","vortex_small_objects"]:
        for node in get_tree().get_nodes_in_group(group):
            if not node is Node2D or node==hero or not LumWorldInteraction.active(node) or visited.has(node.get_instance_id()): continue
            visited[node.get_instance_id()]=true
            var target := node as Node2D
            var delta_pos := global_position-target.global_position
            if delta_pos.length()>radius or delta_pos.length()<3.0: continue
            if not LumWorldInteraction.visible_from(global_position,target,hero): continue
            if node is RigidBody2D:
                (node as RigidBody2D).apply_central_force(delta_pos.normalized()*900.0)
            elif node is CharacterBody2D:
                var body := node as CharacterBody2D
                if "impulse_x" in body: body.set("impulse_x",signf(delta_pos.x)*250.0)
                elif body.has_method("apply_blast_impulse"): body.apply_blast_impulse(body.global_position-delta_pos.normalized()*40.0,160.0)
                else: body.velocity.x=move_toward(body.velocity.x,signf(delta_pos.x)*180.0,260.0*delta)
            if node.is_in_group("enemies") and not hit_ids.has(node.get_instance_id()):
                hit_ids[node.get_instance_id()]=true
                if node.has_method("take_damage"): node.take_damage(2,hero)
    if age>=2.15: queue_free(); return
    queue_redraw()

func _draw() -> void:
    var fade := clampf((2.15-age)/0.35,0.0,1.0)
    draw_circle(Vector2.ZERO,23,Color(0.56,0.18,0.95,0.22*fade))
    draw_arc(Vector2.ZERO,radius,age*3.0,age*3.0+PI*1.55,40,Color(0.75,0.35,1.0,0.42*fade),2.0,true)
    draw_arc(Vector2.ZERO,23,0,TAU,24,Color(0.55,0.85,1.0,0.9*fade),3.0,true)
