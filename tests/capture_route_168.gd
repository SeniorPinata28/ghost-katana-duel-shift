extends Node
var city: Node2D
func wait_frames(n: int) -> void:
    for i in n:
        await get_tree().process_frame
func capture(path: String) -> void:
    await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png(path)
func _ready() -> void:
    SaveManager.state = SaveManager.DEFAULT_STATE.duplicate(true)
    LumManager.begin_contact()
    LumManager.unlock_basic_connection()
    SaveManager.set_value("tattoos",["spatial_cut"])
    SaveManager.set_value("selected_tattoo_sketch","spatial_cut")
    city = preload("res://scenes/levels/CitySector01.tscn").instantiate()
    add_child(city)
    await wait_frames(20)
    city.studio_station.open_studio()
    await wait_frames(20)
    await capture("user://route168-salon.png")
    city.studio_station.close_studio()
    await wait_frames(20)
    city.player.sprite.scale = Vector2(2,2)
    city.player.sprite.position = Vector2(0,-256)
    city.player.set_animation_preview_locked(true)
    city.player.animation.manual_mode = true
    city.player.sprite.play("idle")
    await wait_frames(20)
    await capture("user://route168-arm.png")
    city.queue_free()
    await wait_frames(3)
    SaveManager.state = SaveManager.DEFAULT_STATE.duplicate(true)
    SaveManager.save_game()
    get_tree().quit()
