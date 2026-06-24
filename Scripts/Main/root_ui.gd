extends CanvasLayer

const HOUSE_SCENE := "res://Scenes/Main/house.tscn"
const MOUNTAIN_SCENE := "res://Scenes/Main/mountain.tscn"
const LAKE_SCENE := "res://Scenes/Main/lake.tscn"
const AIRPLANE_SCENE := "res://Scenes/Main/airplane.tscn"

const handwritten_font := preload("res://Assets/Fonts/Handwritten-q67d.ttf")
const print_font := preload("res://Assets/Fonts/VollkornRegular-51aXv.ttf")

@onready var root_ui: Control = $RootUI
@onready var hover_label: Label = $RootUI/HoverInfo
#@onready var objectives_list: VBoxContainer = $RootUI/Clipboard/ObjectivesList
@onready var clipboard: Panel = $RootUI/Clipboard
@onready var quit_panel: Panel = $RootUI/QuitPanel
@onready var quit_button: Button = $RootUI/Clipboard/QuitButton
@onready var timer_label: Label = $RootUI/Clipboard/TimerLabel
@onready var level_select: Panel = $RootUI/LevelSelect
@onready var return_to_lobby_button: Button = $RootUI/LevelSelect/ReturnToLobby
@onready var level_1: Button = $RootUI/LevelSelect/LevelList/Level1
#@onready var level_2: Button = $RootUI/LevelSelect/LevelList/Level2
#@onready var level_3: Button = $RootUI/LevelSelect/LevelList/Level3
#@onready var level_4: Button = $RootUI/LevelSelect/LevelList/Level4

@onready var report_panel: Panel = $RootUI/Report
@onready var continue_button: Button = $RootUI/Report/ContinueButton
@onready var interact_label: Label = $RootUI/InteractLabel
@onready var objectives_list_top_left: VBoxContainer = $RootUI/ObjectivesListTopLeft
@onready var held_item_label: Label = $RootUI/HeldItemLabel
@onready var objectives_rows: VBoxContainer = $RootUI/Clipboard/ObjectivesRows
@onready var hover_panel: Panel = $RootUI/HoverPanel
@onready var hover_text: Label = $RootUI/HoverPanel/HoverLabel
@onready var x_out_button: Button = $RootUI/Clipboard/XOut

@onready var next_job_panel: Panel = $RootUI/NextJobPanel
@onready var next_job_header: Label = $RootUI/NextJobPanel/NextJobHeader
@onready var next_job_label: Label = $RootUI/NextJobPanel/NextJobLabel

@onready var report_title: Label = $RootUI/Report/ReportTitle
@onready var report_time: Label = $RootUI/Report/ReportTime
@onready var report_rating: Label = $RootUI/Report/ReportRating
@onready var report_condition: Label = $RootUI/Report/ReportCondition
@onready var report_rows: VBoxContainer = $RootUI/Report/ReportRows

@onready var completion_popup = $RootUI/CompletionPopup
@onready var completion_popup_label = $RootUI/CompletionPopup/Label

var objective_rows := {}
var objective_labels_top_left := {}
var clipboard_open := false
var report_open := false

var debug_level_select_open := false


func _ready():
	root_ui.visible = NetworkManager.game_state != "menu"
	clipboard.visible = false
	level_select.visible = false
	report_panel.visible = false
	hover_label.visible = false
	interact_label.visible = false
	quit_panel.visible = false
	hover_panel.visible = false
	hover_panel.z_index = 100
	hover_text.autowrap_mode = TextServer.AUTOWRAP_OFF

	next_job_header.text = "NEXT JOB"
	next_job_panel.visible = false
	update_next_job_display()

	update_level_select_buttons()

	if not multiplayer.is_server():
		level_1.disabled = true
		#level_2.disabled = true
		#level_3.disabled = true
		#level_4.disabled = true
	
	report_title.add_theme_font_override("font", print_font)
	report_title.add_theme_color_override("font_color", Color("#252525"))

	report_time.add_theme_font_override("font", print_font)
	report_time.add_theme_color_override("font_color", Color("#252525"))

	report_rating.add_theme_font_override("font", print_font)
	report_rating.add_theme_color_override("font_color", Color("#252525"))

	report_condition.add_theme_font_override("font", print_font)
	report_condition.add_theme_color_override("font_color", Color("#252525"))

	timer_label.add_theme_font_override("font", print_font)
	timer_label.add_theme_color_override("font_color", Color("#252525"))


func _process(_delta: float) -> void:
	if clipboard.visible:
		_refresh_all_condition_bars()


