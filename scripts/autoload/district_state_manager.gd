extends Node

signal state_changed

var light_level := 0.35
var aurora_control := 0.85
var civilian_safety := 0.5
var grid_state := "unstable"
var node_decision := "none"

func _ready() -> void:
    load_from_save()

func load_from_save() -> void:
    light_level = float(SaveManager.get_value("district_light_level", 0.35))
    aurora_control = float(SaveManager.get_value("aurora_control", 0.85))
    civilian_safety = float(SaveManager.get_value("civilian_safety", 0.5))
    grid_state = str(SaveManager.get_value("local_grid_state", "unstable"))
    node_decision = str(SaveManager.get_value("node_decision", "none"))

func apply_node_decision(decision: String) -> void:
    if decision not in ["restore", "shutdown", "lum"]:
        push_warning("DistrictStateManager: unsupported node decision: %s" % decision)
        return
    node_decision = decision
    match decision:
        "restore":
            light_level = 0.9
            aurora_control = 1.0
            civilian_safety = 0.7
            grid_state = "restored"
        "shutdown":
            light_level = 0.08
            aurora_control = 0.35
            civilian_safety = 0.8
            grid_state = "dark"
        "lum":
            light_level = 1.0
            aurora_control = 0.15
            civilian_safety = 0.45
            grid_state = "lum_controlled"
    SaveManager.set_value("district_light_level", light_level)
    SaveManager.set_value("aurora_control", aurora_control)
    SaveManager.set_value("civilian_safety", civilian_safety)
    SaveManager.set_value("local_grid_state", grid_state)
    SaveManager.set_value("node_decision", node_decision)
    SaveManager.save_game()
    LightNetworkManager.apply_district_state(grid_state)
    state_changed.emit()
