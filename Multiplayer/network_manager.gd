extends Node

const MAX_PEERS: int = 4

signal player_connected(peer_id: int)
signal player_disconnected(peer_id: int)
signal connection_succeeded
signal connection_failed

signal room_code_updated(code: String)
signal session_status_changed(joined: bool)
signal tube_error_received(message: String)

var level_selected: bool = false
var level_complete: bool = false

var selected_level: String = "res://Scenes/Main/house.tscn"
var selected_level_display_name: String = "Neighborhood"
var game_state: String = "menu" # "menu", "lobby", "in_game"

var players: Dictionary = {}
var peer_order: Array[int] = []

var session_code: String = ""
var is_host: bool = false
var is_in_session: bool = false

var delivery_batch_complete := false
var job_complete := false

# -----------------------
# PROGRESSION
# -----------------------
var level_order: Array[String] = [
	"res://Scenes/Main/house.tscn",
	"res://Scenes/Main/mountain.tscn",
	"res://Scenes/Main/lake.tscn",
	"res://Scenes/Main/airplane.tscn"
]

var level_display_names := {
	"res://Scenes/Main/house.tscn": "Neighborhood",
	"res://Scenes/Main/mountain.tscn": "Mountain",
	"res://Scenes/Main/lake.tscn": "Lake",
	"res://Scenes/Main/airplane.tscn": "Airplane"
}

var unlocked_levels := {
	"res://Scenes/Main/house.tscn": true,
	"res://Scenes/Main/mountain.tscn": false,
	"res://Scenes/Main/lake.tscn": false,
	"res://Scenes/Main/airplane.tscn": false
}

var completed_levels := {
	"res://Scenes/Main/house.tscn": false,
	"res://Scenes/Main/mountain.tscn": false,
	"res://Scenes/Main/lake.tscn": false,
	"res://Scenes/Main/airplane.tscn": false
}

@onready var tube_client: TubeClient = $TubeClient


func _ready() -> void:
	print("NETWORK MANAGER READY")
	print("TubeClient exists: ", tube_client != null)

	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

	tube_client.session_created.connect(_on_session_created)
	tube_client.session_joined.connect(_on_session_joined)
	tube_client.session_left.connect(_on_session_left)
	tube_client.error_raised.connect(_on_tube_error)

	print("NetworkManager ready.")


func _reset_session() -> void:
	players.clear()
	peer_order.clear()
	level_selected = false
	level_complete = false
	selected_level = "res://Scenes/Main/house.tscn"
	selected_level_display_name = "Neighborhood"
	game_state = "menu"
	session_code = ""
	is_host = false
	is_in_session = false
	room_code_updated.emit("")
	session_status_changed.emit(false)
	
	unlocked_levels = {
		"res://Scenes/Main/house.tscn": true,
		"res://Scenes/Main/mountain.tscn": false,
		"res://Scenes/Main/lake.tscn": false,
		"res://Scenes/Main/airplane.tscn": false
	}

	completed_levels = {
		"res://Scenes/Main/house.tscn": false,
		"res://Scenes/Main/mountain.tscn": false,
		"res://Scenes/Main/lake.tscn": false,
		"res://Scenes/Main/airplane.tscn": false
	}


func _register_peer(id: int) -> void:
	players[id] = true
	if not peer_order.has(id):
		peer_order.append(id)


func _unregister_peer(id: int) -> void:
	players.erase(id)
	peer_order.erase(id)


func _register_local_peer_if_needed() -> void:
	var my_id := multiplayer.get_unique_id()

	if my_id <= 0:
		return

	if players.has(my_id):
		return

	_register_peer(my_id)
	player_connected.emit(my_id)

# -----------------------
# HOSTING / JOINING
# -----------------------
func host_game() -> void:
	_reset_session()
	game_state = "menu"
	is_host = true
	print("Creating Tube session...")
	tube_client.create_session()


func join_game(code: String) -> void:
	_reset_session()
	code = code.strip_edges()

	if code == "":
		print("Join failed: empty room code.")
		tube_error_received.emit("Enter a room code.")
		connection_failed.emit()
		return

	game_state = "menu"
	is_host = false
	print("Joining Tube session: ", code)
	tube_client.join_session(code)