func update_level_select_buttons():
	if not multiplayer.is_server():
		return

	level_1.disabled = false
	#level_2.disabled = false
	#level_3.disabled = false
	#level_4.disabled = false

	level_1.text = "     Level 1     "
	#level_2.text = "Mountain"
	#level_3.text = "Lake"
	#level_4.text = "Airplane"


func update_next_job_display():
	if not is_instance_valid(next_job_panel):
		return

	if not NetworkManager.level_selected:
		next_job_panel.visible = false
		next_job_label.text = ""
		return

	if NetworkManager.game_state == "in_game":
		next_job_panel.visible = false
		next_job_label.text = ""
		return

	next_job_panel.visible = true
	next_job_label.text = NetworkManager.selected_level_display_name


func reset_ui():

	clipboard_open = false
	report_open = false

	# Clear objective UI rows
	for child in objectives_rows.get_children():
		child.queue_free()

	for child in objectives_list_top_left.get_children():
		child.queue_free()

	# Clear report rows
	for child in report_rows.get_children():
		child.queue_free()

	root_ui.visible = NetworkManager.game_state != "menu"

	clipboard.visible = false
	level_select.visible = false
	report_panel.visible = false
	quit_panel.visible = false

	hover_label.visible = false
	hover_label.text = ""

	interact_label.visible = false
	interact_label.text = ""

	hover_panel.visible = false
	hover_panel.z_index = 100

	hover_text.text = ""

	# Clear objective tracking dictionaries
	objective_rows.clear()
	objective_labels_top_left.clear()

	# Reset held item display
	held_item_label.text = "Hand"

	# Reset timer display
	timer_label.text = "00:00"

	# Reset report labels
	report_title.text = ""
	report_time.text = ""
	report_rating.text = ""
	report_condition.text = ""

	# Completely clear next job preview
	next_job_panel.visible = false
	next_job_label.text = ""

	update_level_select_buttons()
	update_next_job_display()

	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func toggle_clipboard():
	if NetworkManager.game_state == "menu":
		return

	if NetworkManager.level_complete:
		clipboard_open = !clipboard_open
		report_open = clipboard_open

		clipboard.visible = false
		report_panel.visible = report_open
		level_select.visible = false

		if report_open:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

		return

	clipboard_open = !clipboard_open

	if clipboard_open:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	update_clipboard_mode()


func update_clipboard_mode():
	if NetworkManager.game_state == "lobby":
		update_level_select_buttons()
		
		return_to_lobby_button.visible = false
		level_select.visible = clipboard_open
		clipboard.visible = false
		report_panel.visible = false
	else:
		level_select.visible = false
		clipboard.visible = clipboard_open

		if not NetworkManager.level_complete:
			report_panel.visible = false
			
func show_return_to_truck(current_delivery: int, max_deliveries: int):
	clipboard_open = true

	clipboard.visible = true
	level_select.visible = false
	report_panel.visible = false

	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	# temporary
	timer_label.text = "Delivery %d/%d Complete\nReturn To Truck" % [
		current_delivery,
		max_deliveries
	]

func show_completion_popup(text: String):
	completion_popup.visible = true
	completion_popup_label.text = text


func hide_completion_popup():
	completion_popup.visible = false
	

func show_completion():
	clipboard_open = true
	report_open = true

	clipboard.visible = false
	level_select.visible = false
	report_panel.visible = true
	hover_panel.visible = false

	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	_build_report()
	
func _build_report() -> void:
	for child in report_rows.get_children():
		child.queue_free()

	var level_manager = get_tree().get_first_node_in_group("level_manager")
	if level_manager == null or not level_manager.has_method("get_report_data"):
		report_title.text = "JOB COMPLETE"
		report_time.text = ""
		report_rating.text = "Rating: ?"
		report_condition.text = ""
		return

	var data: Dictionary = level_manager.get_report_data()

	report_title.text = "%s COMPLETE" % str(data["level_name"]).to_upper()

	var time: float = data["elapsed_time"]
	var seconds := int(time) % 60
	var minutes := int(time) / 60
	
	report_time.text = "%02d:%02d" % [minutes, seconds]
	report_rating.text = "Grade: %s" % data["rating"]
	report_condition.text = "Avg: %d%%" % int(data["average_condition"])
	
	# Header
	var deliveries: Array = data["deliveries"]
	
	for delivery in deliveries:
		
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(0, 26)
		
		var delivery_number := int(delivery["delivery_number"])
		
		var object_total := 0
		
		for value in delivery["objects"].values():
			object_total += int(value)
			
		var avg_condition := float(delivery["average_condition"])
		
		row.add_child(
			_make_report_cell(
				"House %d" % delivery_number,
				150,
				HORIZONTAL_ALIGNMENT_LEFT
			)
		)
		
		row.add_child(
			_make_report_cell(
				"%d Objects" % object_total,
				120,
				HORIZONTAL_ALIGNMENT_CENTER
			)
		)
		
		row.add_child(
			_make_report_cell(
				"%d%%" % int(avg_condition),
				80,
				HORIZONTAL_ALIGNMENT_CENTER
			)
		)
		
		report_rows.add_child(row)
		
