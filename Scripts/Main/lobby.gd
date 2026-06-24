extends Node3D

@onready var level_label_3d: Label3D = $JobBoard/LevelLabel

@onready var spawn_points = $PlayerSpawn.get_children()

var players_spawned := {}

func _ready():
	NetworkManager.game_state = "lobby"
	print("LOBBY READY | game_state = ", NetworkManager.game_state)

	GameUi.reset_ui()
	GameUi.update_clipboard_mode()

	NetworkManager.level_selected = false
	update_dispatch_board()

	multiplayer.peer_connected.connect(_on_peer_connected)

	if multiplayer.is_server():
		_spawn_player.rpc(multiplayer.get_unique_id())


func _on_peer_connected(id):
	if multiplayer.is_server():
		_spawn_player.rpc(id)


@rpc("any_peer", "call_local")
func _spawn_player(peer_id: int):
	if players_spawned.has(peer_id):
		return

	var player_scene = preload("res://Scenes/Player/player.tscn")
	var player = player_scene.instantiate()

	add_child(player)

	var index = players_spawned.size() % spawn_points.size()
	player.global_transform.origin = spawn_points[index].global_transform.origin

	player.set_multiplayer_authority(peer_id)

	players_spawned[peer_id] = player

	print("Spawned player: " + str(peer_id))


func _process(_delta):
	update_dispatch_board()


func update_dispatch_board():
	if not NetworkManager.level_selected:
		level_label_3d.visible = false
		level_label_3d.text = ""
		return

	level_label_3d.visible = true
	level_label_3d.text = "NEXT JOB\n" + NetworkManager.selected_level_display_name
