extends Node

const PLAYER_SCENE = preload("res://scenes/player/Player.tscn")

var spawn_positions : Array[Vector3] = [
	Vector3(0, 1, 0),
	Vector3(3, 1, 0),
	Vector3(-3, 1, 0),
	Vector3(0, 1, 3),
]

var players : Dictionary = {}


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


func spawn_all_players() -> void:
	if not multiplayer.is_server():
		return
	# Spawn for everyone currently connected
	for i in Network.players.keys().size():
		var id  = Network.players.keys()[i]
		var pos = spawn_positions[i % spawn_positions.size()]
		_spawn_player.rpc(id, pos)


@rpc("authority", "call_local", "reliable")
func _spawn_player(peer_id: int, pos: Vector3) -> void:
	# This runs on ALL machines for every player
	if players.has(peer_id):
		return

	var player      = PLAYER_SCENE.instantiate()
	player.name     = str(peer_id)
	player.position = pos

	# Set authority so each machine knows who owns what
	player.set_multiplayer_authority(peer_id)

	# Add to scene
	get_tree().current_scene.add_child(player)
	players[peer_id] = player
	print("Spawned player ", peer_id, " — am I this player: ", peer_id == multiplayer.get_unique_id())


func _on_peer_connected(id: int) -> void:
	if not multiplayer.is_server():
		return
	var i   = Network.players.size() - 1
	var pos = spawn_positions[i % spawn_positions.size()]
	_spawn_player.rpc(id, pos)


func _on_peer_disconnected(id: int) -> void:
	if players.has(id):
		players[id].queue_free()
		players.erase(id)
