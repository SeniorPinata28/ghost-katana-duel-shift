class_name DistributionNode
extends Node2D

signal decision_made(decision: String)

var decided := false
var consoles: Array[DistributionChoiceConsole] = []

func _ready() -> void:
    add_to_group("distribution_node")
    decided = DistrictStateManager.node_decision != "none"
    for child in get_children():
        if child is DistributionChoiceConsole:
            var console := child as DistributionChoiceConsole
            console.chosen.connect(choose)
            console.set_disabled(decided)
            consoles.append(console)
    queue_redraw()

func choose(decision: String) -> void:
    if decided:
        return
    decided = true
    for console in consoles:
        console.set_disabled(true)
    DistrictStateManager.apply_node_decision(decision)
    if decision == "lum":
        LumManager.add_influence(0.22)
    decision_made.emit(decision)
    queue_redraw()

func _draw() -> void:
    var color := Color("00e5ff")
    if decided:
        match DistrictStateManager.node_decision:
            "lum":
                color = Color("7cff6b")
            "shutdown":
                color = Color("536079")
            _:
                color = Color("f6f8ff")
    draw_rect(Rect2(-55.0, -65.0, 110.0, 130.0), Color("101a32"))
    draw_rect(Rect2(-55.0, -65.0, 110.0, 130.0), color, false, 4.0)
    draw_circle(Vector2.ZERO, 22.0, color)
