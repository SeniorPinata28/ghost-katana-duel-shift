extends Node

var failures := 0

func check(condition: bool, label: String) -> void:
	print(("PASS " if condition else "FAIL ") + label)
	if not condition:
		failures += 1

func frames(count: int) -> void:
	for index in count:
		await get_tree().physics_frame
		await get_tree().process_frame

func _ready() -> void:
	SaveManager.reset_save()
	var city := preload("res://scenes/levels/CitySector01.tscn").instantiate()
	add_child(city)
	await frames(10)
	city.room_manager.exit_room()
	await frames(60)
	var camera: Camera2D = city.player.get_node("Camera2D")
	check(camera.limit_top <= -2000, "City camera can follow a tall district")
	check(camera.zoom.x > 1.0, "City camera keeps hero readable for parkour")
	var sky := city.get_node_or_null("BackgroundLayers/UpperSky") as Parallax2D
	check(sky != null and sky.repeat_size.y >= 2048 and sky.repeat_times >= 4, "Upper sky repeats above the existing city parallax")
	var corpse := preload("res://scripts/world/enemy_corpse.gd").new() as RigidBody2D
	city.add_child(corpse)
	corpse.global_position = Vector2(140, 320)
	var start_y := corpse.global_position.y
	await frames(50)
	check(corpse.global_position.y > start_y + 100, "Defeated body falls under gravity")
	await frames(65)
	check(corpse.global_position.y > 580 and corpse.global_position.y < 630, "Defeated body settles on street floor")
	check(absf(corpse.linear_velocity.y) < 50.0, "Defeated body stops vertical drift after landing")
	check((corpse.collision_layer & city.player.collision_mask) == 0, "Defeated body cannot trap Player")
	print("CORPSE_CAMERA_012_RESULT failures=%d" % failures)
	get_tree().quit(0 if failures == 0 else 1)
