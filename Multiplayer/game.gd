extends Node3D

func _ready() -> void:
	await get_tree().process_frame
	GameManager.spawn_all_players()
