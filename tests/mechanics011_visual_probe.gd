extends Node
var city: Node2D
var output:="user://mechanics011_visual"
func frames(n: int) -> void:
    for index in n:
        await get_tree().physics_frame
        await get_tree().process_frame
func capture(name: String) -> void:
    await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png(output.path_join(name+".png"))
func _ready() -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--visual-output="): output=arg.trim_prefix("--visual-output=")
    DirAccess.make_dir_recursive_absolute(output)
    SaveManager.reset_save()
    city=preload("res://scenes/levels/CitySector01.tscn").instantiate()
    add_child(city)
    await frames(20)
    await capture("01_bedroom")
    city.room_manager.enter_room("tattoo")
    await frames(10)
    city.player.global_position=city.room_manager.room.get_node("Workbench").global_position
    city.studio_station.open_studio("workbench",true)
    await frames(10)
    await capture("02_catalog")
    city.studio_station.force_close()
    city.room_manager.exit_room()
    await frames(15)
    await capture("03_city")
    city.sandbox_controller.enter_city()
    await frames(15)
    await capture("04_sandbox")
    city.get_node("MobileControls")._open_palette()
    await frames(10)
    await capture("05_tattoo_choice")
    print("VISUAL011 captured 5 game viewports")
    get_tree().quit()