func _make_report_cell(text: String, width: float, alignment: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", handwritten_font)
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override(
			"font_color",
			Color("#252525")
		)
	label.text = text
	label.custom_minimum_size = Vector2(width, 24)
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	return label


func setup_objectives(objectives: Dictionary):
	for child in objectives_rows.get_children():
		child.queue_free()

	for child in objectives_list_top_left.get_children():
		child.queue_free()

	objective_rows.clear()
	objective_labels_top_left.clear()

	for item_type in objectives.keys():

		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.custom_minimum_size = Vector2(0, 26)

		var condition_wrap := MarginContainer.new()
		condition_wrap.custom_minimum_size = Vector2(90, 24)

		var condition_bar := ProgressBar.new()
		condition_bar.min_value = 0
		condition_bar.max_value = 100
		condition_bar.value = 100
		condition_bar.show_percentage = false
		condition_bar.custom_minimum_size = Vector2(90, 18)
		condition_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		condition_bar.mouse_filter = Control.MOUSE_FILTER_STOP
		condition_bar.mouse_entered.connect(_on_condition_bar_hover.bind(item_type))
		condition_bar.mouse_exited.connect(_on_condition_bar_hover_exit)

		condition_wrap.add_child(condition_bar)

		var item_wrap := MarginContainer.new()
		item_wrap.custom_minimum_size = Vector2(95, 24)

		var item_label := Label.new()
		item_label.text = _format_item_name(item_type)
		item_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

		item_label.add_theme_font_override("font", handwritten_font)
		item_label.add_theme_font_size_override("font_size", 18)
		item_label.add_theme_color_override(
			"font_color",
			Color("#252525")
		)

		item_wrap.add_child(item_label)

		var delivered_wrap := MarginContainer.new()
		delivered_wrap.custom_minimum_size = Vector2(70, 24)

		var delivered_label := Label.new()
		delivered_label.text = "[0/%d]" % objectives[item_type]
		delivered_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

		delivered_label.add_theme_font_override("font", handwritten_font)
		delivered_label.add_theme_font_size_override("font_size", 18)
		delivered_label.add_theme_color_override(
			"font_color",
			Color("#252525")
		)

		delivered_wrap.add_child(delivered_label)

		var location_wrap := MarginContainer.new()
		location_wrap.custom_minimum_size = Vector2(95, 24)

		var location_label := Label.new()
		location_label.text = _get_delivery_location_for_item(item_type)
		location_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

		location_label.add_theme_font_override("font", handwritten_font)
		location_label.add_theme_font_size_override("font_size", 18)
		location_label.add_theme_color_override(
			"font_color",
			Color("#252525")
		)

		location_wrap.add_child(location_label)

		row.add_child(condition_wrap)
		row.add_child(item_wrap)
		row.add_child(delivered_wrap)
		row.add_child(location_wrap)

		objectives_rows.add_child(row)

		objective_rows[item_type] = {
			"row": row,
			"condition_bar": condition_bar,
			"item_label": item_label,
			"delivered_label": delivered_label,
			"location_label": location_label
		}

		var top_left_label := Label.new()
		top_left_label.text = "%s: [0/%d]" % [
			_format_item_name(item_type),
			objectives[item_type]
		]

		top_left_label.add_theme_font_override("font", handwritten_font)
		top_left_label.add_theme_font_size_override("font_size", 18)
		

		objectives_list_top_left.add_child(top_left_label)
		objective_labels_top_left[item_type] = top_left_label

	_refresh_all_condition_bars()


func _refresh_all_condition_bars():
	for item_type in objective_rows.keys():
		var row_data = objective_rows[item_type]
		var condition_bar: ProgressBar = row_data["condition_bar"]
		var avg_condition := _get_average_condition_for_item_type(item_type)

		condition_bar.value = avg_condition
		_update_condition_bar_color(condition_bar, avg_condition)


func _update_condition_bar_color(bar: ProgressBar, value: float):
	var fill_style := StyleBoxFlat.new()
	var background_style := StyleBoxFlat.new()

	background_style.bg_color = Color(0.15, 0.15, 0.15, 0.85)

	if value >= 80:
		fill_style.bg_color = Color(0.2, 0.9, 0.2)
	elif value >= 50:
		fill_style.bg_color = Color(0.9, 0.8, 0.2)
	else:
		fill_style.bg_color = Color(0.9, 0.2, 0.2)

	bar.add_theme_stylebox_override("fill", fill_style)
	bar.add_theme_stylebox_override("background", background_style)


func update_objective(item_type: String, current: int, required: int):
	if objective_rows.has(item_type):
		var row_data = objective_rows[item_type]
		var delivered_label: Label = row_data["delivered_label"]
		var item_label: Label = row_data["item_label"]

		if current >= required:
			item_label.text = _format_item_name(item_type)
			delivered_label.text = "✔"
		else:
			item_label.text = _format_item_name(item_type)
			delivered_label.text = "[%d/%d]" % [current, required]

	if objective_labels_top_left.has(item_type):
		if current >= required:
			objective_labels_top_left[item_type].text = "%s: ✔" % _format_item_name(item_type)
		else:
			objective_labels_top_left[item_type].text = "%s: [%d/%d]" % [_format_item_name(item_type), current, required]

	_refresh_all_condition_bars()


func _on_condition_bar_hover(item_type: String):
	if not objective_rows.has(item_type):
		return

	var row_data = objective_rows[item_type]
	var condition_bar: ProgressBar = row_data["condition_bar"]

	hover_text.text = _build_condition_hover_text(item_type)
	hover_panel.visible = true

	await get_tree().process_frame

	var text_size = hover_text.get_theme_font("font").get_multiline_string_size(
		hover_text.text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		hover_text.get_theme_font_size("font_size")
	)

	hover_panel.size = text_size + Vector2(16, 12)

	var bar_pos = condition_bar.get_global_position()
	hover_panel.global_position = bar_pos + Vector2(0, -hover_panel.size.y - 6)


func _on_condition_bar_hover_exit():
	hover_panel.visible = false


func _build_condition_hover_text(item_type: String) -> String:
	var level_manager = get_tree().get_first_node_in_group("level_manager")
	if level_manager == null:
		return ""

	if not level_manager.has_method("get_condition_list_for_item_type"):
		return ""

	var condition_list: Array = level_manager.get_condition_list_for_item_type(item_type)
	if condition_list.is_empty():
		return ""

	var lines: Array[String] = []

	if condition_list.size() == 1:
		lines.append("%s    %d%%" % [_format_item_name(item_type), int(condition_list[0])])
	else:
		for i in range(condition_list.size()):
			lines.append("%s %d    %d%%" % [_format_item_name(item_type), i + 1, int(condition_list[i])])

	return "\n".join(lines)


func _get_delivery_location_for_item(item_type: String) -> String:
	var level_manager = get_tree().get_first_node_in_group("level_manager")
	if level_manager and level_manager.has_method("get_delivery_location_for_item"):
		return level_manager.get_delivery_location_for_item(item_type)

	return "Placeholder"


func _get_average_condition_for_item_type(item_type: String) -> float:
	var level_manager = get_tree().get_first_node_in_group("level_manager")
	if level_manager and level_manager.has_method("get_average_condition_for_item_type"):
		return level_manager.get_average_condition_for_item_type(item_type)

	return 100.0


func _format_item_name(item_type: String) -> String:
	match item_type:
		"coffee_table":
			return "Coffee Table"
		_:
			return item_type.capitalize()


func _get_level_display_name(scene_path: String) -> String:
	match scene_path:
		HOUSE_SCENE:
			return "Neighborhood"
		MOUNTAIN_SCENE:
			return "Mountain"
		LAKE_SCENE:
			return "Lake"
		AIRPLANE_SCENE:
			return "Airplane"
		_:
			return "Unknown Job"


func _unhandled_input(event: InputEvent) -> void:
	root_ui.visible = NetworkManager.game_state != "menu"

	if NetworkManager.game_state == "menu":
		return

	if event.is_action_pressed("clipboard") and not event.is_echo():
		toggle_clipboard()


func _on_continue_button_pressed() -> void:
	report_open = false
	report_panel.visible = false

	clipboard_open = true
	clipboard.visible = false
	level_select.visible = true
	return_to_lobby_button.visible = true
	update_level_select_buttons()

	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _on_return_to_lobby_pressed():

	NetworkManager.level_selected = false
	NetworkManager.selected_level = ""
	NetworkManager.selected_level_display_name = ""

	GameUi.reset_ui()

	NetworkManager.pending_scene = "res://Scenes/Main/lobby.tscn"

	get_tree().change_scene_to_file(
		"res://Scenes/UI/LoadingScreen.tscn"
	)

func _on_x_out_pressed() -> void:
	clipboard_open = false
	report_open = false

	clipboard.visible = false
	level_select.visible = false
	report_panel.visible = false
	hover_panel.visible = false

	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func show_hover(name: String, condition: float):
	hover_label.visible = true
	hover_label.text = "%s\nCondition: %d%%" % [name, int(condition)]


func hide_hover():
	hover_label.visible = false


func show_interact(text: String):
	interact_label.visible = true
	interact_label.text = text


func hide_interact():
	interact_label.visible = false


func select_level(scene_path: String):
	if multiplayer.is_server():
		_set_selected_level_network(scene_path)
	else:
		rpc_id(1, "_request_select_level", scene_path)


func _set_selected_level_network(scene_path: String):
	NetworkManager.selected_level = scene_path
	NetworkManager.level_selected = true
	NetworkManager.level_complete = false
	NetworkManager.selected_level_display_name = _get_level_display_name(scene_path)

	level_select.visible = false
	clipboard.visible = false
	clipboard_open = false
	report_open = false
	report_panel.visible = false
	hover_panel.visible = false

	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	update_level_select_buttons()
	update_next_job_display()
	_sync_selected_level.rpc(scene_path)

	print("Selected level: ", scene_path)


func set_held_item(item_type: String):
	if item_type == "":
		held_item_label.text = "Hand"
	else:
		held_item_label.text = _format_item_name(item_type)


func clear_held_item():
	held_item_label.text = "Hand"
	


@rpc("any_peer", "reliable")
func _request_select_level(scene_path: String):
	if multiplayer.is_server():
		_set_selected_level_network(scene_path)


@rpc("authority", "reliable", "call_local")
func _sync_selected_level(scene_path: String):
	NetworkManager.selected_level = scene_path
	NetworkManager.level_selected = true
	NetworkManager.level_complete = false
	NetworkManager.selected_level_display_name = _get_level_display_name(scene_path)

	level_select.visible = false
	clipboard.visible = false
	clipboard_open = false
	report_open = false
	report_panel.visible = false
	hover_panel.visible = false

	update_level_select_buttons()
	update_next_job_display()


@rpc("authority", "call_local")
func _set_level(scene_path: String):
	NetworkManager.selected_level = scene_path
	NetworkManager.level_selected = true
	NetworkManager.level_complete = false
	NetworkManager.selected_level_display_name = _get_level_display_name(scene_path)

	report_open = false
	report_panel.visible = false
	clipboard_open = false
	level_select.visible = false
	clipboard.visible = false
	hover_panel.visible = false

	update_level_select_buttons()
	update_next_job_display()

	print("Selected level: ", scene_path)


func _on_quit_button_pressed() -> void:
	quit_panel.visible = true


func _on_no_pressed() -> void:
	quit_panel.visible = false


func _on_yes_pressed() -> void:
	quit_panel.visible = false
	reset_ui()
	
	NetworkManager.leave_game()
	
	get_tree().change_scene_to_file("res://Multiplayer/title_screen.tscn")
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func update_timer(time: float):
	
	var total_seconds := int(max(time, 0))
	var seconds := total_seconds % 60
	var minutes := total_seconds / 60
	timer_label.text = "%02d:%02d" % [minutes, seconds]


func _on_settings_button_pressed() -> void:
	print("Settings/debug level selector disabled for multiplayer sync safety.")


func _on_level_1_pressed() -> void:
	select_level(HOUSE_SCENE)

func _on_level_2_pressed() -> void:
	select_level(MOUNTAIN_SCENE)

func _on_level_3_pressed() -> void:
	select_level(LAKE_SCENE)

func _on_level_4_pressed() -> void:
	select_level(AIRPLANE_SCENE)
	
	
#func _debug_load_level(scene_path: String) -> void:
	#debug_level_select_open = false
	#level_select.visible = false
	#Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
#
	#if multiplayer.is_server():
		#NetworkManager.debug_load_level.rpc(scene_path)
	#else:
		#NetworkManager.request_debug_load_level.rpc_id(1, scene_path)
	
	
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_level_select"):
		toggle_debug_level_select()
		
		
func toggle_debug_level_select() -> void:
	debug_level_select_open = not debug_level_select_open
	level_select.visible = debug_level_select_open

	if debug_level_select_open:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		
func hide_all_ui():

	root_ui.visible = false

func show_all_ui():

	root_ui.visible = true
