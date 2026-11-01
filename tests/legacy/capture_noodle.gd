extends Node

const CITY := preload("res://scenes/levels/CitySector01.tscn")
var city: Node2D
var hero: Player2D
var manager: RoomManager

func frames(count: int) -> void:
    for i in count:
        await get_tree().process_frame

func capture(name: String) -> void:
    await frames(8)
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    image.save_png("/workspace/room-design/noodle-power/images/runtime-" + name + ".png")
    print("CAPTURE " + name)

func _ready() -> void:
    SaveManager.state = SaveManager.DEFAULT_STATE.duplicate(true)
    SaveManager.save_game()
    city = CITY.instantiate()
    add_child(city)
    hero = city.player
    manager = city.room_manager
    await frames(10)
    hero.global_position = Vector2(564.75, 617)
    hero.velocity = Vector2.ZERO
    await capture("01-street-before")
    manager.enter_room()
    await capture("02-room-entry")
    hero.global_position = Vector2(6890, 474)
    hero.velocity = Vector2.ZERO
    manager.talk_to_owner()
    await capture("03-owner-request")
    manager.exit_room()
    hero.global_position = Vector2(681, 419)
    hero.velocity = Vector2.ZERO
    await capture("04-roof-before")
    manager.repair_power()
    await capture("05-roof-after")
    manager.enter_room()
    hero.global_position = Vector2(6890, 474)
    manager.talk_to_owner()
    await capture("06-owner-thanks")
    manager.exit_room()
    city.queue_free()
    await frames(3)
    SaveManager.state = SaveManager.DEFAULT_STATE.duplicate(true)
    SaveManager.save_game()
    get_tree().quit()
