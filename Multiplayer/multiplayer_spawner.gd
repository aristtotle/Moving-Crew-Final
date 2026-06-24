extends MultiplayerSpawner

@export var player_scene : PackedScene

func _spawn_player(data):
	var player = player_scene.instantiate()

	player.name = str(data.id)
	player.position = data.position
	player.set_multiplayer_authority(data.id)

	return player
