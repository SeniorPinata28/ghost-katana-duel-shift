extends Node2D
@export var room_id := "bedroom"
const SPAWN := Vector2(600,474)
var interactions: Dictionary = {}

func _ready() -> void:
    match room_id:
        "bedroom": interactions = {"bedroom_door": Vector2(900,474)}
        "bathroom": interactions = {"mirror":Vector2(610,474), "bathroom_exit":Vector2(700,474)}
        "tattoo": interactions = {"chair":Vector2(455,474), "workbench":Vector2(550,474), "pigments":Vector2(680,474), "tattoo_door":Vector2(900,474)}
    for id in interactions:
        if "door" not in str(id) and "exit" not in str(id): continue
        var label:=Label.new()
        var labels:={"bedroom_door":"САЛОН / ВАННАЯ →", "bathroom_exit":"← СПАЛЬНЯ", "tattoo_door":"ВЫХОД / ДОМ →"}
        label.text=labels[id]
        label.position=interactions[id]+Vector2(-130,-26)
        label.size=Vector2(140,20)
        label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
        label.add_theme_font_size_override("font_size",14)
        label.z_index=12
        add_child(label)

func interaction_at(hero: Player2D) -> String:
    var feet := to_local(hero.global_position)
    var result := ""
    var nearest := 65.0
    for id in interactions:
        var distance: float = feet.distance_to(interactions[id])
        if distance < nearest:
            nearest = distance
            result = id
    return result

