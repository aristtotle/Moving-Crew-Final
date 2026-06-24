extends Node

@export var level_name := "House"

@onready var spawned_objects: Node3D = $"../SpawnedObjects"
@onready var object_spawn_points: Node = $"../ObjectSpawnPoints"

@export var deliveries_per_job := 5

var delivery_history := []
var delivery_condition_history := []

var current_delivery := 5
var max_deliveries := 5

var waiting_for_truck := false

var objectives := {}
var objective_rules := {}
var object_scenes := {}
var delivery_locations := {}
var original_spawn_positions := {}
@export var objective_minimum := 4
@export var objective_cap := 9

var delivered := {}
var elapsed_time := 0.0
var timer_running := true

@export var time_limit := 900.0
var remaining_time := 0.0

var delivered_item_ids := {}

const GAME_OVER_SCENE := "res://Scenes/Main/game_over.tscn"


func _ready():
	add_to_group("level_manager")
	_apply_level_config()

	NetworkManager.game_state = "in_game"
	GameUi.update_next_job_display()
	GameUi.reset_ui()
	GameUi.update_clipboard_mode()

	if multiplayer.is_server():
		randomize()
		generate_objectives()
		_sync_objectives.rpc(objectives)
		_generate_and_sync_spawn_plan()
	else:
		print("Client waiting for synced objectives...")
		
	if level_name == "House":
		remaining_time = time_limit
	else:
		remaining_time = 0.0


func _apply_level_config():
	_set_object_scenes()

	match level_name:
		"House":
			_apply_house_config()

		"Mountain":
			_apply_mountain_config()

		"Lake":
			_apply_lake_config()

		"Airplane":
			_apply_airplane_config()

		_:
			_apply_fallback_config()

	print("Loaded level config: ", level_name)
	print("Objective rules: ", objective_rules)
	print("Objective cap: ", objective_cap)
	print("Delivery locations: ", delivery_locations)


func _set_object_scenes():
	object_scenes = {
		"box": preload("res://Scenes/Objects/box.tscn"),
		"plant": preload("res://Scenes/Objects/plant.tscn"),
		"couch": preload("res://Scenes/Objects/Couch.tscn"),
		"coffee_table": preload("res://Scenes/Objects/coffee_table.tscn"),
		"tv": preload("res://Scenes/Objects/tv.tscn")
	}


func _apply_house_config():
	objective_cap = 9

	objective_rules = {
		"box": {"min": 1, "max": 6, "weight_class": "light"},
		"plant": {"min": 0, "max": 2, "weight_class": "light"},
		"tv": {"min": 0, "max": 1, "weight_class": "light"},
		"couch": {"min": 0, "max": 1, "weight_class": "heavy"},
		"coffee_table": {"min": 0, "max": 2, "weight_class": "heavy"}
	}

	delivery_locations = {
		"box": "Bedroom",
		"plant": "Backroom",
		"couch": "Living Room",
		"coffee_table": "Living Room",
		"tv": "Living Room"
	}

	# one object loop tester
	#objective_cap = 1
	#objective_rules = {
		#"box": {"min": 1, "max": 1, "weight_class": "light"}
	#}


func _apply_mountain_config():
	objective_cap = 7

	objective_rules = {
		"box": {"min": 3, "max": 5, "weight_class": "light"},
		"plant": {"min": 1, "max": 2, "weight_class": "light"},
		"couch": {"min": 1, "max": 1, "weight_class": "heavy"},
		"coffee_table": {"min": 1, "max": 1, "weight_class": "heavy"}
	}

	delivery_locations = {
		"box": "Cabin",
		"plant": "Peak",
		"couch": "Peak",
		"coffee_table": "Campsite"
	}

	# one object loop tester
	#objective_cap = 1
	#objective_rules = {
		#"box": {"min": 1, "max": 1, "weight_class": "light"}
	#}


func _apply_lake_config():
	objective_cap = 7

	objective_rules = {
		"box": {"min": 3, "max": 5, "weight_class": "light"},
		"plant": {"min": 1, "max": 2, "weight_class": "light"},
		"couch": {"min": 0, "max": 1, "weight_class": "heavy"},
		"coffee_table": {"min": 0, "max": 1, "weight_class": "heavy"}
	}

	delivery_locations = {
		"box": "Other Bank",
		"plant": "Other Bank",
		"couch": "Other Bank",
		"coffee_table": "Other Bank"
	}

	# one object loop tester
	#objective_cap = 1
	#objective_rules = {
		#"box": {"min": 1, "max": 1, "weight_class": "light"}
	#}


func _apply_airplane_config():
	objective_cap = 7

	objective_rules = {
		"box": {"min": 3, "max": 5, "weight_class": "light"},
		"plant": {"min": 1, "max": 2, "weight_class": "light"},
		"couch": {"min": 0, "max": 1, "weight_class": "heavy"},
		"coffee_table": {"min": 0, "max": 1, "weight_class": "heavy"}
	}

	delivery_locations = {
		"box": "Other Plane",
		"plant": "Other Plane",
		"couch": "Other Plane",
		"coffee_table": "Other Plane"
	}

	# one object loop tester
	#objective_cap = 1
	#objective_rules = {
		#"box": {"min": 1, "max": 1, "weight_class": "light"}
	#}


