class_name CombatBalance
extends Resource

@export_group("Pistol")
@export var magazine_size := 8
@export var normal_shot_cooldown := 0.50
@export var explosive_shot_cooldown := 0.72
@export var charged_hold_time := 0.60
@export var reload_time := 0.75

@export_group("Katana")
@export var combo_cooldown := 0.24
@export var combo_finish_cooldown := 0.31
@export var charged_cut_cost := 20.0
@export var charged_cut_damage := 3