func host() -> void:
	host_game()


func join(code: String) -> void:
	join_game(code)


func leave_game() -> void:
	if is_in_session:
		tube_client.leave_session()
	else:
		_reset_session()


# -----------------------
# TUBE CALLBACKS
# -----------------------
func _on_session_created() -> void:
	session_code = tube_client.session_id
	is_in_session = true
	room_code_updated.emit(session_code)
	session_status_changed.emit(true)

	print("Session created. Code: ", session_code)

	#_register_local_peer_if_needed()
	connection_succeeded.emit()


func _on_session_joined() -> void:
	session_code = tube_client.session_id
	is_in_session = true
	room_code_updated.emit(session_code)
	session_status_changed.emit(true)

	print("Session joined. Code: ", session_code)

	#_register_local_peer_if_needed()


func _on_session_left() -> void:
	print("Session left.")
	_reset_session()
	
func quit_game() -> void:

	print("Leaving multiplayer session")

	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()

	multiplayer.multiplayer_peer = null

	game_state = "menu"

	if "players" in self:
		players.clear()

	if has_signal("room_code_updated"):
		room_code_updated.emit("")

	if has_signal("session_status_changed"):
		session_status_changed.emit(false)

	print("Multiplayer session cleared")


func _on_tube_error(code, message) -> void:
	print("Tube error: ", code, " | ", message)

	# Tube error 4 = ONLINE_SIGNALING_FAILED.
	# If the session already exists or peers are connecting/connected,
	# DO NOT show this as an error and DO NOT emit connection_failed.
	if int(code) == 4:
		if is_in_session or players.size() > 0 or session_code != "":
			print("Ignoring tracker failure because session/peers already exist.")
			return

	tube_error_received.emit(str(message))
	connection_failed.emit()

# -----------------------
# MULTIPLAYER CALLBACKS
# -----------------------
func _on_peer_connected(id: int) -> void:
	_register_peer(id)
	print("Peer connected: " + str(id))
	player_connected.emit(id)


func _on_peer_disconnected(id: int) -> void:
	_unregister_peer(id)
	print("Peer disconnected: " + str(id))
	player_disconnected.emit(id)


func _on_connected() -> void:
	var my_id := multiplayer.get_unique_id()
	_register_peer(my_id)
	is_in_session = true
	print("Successfully connected to server. Local peer ID: " + str(my_id))
	connection_succeeded.emit()
	session_status_changed.emit(true)


func _on_failed() -> void:
	print("Connection failed.")
	connection_failed.emit()
	tube_error_received.emit("Connection failed.")


func _on_server_disconnected() -> void:
	print("Server disconnected.")
	_reset_session()
	get_tree().change_scene_to_file("res://Scenes/Main/title_screen.tscn")


# -----------------------
# LEVEL / PROGRESSION HELPERS
# -----------------------
func get_level_display_name_from_path(scene_path: String) -> String:
	if level_display_names.has(scene_path):
		return level_display_names[scene_path]
	return "Unknown Job"


func is_level_unlocked(scene_path: String) -> bool:
	return unlocked_levels.get(scene_path, false)


func mark_level_complete(scene_path: String) -> void:
	completed_levels[scene_path] = true

	var index: int = level_order.find(scene_path)
	if index != -1 and index + 1 < level_order.size():
		var next_level: String = level_order[index + 1]
		unlocked_levels[next_level] = true

	print("Completed level: ", scene_path)
	print("Unlocked levels: ", unlocked_levels)


func get_next_available_level() -> String:
	for level_path: String in level_order:
		if unlocked_levels.get(level_path, false) and not completed_levels.get(level_path, false):
			return level_path

	return level_order[0]
	
	
@rpc("any_peer", "reliable")
func request_debug_load_level(scene_path: String) -> void:
	if not multiplayer.is_server():
		return

	debug_load_level.rpc(scene_path)


@rpc("authority", "reliable", "call_local")
func debug_load_level(scene_path: String) -> void:
	selected_level = scene_path
	selected_level_display_name = get_level_display_name_from_path(scene_path)
	level_selected = true
	level_complete = false
	game_state = "in_game"

	get_tree().change_scene_to_file(scene_path)
	
	
	
