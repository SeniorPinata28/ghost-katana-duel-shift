extends Node

# TattooManager remains the single source of truth for acquired abilities.
signal tattoos_changed
signal ink_stock_changed
signal blueprints_changed

const LAB_RULES := preload("res://scripts/abilities/ability_rules.gd")

const CATALOG := {
    "katana": {"name":"Клинок", "ability":"Катана · усиленное завершающее комбо", "implemented":true, "cost":0.0},
    "dash": {"name":"Молния движения", "ability":"Рывок · дополнительный удар", "implemented":true, "cost":8.0},
    "neon_wave": {"name":"Неоновая волна", "ability":"Фронтальная энергетическая волна", "implemented":true, "cost":18.0},
    "spatial_cut": {"name":"Разрез пространства", "ability":"Рисуемая линия разреза", "implemented":true, "cost":20.0},
    "berserk": {"name":"Зверь", "ability":"Переключаемый режим берсерка", "implemented":true, "cost":10.0},
    "clones": {"name":"Двойник", "ability":"Автономный неоновый клон", "implemented":true, "cost":22.0},
    "portals": {"name":"Пространственный символ", "ability":"Пара порталов", "implemented":true, "cost":16.0},
    "gravity": {"name":"Гравитационная сфера", "ability":"Притяжение врагов и предметов", "implemented":true, "cost":20.0},
    "thunder": {"name":"Громовой клинок", "ability":"Последовательная атака до трёх врагов", "implemented":true, "cost":0.0},
    "vortex": {"name":"Левитационный вихрь", "ability":"Поднять и вращать предметы", "implemented":true, "cost":12.0}
}
const ORDER := ["katana","dash","neon_wave","spatial_cut","berserk","clones","portals","gravity","thunder","vortex"]

func _ready() -> void:
    SaveManager.game_loaded.connect(func(): tattoos_changed.emit())

func known_sketches() -> Array:
    return ORDER.duplicate()

func owned_tattoos() -> Array:
    var value: Variant = SaveManager.get_value("tattoos", [])
    return value if value is Array else []

func has_tattoo(id: String) -> bool:
    return CATALOG.has(id) and id in owned_tattoos()

func can_use(id: String) -> bool:
    return CATALOG.has(id) and bool(CATALOG[id].get("implemented", false)) and has_tattoo(id)

func select_sketch(id: String, station: Node) -> bool:
    if not _at_workbench(station) or not CATALOG.has(id): return false
    SaveManager.set_value("selected_tattoo_sketch", id, true)
    tattoos_changed.emit()
    return true

func apply_tattoo(id: String, station: Node = null) -> bool:
    if not _at_workbench(station) or not CATALOG.has(id) or has_tattoo(id): return false
    var tattoos := owned_tattoos().duplicate()
    tattoos.append(id)
    SaveManager.set_value("tattoos", tattoos)
    SaveManager.set_value("ability_test_unlocks", tattoos.duplicate())
    if id == "spatial_cut":
        SaveManager.set_value("canon_revision", "tattoo_catalog_v1")
        NarrativeStateManager.set_beat("tattoo_first_cut")
    SaveManager.set_value("selected_tattoo_ability", id, true)
    SaveManager.save_game()
    tattoos_changed.emit()
    return true

func selected_ability() -> String:
    var id := str(SaveManager.get_value("selected_tattoo_ability", ""))
    return id if can_use(id) else first_available()

func select_ability(id: String) -> bool:
    if not can_use(id): return false
    SaveManager.set_value("selected_tattoo_ability", id, true)
    tattoos_changed.emit()
    return true

func first_available() -> String:
    for id in ORDER:
        if can_use(id): return id
    return ""

func cycle_ability(step: int = 1) -> String:
    var unlocked: Array=[]
    for id in ORDER:
        if can_use(id): unlocked.append(id)
    if unlocked.is_empty(): return ""
    var index := unlocked.find(selected_ability())
    index = posmod(index + step, unlocked.size())
    select_ability(str(unlocked[index]))
    return str(unlocked[index])

func ink_stock() -> int:
    return maxi(0, int(SaveManager.get_value("ink_samples", 2)))

func stabilize_ink(station: Node = null) -> bool:
    if not _at_workbench(station) or ink_stock() <= 0 or LumManager.local_charge >= LumManager.max_charge: return false
    SaveManager.set_value("ink_samples", ink_stock() - 1)
    LumManager.set_charge(minf(LumManager.local_charge + 60.0, LumManager.max_charge))
    SaveManager.save_game()
    ink_stock_changed.emit()
    return true

