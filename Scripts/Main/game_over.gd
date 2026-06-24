extends Control

@onready var lobby = "res://Scenes/Main/lobby.tscn"

func _ready():

	NetworkManager.game_state = "menu"
	GameUi.root_ui.visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _on_continue_pressed():

	GameUi.show_all_ui()
	

	NetworkManager.game_state = "lobby"

	
	
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	GameUi.root_ui.visible = true
	

	NetworkManager.level_selected = false
	NetworkManager.level_complete = false
	NetworkManager.job_complete = false
	NetworkManager.delivery_batch_complete = false

	NetworkManager.selected_level = ""
	NetworkManager.selected_level_display_name = ""
	
	GameUi.reset_ui()
	
	get_tree().change_scene_to_file(
		"res://Scenes/Main/lobby.tscn"
	)
