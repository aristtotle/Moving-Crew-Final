extends Control

@onready var host_btn: Button = $HostButton
@onready var join_btn: Button = $VBoxContainer/JoinButton
@onready var ip_field: LineEdit = $VBoxContainer/JoinCodeField
@onready var code_label: Label = $CodeLabel
@onready var player_list: VBoxContainer = $PlayerList
@onready var room_code_label: Label = $RoomCode


func _ready() -> void:
	print("TITLE READY")

	NetworkManager.game_state = "menu"

	host_btn.pressed.connect(_on_host)
	join_btn.pressed.connect(_on_join)

	if NetworkManager.has_signal("room_code_updated"):
		NetworkManager.room_code_updated.connect(_on_room_code_updated)

	if NetworkManager.has_signal("session_status_changed"):
		NetworkManager.session_status_changed.connect(_on_session_status_changed)

	if NetworkManager.has_signal("tube_error_received"):
		NetworkManager.tube_error_received.connect(_on_tube_error_received)

	if NetworkManager.multiplayer != null:
		NetworkManager.multiplayer.peer_connected.connect(_update_player_list)
		NetworkManager.multiplayer.peer_disconnected.connect(_update_player_list)

	ip_field.placeholder_text = "Enter room code"
	code_label.text = ""
	room_code_label.text = "Room Code: "

	_update_player_list(0)



func _on_host() -> void:
	code_label.text = "Creating room..."
	room_code_label.text = "Room Code: ..."

	NetworkManager.host_game()



func _on_join() -> void:
	var code := ip_field.text.strip_edges()

	if code == "":
		code_label.text = "Enter a room code."
		return

	code_label.text = "Joining room..."

	NetworkManager.join_game(code)



func _on_room_code_updated(code: String) -> void:
	if code == "":
		room_code_label.text = "Room Code: "
	else:
		room_code_label.text = "Room Code: " + code
		code_label.text = "Room created!"

		# automatically move host to lobby
		await get_tree().create_timer(3.0).timeout

		if multiplayer.is_server():
			_start_game.rpc()



func _on_session_status_changed(joined: bool) -> void:
	if joined:
		code_label.text = "Connected!"
		_update_player_list(0)
	else:
		code_label.text = "Disconnected"



func _update_player_list(_id) -> void:

	for child in player_list.get_children():
		child.queue_free()

	if "players" in NetworkManager:
		for id in NetworkManager.players:
			var label := Label.new()
			label.text = "Player " + str(id)
			player_list.add_child(label)



func _on_tube_error_received(message: String) -> void:
	code_label.text = "Error: " + message



@rpc("call_local", "reliable")
func _start_game() -> void:
	get_tree().change_scene_to_file("res://Scenes/Main/lobby.tscn")