func _at_workbench(station: Node) -> bool:
    return is_instance_valid(station) and station.is_inside_tree() and station.has_method("near_studio") and bool(station.get("menu_open")) and bool(station.near_studio()) and InputContextManager.context == InputContextManager.Context.STORY

# Preserve the existing optional blueprint lab API; catalog tattoos and blueprints
# share this manager without introducing another salon or save owner.
func lab_principles() -> Array:
    var raw: Variant = SaveManager.get_value("lab_principles", [])
    return raw if raw is Array else []

func research_lab(station: Node) -> bool:
    if not _at_lab(station) or not LumManager.has_neon_access() or not SaveManager.get_value("first_cut_mastered", false): return false
    SaveManager.set_value("lab_principles", ["space", "kinetic", "mechanics", "protection"], true)
    blueprints_changed.emit()
    return true

func blueprints() -> Array:
    var raw: Variant = SaveManager.get_value("lab_blueprints", [])
    return raw if raw is Array else []

func save_blueprint(config: Dictionary, station: Node, blueprint_id: String = "") -> Dictionary:
    if not _at_lab(station): return {"ok":false,"errors":["Вернитесь к рабочему месту"]}
    var checked: Dictionary = LAB_RULES.compile(config, lab_principles())
    if not checked.ok: return checked
    var all: Array = blueprints().duplicate(true)
    var record: Dictionary = {}
    for item in all:
        if item is Dictionary and item.get("id") == blueprint_id: record = item
    if record.is_empty():
        if all.size() >= 32: return {"ok":false,"errors":["Лимит: 32 чертежа"]}
        record = {"id":"bp_%d_%d" % [Time.get_unix_time_from_system(),Time.get_ticks_usec()],"versions":[]}
        all.append(record)
    if record.versions.size() >= 32: return {"ok":false,"errors":["Лимит: 32 версии; создайте новый чертёж"]}
    record.versions.append(config.duplicate(true))
    SaveManager.set_value("lab_blueprints", all, true)
    blueprints_changed.emit()
    return {"ok":true,"id":record.id,"version":record.versions.size()}

func install_blueprint(id: String, version: int, slot: int, station: Node) -> Dictionary:
    if not _at_lab(station) or not LumManager.has_neon_access(): return {"ok":false,"errors":["Нужны рабочее место и связь с Люмом"]}
    var config: Dictionary = blueprint_config(id, version)
    var checked: Dictionary = LAB_RULES.compile(config, lab_principles())
    if slot < 0 or slot > 2: return {"ok":false,"errors":["Неизвестный слот"]}
    if not checked.ok: return checked
    var slots: Array = SaveManager.get_value("lab_slots", [{},{},{}]).duplicate(true)
    if slots.size() != 3: slots = [{},{},{}]
    slots[slot] = {"id":id,"version":version}
    var total := 0
    for reference in slots:
        if not (reference is Dictionary) or reference.is_empty(): continue
        var saved_config: Dictionary = blueprint_config(str(reference.get("id","")), int(reference.get("version",0)))
        var slot_check: Dictionary = LAB_RULES.compile(saved_config, lab_principles())
        if slot_check.ok: total += int(slot_check.load)
    if total > 24: return {"ok":false,"errors":["Суммарная сложность трёх рисунков превышает 24"]}
    SaveManager.set_value("lab_slots", slots, true)
    blueprints_changed.emit()
    tattoos_changed.emit()
    return {"ok":true}

func blueprint_config(id: String, version: int) -> Dictionary:
    for item in blueprints():
        if not (item is Dictionary) or item.get("id") != id: continue
        var versions: Variant = item.get("versions", [])
        if versions is Array and version > 0 and version <= versions.size() and versions[version-1] is Dictionary:
            var restored: Dictionary = versions[version-1].duplicate(true)
            for key in ["rules_version","power","duration","range"]:
                if restored.has(key): restored[key] = int(restored[key])
            return restored
    return {}

func slot_config(slot: int) -> Dictionary:
    var slots: Variant = SaveManager.get_value("lab_slots", [{},{},{}])
    if not (slots is Array) or slot < 0 or slot >= slots.size() or not (slots[slot] is Dictionary): return {}
    return blueprint_config(str(slots[slot].get("id","")), int(slots[slot].get("version",0)))

func _at_lab(station: Node) -> bool:
    return is_instance_valid(station) and station.is_inside_tree() and station.has_method("near_studio") and bool(station.get("lab_open")) and bool(station.near_studio()) and InputContextManager.context == InputContextManager.Context.STORY
