class_name AccidentSequence
extends Node2D

signal objective_changed(text: String)
signal sequence_completed

@export var trigger_size := Vector2(180.0, 260.0)
@export var crawl_distance := 190.0
@export var connection_hold_time := 1.25

var player: Player2D
var trigger: Area2D
var active := false
var completed := false
var core_reached := false
var connection_progress := 0.0
var start_x := 0.0
var reaction_left:=0.0

func _ready() -> void:
    add_to_group("story_sequence")
    if LumManager.has_neon_access():
        completed = true
    trigger = get_node_or_null("Trigger") as Area2D
    if trigger == null:
        trigger = Area2D.new()
        var collider := CollisionShape2D.new()
        var shape := RectangleShape2D.new()
        shape.size = trigger_size
        collider.shape = shape
        trigger.add_child(collider)
        add_child(trigger)
    trigger.body_entered.connect(_on_trigger_entered)
    queue_redraw()

func _process(delta: float) -> void:
    if not active or completed or player == null:
        return
    reaction_left=maxf(0,reaction_left-delta)
    if reaction_left<=0 and player.injured_mode: player.set_injured(false)
    if not core_reached:
        if player.global_position.distance_to(global_position + Vector2(crawl_distance, 20)) < 80.0:
            core_reached = true
            player.velocity = Vector2.ZERO
            objective_changed.emit("КОНТАКТ С ЛЮМОМ: ОСТАНЬТЕСЬ РЯДОМ С ЯДРОМ")
    else:
        var holding := Input.is_action_pressed("neon") or player.global_position.distance_to(global_position+Vector2(crawl_distance,20))<80
        if holding:
            connection_progress = minf(connection_hold_time, connection_progress + delta)
        else:
            connection_progress = maxf(0.0, connection_progress - delta * 0.45)
        if connection_progress >= connection_hold_time:
            _complete_sequence()
    queue_redraw()

func _on_trigger_entered(body: Node2D) -> void:
    if active or completed or not (body is Player2D):
        return
    player = body as Player2D
    active = true
    start_x = player.global_position.x
    NarrativeStateManager.set_beat("accident")
    AuroraDirector.set_lockdown(true)
    AuroraDirector.set_alert(0.85)
    player.set_injured(true)
    reaction_left=0.65
    objective_changed.emit("АВАРИЯ: ДОПОЛЗИТЕ ДО ПОВРЕЖДЁННОГО ЯДРА")

func _complete_sequence() -> void:
    completed = true
    active = false
    player.set_injured(false)
    LumManager.begin_contact()
    LumManager.unlock_basic_connection()
    NarrativeStateManager.set_beat("first_awakening")
    objective_changed.emit("ЛЮМ ПРОБУДИЛСЯ: ВЕРНИТЕСЬ В САЛОН И ИССЛЕДУЙТЕ РИСУНОК")
    sequence_completed.emit()
    queue_redraw()

func _draw() -> void:
    var core_color := Color("ff2bd6") if not completed else Color("7cff6b")
    draw_circle(Vector2(crawl_distance, 20.0), 38.0, Color(core_color.r, core_color.g, core_color.b, 0.18))
    draw_circle(Vector2(crawl_distance, 20.0), 18.0, core_color)
    if active:
        draw_line(Vector2.ZERO, Vector2(crawl_distance, 20.0), Color(1.0, 0.2, 0.5, 0.25), 5.0)
    if core_reached and not completed:
        var ratio := connection_progress / connection_hold_time
        draw_arc(Vector2(crawl_distance, 20.0), 52.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 40, Color("00e5ff"), 6.0)
