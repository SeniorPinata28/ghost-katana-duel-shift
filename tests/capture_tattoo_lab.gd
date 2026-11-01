extends Node
var output_dir:="user://tattoo-lab-captures"
func frames(n: int) -> void:
 for i in n: await get_tree().process_frame
func snap(name: String) -> void:
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png(output_dir.path_join(name+".png"))
func _ready() -> void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-output="): output_dir=arg.trim_prefix("--capture-output=")
 DirAccess.make_dir_recursive_absolute(output_dir)
 SaveManager.state=SaveManager.DEFAULT_STATE.duplicate(true)
 SaveManager.state.merge({"lum_state":2,"lum_charge":100,"tattoos":["spatial_cut"],"first_cut_mastered":true,"aurora_event_stage":"complete","aurora_anomaly_detected":true},true)
 SaveManager.save_game()
 SaveManager.load_game()
 var city:=preload("res://scenes/levels/CitySector01.tscn").instantiate()
 add_child(city)
 await frames(15)
 city.room_manager.enter_room("tattoo")
 city.player.global_position=city.room_manager.room.to_global(Vector2(550,474))
 await frames(10)
 city.tattoo_lab.open_lab()
 city.tattoo_lab.research()
 await frames(15)
 await snap("tattoo-lab-editor")
 city.tattoo_lab.close_lab()
 city.room_manager.enter_room("lab")
 await frames(20)
 await snap("training")
 city.room_manager.enter_room("yard")
 await frames(20)
 await snap("service-yard")
 get_tree().quit()