func _apply_fallback_config():
	objective_cap = 1

	objective_rules = {
		"box": {"min": 1, "max": 1, "weight_class": "light"}
	}

	delivery_locations = {
		"box": "The Backrooms",
		"plant": "The Backrooms",
		"couch": "The Backrooms",
		"coffee_table": "The Backrooms"
	}


func _process(delta):

	if not timer_running:
		return
	if level_name == "House":
		remaining_time -= delta
		if remaining_time <= 0:
			remaining_time = 0
			timer_running = false
			_game_over()
		GameUi.update_timer(remaining_time)
	else:
		elapsed_time += delta
		GameUi.update_timer(elapsed_time)


func generate_objectives():

	objectives.clear()

	var total_so_far := 0

	while total_so_far < objective_minimum:

		objectives.clear()
		total_so_far = 0

		for item_name in objective_rules.keys():

			var rule = objective_rules[item_name]
			var count = randi_range(rule["min"], rule["max"])

			if total_so_far + count > objective_cap:
				count = max(0, objective_cap - total_so_far)

			if count > 0:
				objectives[item_name] = count
				total_so_far += count

	print("Generated objectives: ", objectives)
	print("Total objects: ", total_so_far)


func _apply_objectives():
	delivered.clear()
	delivered_item_ids.clear()

	for key in objectives.keys():
		delivered[key] = 0

	GameUi.setup_objectives(objectives)
	


@rpc("authority", "reliable", "call_local")
func _sync_objectives(new_objectives: Dictionary):
	objectives = new_objectives.duplicate(true)
	_apply_objectives()

	print("Synced objectives: ", objectives)


func _generate_and_sync_spawn_plan():
	var spawn_plan := _build_spawn_plan()
	_spawn_objects_from_plan.rpc(spawn_plan)


func _build_spawn_plan() -> Array:
	var plan: Array = []
	var available_points: Array = object_spawn_points.get_children()
	available_points.shuffle()

	var spawn_id := 0

	for item_type in objectives.keys():
		var amount: int = objectives[item_type]

		for i in range(amount):
			if available_points.is_empty():
				push_error("Not enough object spawn points for generated objectives.")
				return plan

			var marker = available_points.pop_back()

			if not marker is Node3D:
				push_error("Invalid spawn point: " + str(marker))
				continue

			plan.append({
				"spawn_id": spawn_id,
				"item_type": item_type,
				"position": marker.global_position,
				"rotation": marker.global_rotation
			})

			spawn_id += 1

	print("Spawn plan built: ", plan)
	return plan


@rpc("authority", "reliable", "call_local")
func _spawn_objects_from_plan(spawn_plan: Array):
	if spawned_objects == null:
		push_error("spawned_objects is null")
		return

	for child in spawned_objects.get_children():
		spawned_objects.remove_child(child)
		child.free()

	for entry in spawn_plan:
		var item_type: String = entry["item_type"]
		var spawn_id: int = entry["spawn_id"]

		if not object_scenes.has(item_type):
			push_error("No scene mapped for item type: " + item_type)
			continue

		var scene: PackedScene = object_scenes[item_type]
		var instance = scene.instantiate()

		instance.name = "%s_%d" % [item_type, spawn_id]
		instance.set_multiplayer_authority(1)

		spawned_objects.add_child(instance)

		if instance is Node3D:
			instance.global_position = entry["position"]
			instance.global_rotation = entry["rotation"]

			original_spawn_positions[instance.name] = {
				"position": entry["position"],
				"rotation": entry["rotation"]
			}

	print("Spawned objects from plan.")


func register_delivery(item: ItemBase):
	if not multiplayer.is_server():
		return

	if item == null:
		return

	var type = item.item_type

	if not objectives.has(type):
		return

	if not delivered.has(type):
		delivered[type] = 0

	var item_id := str(item.get_path())

	if delivered_item_ids.has(item_id):
		return

	delivered_item_ids[item_id] = type
	delivered[type] += 1

	print("DELIVERED:", item.name, " | ", delivered[type], "/", objectives[type])

	GameUi.update_objective(type, delivered[type], objectives[type])
	_rpc_update_objective.rpc(type, delivered[type])

	_check_completion()
	
func unregister_delivery(item: ItemBase):
	if not multiplayer.is_server():
		return

	if item == null:
		return

	var item_id := str(item.get_path())

	if not delivered_item_ids.has(item_id):
		return

	var type = delivered_item_ids[item_id]

	delivered_item_ids.erase(item_id)

	if delivered.has(type):
		delivered[type] = max(0, delivered[type] - 1)

	print("REMOVED DELIVERY:", item.name, " | ", delivered[type], "/", objectives[type])

	GameUi.update_objective(type, delivered[type], objectives[type])
	_rpc_update_objective.rpc(type, delivered[type])


func _check_completion():
	if not multiplayer.is_server():
		return

	for key in objectives.keys():
		if delivered[key] < objectives[key]:
			return

	_complete_level()
	



