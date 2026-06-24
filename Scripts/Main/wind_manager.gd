extends Node

@export var min_time_between_gusts := 15.0
@export var max_time_between_gusts := 30.0
@export var min_gust_duration := 3.0
@export var max_gust_duration := 6.0

@export var constant_player_push_strength := 1.2
@export var constant_object_push_strength := 8.0

@export var gust_player_push_strength := 6.0
@export var gust_object_push_strength := 18.0

@export var wind_direction := Vector3(1, 0, 0)

var gust_active := false
var gust_timer := 0.0
var next_gust_timer := 0.0


func _ready():
	randomize()
	wind_direction = wind_direction.normalized()
	_schedule_next_gust()


func _physics_process(delta):
	_apply_wind()

	if gust_active:
		gust_timer -= delta
		if gust_timer <= 0.0:
			gust_active = false
			_schedule_next_gust()
	else:
		next_gust_timer -= delta
		if next_gust_timer <= 0.0:
			_start_gust()


func _schedule_next_gust():
	next_gust_timer = randf_range(min_time_between_gusts, max_time_between_gusts)


func _start_gust():
	gust_active = true
	gust_timer = randf_range(min_gust_duration, max_gust_duration)
	print("WIND GUST STARTED")


func _apply_wind():
	var player_strength: float = constant_player_push_strength
	var object_strength: float = constant_object_push_strength

	if gust_active:
		player_strength += gust_player_push_strength
		object_strength += gust_object_push_strength

	for player in get_tree().get_nodes_in_group("player"):
		if _player_is_in_safe_zone(player):
			if player.has_method("set_wind_velocity"):
				player.set_wind_velocity(Vector3.ZERO)
			continue

		if player.has_method("set_wind_velocity"):
			player.set_wind_velocity(wind_direction * player_strength)

	for obj in get_tree().get_nodes_in_group("grabbable"):
		if not obj is RigidBody3D:
			continue

		if _object_is_in_safe_zone(obj):
			continue

		if "held" in obj and obj.held:
			continue

		obj.sleeping = false
		obj.apply_central_force(wind_direction * object_strength)


func _player_is_in_safe_zone(player: Node) -> bool:
	if not player is Node3D:
		return false

	for zone in get_tree().get_nodes_in_group("wind_safe_zone"):
		if zone.has_method("contains_world_point"):
			if zone.contains_world_point(player.global_position):
				return true

	return false


func _object_is_in_safe_zone(obj: Node) -> bool:
	if not obj is Node3D:
		return false

	for zone in get_tree().get_nodes_in_group("wind_safe_zone"):
		if zone.has_method("contains_world_point"):
			if zone.contains_world_point(obj.global_position):
				return true

	return false
