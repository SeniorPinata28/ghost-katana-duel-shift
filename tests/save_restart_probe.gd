extends Node
func _ready() -> void:
    var mode:="read"
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--mode="): mode=arg.trim_prefix("--mode=")
    if mode=="write":
        SaveManager.state=SaveManager.DEFAULT_STATE.duplicate(true)
        SaveManager.state.merge({"current_room_id":"tattoo","room_x":550,"room_y":474,"player_facing":-1,"tattoos":["spatial_cut"],"lum_state":2,"lum_charge":37,"player_ammo":3},true)
        SaveManager.save_game()
        SaveManager.load_game()
    var city:=preload("res://scenes/levels/CitySector01.tscn").instantiate()
    add_child(city)
    for i in 10:
        await get_tree().physics_frame
        await get_tree().process_frame
    var room: RoomManager=city.room_manager
    var hero: Player2D=city.player
    var result:={"mode":mode,"room":room.room_id,"position":room.room.to_local(hero.global_position),"charge":LumManager.local_charge,"ammo":hero.weapon.ammo,"tattoo":TattooManager.has_tattoo("spatial_cut"),"players":get_tree().get_nodes_in_group("player").size(),"facing":hero.movement.facing}
    var ok: bool=room.room_id=="tattoo" and room.room.to_local(hero.global_position).distance_to(Vector2(550,474))<1 and LumManager.local_charge==37 and hero.weapon.ammo==3 and TattooManager.has_tattoo("spatial_cut") and hero.movement.facing==-1 and result.players==1
    result["pass"]=ok
    print("RESTART ",JSON.stringify(result))
    city.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame
    get_tree().quit(0 if ok else 1)