func get_average_condition_for_item_type(item_type: String) -> float:
	if spawned_objects == null:
		return 100.0

	var total_condition := 0.0
	var count := 0

	for child in spawned_objects.get_children():
		if child is ItemBase and child.item_type == item_type:
			total_condition += child.condition
			count += 1

	if count == 0:
		return 100.0

	return total_condition / count


func get_condition_list_for_item_type(item_type: String) -> Array:
	var result := []

	if spawned_objects == null:
		return result

	for child in spawned_objects.get_children():
		if child is ItemBase and child.item_type == item_type:
			result.append(child.condition)

	return result


func get_delivery_location_for_item(item_type: String) -> String:
	if delivery_locations.has(item_type):
		return delivery_locations[item_type]

	return "UNKNOWN"


func get_level_display_name() -> String:
	match level_name:
		"House":
			return "Neighborhood"
		"Mountain":
			return "Mountain"
		"Lake":
			return "Lake"
		"Airplane":
			return "Airplane"
		_:
			return level_name


func _complete_level():

	var delivery_avg := get_overall_average_condition()

	delivery_history.append({
		"delivery_number": current_delivery,
		"objects": objectives.duplicate(true),
		"delivered": delivered.duplicate(true),
		"average_condition": delivery_avg
	})

	delivery_condition_history.append(delivery_avg)

	timer_running = false

	waiting_for_truck = true
	NetworkManager.delivery_batch_complete = true


	if current_delivery >= max_deliveries:

		NetworkManager.job_complete = true

		GameUi.show_completion_popup("JOB COMPLETE\nRETURN TO TRUCK")
		_rpc_show_completion_popup.rpc("JOB COMPLETE\nRETURN TO TRUCK")

		print("Job complete.")
		return


	GameUi.show_completion_popup("RETURN TO TRUCK")
	_rpc_show_completion_popup.rpc("RETURN TO TRUCK")

	print("Delivery complete. Return to truck.")
	
	
func start_next_delivery():

	waiting_for_truck = false

	current_delivery += 1

	delivered.clear()
	delivered_item_ids.clear()
	timer_running = true
	NetworkManager.delivery_batch_complete = false
	NetworkManager.job_complete = false
	GameUi.hide_completion_popup()
	_rpc_hide_completion_popup.rpc()
	generate_objectives()
	_sync_objectives.rpc(objectives)
	_generate_and_sync_spawn_plan()
	print("Starting delivery ", current_delivery, "/", max_deliveries)
	
	
func get_report_data() -> Dictionary:

	var total := 0.0

	for condition in delivery_condition_history:
		total += condition


	var avg := 100.0

	if delivery_condition_history.size() > 0:
		avg = total / delivery_condition_history.size()


	return {
		"level_name": get_level_display_name(),
		"elapsed_time": elapsed_time,
		"average_condition": avg,
		"rating": calculate_level_rating(avg),
		"deliveries": delivery_history
	}
	

func get_overall_average_condition() -> float:
	if spawned_objects == null:
		return 100.0

	var total := 0.0
	var count := 0

	for child in spawned_objects.get_children():
		if child is ItemBase:
			total += child.condition
			count += 1

	if count <= 0:
		return 100.0

	return total / count


func calculate_level_rating(avg_condition: float) -> String:
	if avg_condition >= 95.0:
		return "S"
	elif avg_condition >= 85.0:
		return "A"
	elif avg_condition >= 70.0:
		return "B"
	elif avg_condition >= 55.0:
		return "C"

	return "D"
	
	
func _game_over():

	print("TIME EXPIRED")

	if multiplayer.is_server():
		_load_game_over.rpc()
		
		
func _input(event):

	if event is InputEventKey:
		if event.pressed and event.keycode == KEY_P:

			if multiplayer.is_server():
				_reset_all_objects.rpc()



@rpc("authority", "reliable", "call_local")
func _reset_all_objects():

	print("RESETTING ALL OBJECTS")


	for obj in spawned_objects.get_children():

		if not original_spawn_positions.has(obj.name):
			continue


		var spawn_data = original_spawn_positions[obj.name]


		# Reset physics if it's a rigidbody
		if obj is RigidBody3D:
			obj.linear_velocity = Vector3.ZERO
			obj.angular_velocity = Vector3.ZERO
			obj.sleeping = true


		obj.global_position = spawn_data["position"]
		obj.global_rotation = spawn_data["rotation"]


	print("Objects reset")


@rpc("authority", "reliable", "call_local")
func _rpc_update_objective(item_type: String, current: int):
	if not delivered.has(item_type):
		delivered[item_type] = 0

	delivered[item_type] = current
	GameUi.update_objective(item_type, current, objectives[item_type])
	
@rpc("authority", "call_local")
func _rpc_show_completion_popup(text: String):
	GameUi.show_completion_popup(text)


@rpc("authority", "call_local")
func _rpc_hide_completion_popup():
	GameUi.hide_completion_popup()


@rpc("authority", "call_local")
func _rpc_show_completion():
	#GameUi.show_completion()
	pass
	
@rpc("authority", "reliable", "call_local")
func _load_game_over():
	get_tree().change_scene_to_file(GAME_OVER_SCENE)
