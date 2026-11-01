extends Node

enum LumState {
    DORMANT,
    CONTACT,
    UNSTABLE,
    COOPERATIVE,
    ASSERTIVE,
    DOMINANT,
    FULL_POSSESSION,
    SEPARATED,
    SYMBIOSIS
}

signal state_changed(new_state: LumState)
signal influence_changed(value: float)
signal charge_changed(current: float, maximum: float)

var state: LumState = LumState.DORMANT
var influence := 0.0
var local_charge := 0.0
var max_charge := 100.0

func _ready() -> void:
    SaveManager.game_loaded.connect(_load_saved_state)
    _load_saved_state()

func _load_saved_state() -> void:
    state = int(SaveManager.get_value("lum_state", LumState.DORMANT)) as LumState
    influence = clampf(float(SaveManager.get_value("lum_influence", 0.0)), 0.0, 1.0)
    local_charge = clampf(float(SaveManager.get_value("lum_charge", 0.0)), 0.0, max_charge)
    charge_changed.emit(local_charge,max_charge)

func begin_contact() -> void:
    set_state(LumState.CONTACT)
    influence = maxf(influence, 0.1)
    SaveManager.set_value("lum_presence", 0.25)
    SaveManager.set_value("lum_influence", influence)
    influence_changed.emit(influence)

func unlock_basic_connection() -> void:
    set_state(LumState.UNSTABLE)
    set_charge(maxf(local_charge, 60.0))

func set_state(value: LumState) -> void:
    if state == value:
        return
    state = value
    SaveManager.set_value("lum_state", int(state), true)
    state_changed.emit(state)

func set_charge(value: float) -> void:
    local_charge = clampf(value, 0.0, max_charge)
    SaveManager.set_value("lum_charge", local_charge)
    charge_changed.emit(local_charge, max_charge)

func add_charge(value: float) -> void:
    set_charge(local_charge + value)

func spend_charge(value: float) -> bool:
    if local_charge < value:
        return false
    set_charge(local_charge - value)
    return true

func add_influence(value: float) -> void:
    influence = clampf(influence + value, 0.0, 1.0)
    SaveManager.set_value("lum_influence", influence, true)
    influence_changed.emit(influence)

func has_neon_access() -> bool:
    return state != LumState.DORMANT and state != LumState.SEPARATED
