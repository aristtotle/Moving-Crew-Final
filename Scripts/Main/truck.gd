extends Node3D

@export var lobby_scene: String = "res://Scenes/Main/lobby.tscn"
@export var level_scene: String = "res://Scenes/Main/house.tscn"

@onready var area: Area3D = $Area3D

var player_in_range := false


func _ready():
	area.body_entered.connect(_on_enter)
	area.body_exited.connect(_on_exit)


func _on_enter(body):
	if body.is_in_group("player") and body.is_multiplayer_authority():
		player_in_range = true
		_update_truck_label()


func _on_exit(body):
	if body.is_in_group("player") and body.is_multiplayer_authority():
		player_in_range = false
		GameUi.hide_interact()


func _process(_delta):
	if player_in_range:
		_update_truck_label()

		if Input.is_action_just_pressed("interact"):
			print("Trying to use truck...")

			if multiplayer.is_server():
				_start_game()
			else:
				print("Requesting host to start game...")
				rpc_id(1, "_request_start_game")

@rpc("any_peer")
func _request_start_game():
	if multiplayer.is_server():
		print("Host received request")
		_start_game()


func _start_game():

	if NetworkManager.level_complete:

		var scene = NetworkManager.selected_level

		NetworkManager.level_complete = false
		NetworkManager.job_complete = false
		NetworkManager.delivery_batch_complete = false

		_change_scene.rpc(scene)
		return

	var level_manager = get_tree().get_first_node_in_group("level_manager")

	if level_manager != null:
		if level_manager.waiting_for_truck:

			if level_manager.current_delivery >= level_manager.max_deliveries:
				GameUi.show_completion()
				return

			level_manager.start_next_delivery()
			return

	if level_manager != null:

		if NetworkManager.job_complete:

			GameUi.show_completion()

			NetworkManager.job_complete = false
			NetworkManager.delivery_batch_complete = false

			return

		if NetworkManager.delivery_batch_complete:

			level_manager.start_next_delivery()

			return

	if NetworkManager.game_state != "lobby" and not NetworkManager.level_complete:
		return

	if not NetworkManager.level_selected:
		return

	var scene = NetworkManager.selected_level

	if scene == "" or scene == null:
		scene = level_scene

	print("Host starting level →", scene)

	NetworkManager.selected_level = scene
	NetworkManager.level_selected = true
	NetworkManager.level_complete = false
	NetworkManager.game_state = "in_game"

	GameUi.reset_ui()

	_change_scene.rpc(scene)
	
func _update_truck_label():

	var level_manager = get_tree().get_first_node_in_group("level_manager")
	if NetworkManager.game_state == "lobby":
		if NetworkManager.level_selected:
			GameUi.show_interact("[E] Start Job")
		else:
			GameUi.show_interact("Select a Job")
		return
	if level_manager == null:
		return
	if level_manager.waiting_for_truck:
		if level_manager.current_delivery >= level_manager.max_deliveries:
			GameUi.show_interact("[E] Report")
		else:
			GameUi.show_interact("[E] Next Delivery")
	else:
		GameUi.show_interact("Truck Disabled")

@rpc("authority", "call_local")
func _change_scene(scene_path: String):
	print("Loading scene:", scene_path)
	get_tree().change_scene_to_file(scene_path)
	
	
