extends Node
signal game_loaded
signal saving
var loading:=false

const SAVE_PATH := "user://ghost_katana_city_sandbox_4_save.json"
const DEFAULT_STATE := {
    "checkpoint_x": 455.0,
    "checkpoint_y": 617.0,
    "district_light_level": 0.35,
    "aurora_control": 0.85,
    "lum_presence": 0.0,
    "civilian_safety": 0.5,
    "local_grid_state": "unstable",
    "destroyed_cameras": [],
    "destroyed_network_objects": [],
    "restored_generators": [],
    "autonomous_lights": [],
    "absorbed_nodes": [],
    "player_humanity": 1.0,
    "lum_influence": 0.0,
    "restoration_score": 0,
    "destruction_score": 0,
    "full_possession_time": 0.0,
    "current_neon_spectrum": "cyan",
    "node_decision": "none",
    "story_beat": "tattoo_artist_day",
    "lum_state": 0,
    "lum_charge": 0.0,
    "noodle_owner_met": false,
    "noodle_power_restored": false,
    "canon_revision": "2026-10-12",
    "tattoos": [],
    "ability_test_unlocks": [],
    "selected_tattoo_ability": "",
    "save_schema_version": 5,
    "world_states": {},
    "ink_samples": 2,
    "first_cut_mastered": false,
    "current_room_id": "bedroom",
    "room_x": 600.0,
    "room_y": 474.0,
    "player_facing": 1.0,
    "known_sketches": ["spatial_cut"],
    "aurora_event_stage": "pending",
    "aurora_message_read": false,
    "lab_principles": [],
    "lab_blueprints": [],
    "lab_slots": [{},{},{}],
    "lab_yard_complete": false,
    "lab_yard_routes": [],
    "player_ammo": 8,
    "player_injured": false,
    "reduced_effects": false,
    "selected_tattoo_sketch": "",
    "aurora_anomaly_detected": false,
    "object_animation_sketch_found": false
}

var test_session_active:=false

var state: Dictionary = DEFAULT_STATE.duplicate(true)

func _ready() -> void:
    _migrate_legacy_save()
    load_game()

func _migrate_legacy_save() -> void:
    if FileAccess.file_exists(SAVE_PATH): return
    # Desktop Godot namespaces user:// by project title. The previous build used this title.
    var previous:=OS.get_user_data_dir().get_base_dir().path_join("Ghost Katana- Neon Lum — HERO-003-PROTOTYPE").path_join(SAVE_PATH.get_file())
    var current:=ProjectSettings.globalize_path(SAVE_PATH)
    if previous==current or not FileAccess.file_exists(previous): return
    if DirAccess.copy_absolute(previous,current)!=OK:
        push_warning("SaveManager: previous build save found but could not be copied.")
    elif FileAccess.file_exists(previous+".bak"):
        DirAccess.copy_absolute(previous+".bak",current+".bak")

func save_game() -> bool:
    if test_session_active or loading: return true
    saving.emit()
    var file := FileAccess.open(SAVE_PATH+".tmp", FileAccess.WRITE)
    if file == null:
        push_error("SaveManager: cannot open save file for writing.")
        return false
    file.store_string(JSON.stringify(state, "  "))
    file.flush()
    file.close()
    var path:=ProjectSettings.globalize_path(SAVE_PATH)
    if FileAccess.file_exists(SAVE_PATH): DirAccess.copy_absolute(path,path+".bak")
    if DirAccess.rename_absolute(path+".tmp",path)!=OK:
        push_error("SaveManager: cannot commit temporary save.")
        return false
    return true

func load_game() -> bool:
    if test_session_active: return false
    state = DEFAULT_STATE.duplicate(true)
    if not FileAccess.file_exists(SAVE_PATH):
        return false
    var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
    if file == null:
        push_warning("SaveManager: save file exists but cannot be opened.")
        return false
    var parser:=JSON.new()
    var error:=parser.parse(file.get_as_text())
    file.close()
    if error!=OK or not parser.data is Dictionary:
        if FileAccess.file_exists(SAVE_PATH+".bak"):
            error=parser.parse(FileAccess.get_file_as_string(SAVE_PATH+".bak"))
    var parsed: Variant=parser.data if error==OK else null
    if parsed is Dictionary:
        state.merge(parsed, true)
        if not parsed.has("current_room_id"): state["current_room_id"] = "city"
        if not (state.get("known_sketches") is Array): state["known_sketches"] = ["spatial_cut"]
        if state.get("object_animation_sketch_found",false) and "object_animation" not in state["known_sketches"]: state["known_sketches"].append("object_animation")
        if parsed.get("aurora_anomaly_detected",false) and not parsed.has("aurora_event_stage"):
            state["aurora_event_stage"]="complete"
            state["aurora_message_read"]=true
        # Older saves keep their acquired spatial_cut tattoo and all story/resource state.
        # New catalog ids are additive; an old one-tattoo save remains valid.
        if not (state.get("tattoos") is Array): state["tattoos"] = []
        if not (state.get("ability_test_unlocks") is Array): state["ability_test_unlocks"] = []
        for tattoo_id in state["tattoos"]:
            if tattoo_id not in state["ability_test_unlocks"]: state["ability_test_unlocks"].append(tattoo_id)
        if str(state.get("selected_tattoo_ability", "")) not in state["tattoos"]:
            state["selected_tattoo_ability"] = str(state["tattoos"][0]) if not state["tattoos"].is_empty() else ""
        if not (state.get("world_states") is Dictionary): state["world_states"]={}
        state["save_schema_version"]=5
        if state.get("story_beat") == "work_shift":
            state["story_beat"] = "tattoo_artist_day"
        state["canon_revision"] = "2026-10-12"
        loading=true
        game_loaded.emit()
        loading=false
        return true
    push_warning("SaveManager: invalid save data; defaults restored.")
    return false

func reset_save() -> void:
    if test_session_active: return
    state = DEFAULT_STATE.duplicate(true)
    for suffix in ["", ".bak", ".tmp"]:
        if FileAccess.file_exists(SAVE_PATH+suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH+suffix))

func set_value(key: String, value: Variant, flush := false) -> void:
    state[key] = value
    if flush:
        save_game()

func get_value(key: String, fallback: Variant = null) -> Variant:
    return state.get(key, fallback)

func get_checkpoint() -> Vector2:
    return Vector2(
        float(get_value("checkpoint_x", 455.0)),
        float(get_value("checkpoint_y", 617.0))
    )

func set_checkpoint(value: Vector2, flush := true) -> void:
    state["checkpoint_x"] = value.x
    state["checkpoint_y"] = value.y
    if flush:
        save_game()
