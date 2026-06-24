extends PathFollow3D

@export var speed := 2.0
@export var pause_duration := 3.0
@export var stop_marker: Marker3D
@export var stop_radius := 1.5

var paused := false
var pause_timer := 0.0
var has_paused_this_loop := false


func _physics_process(delta: float) -> void:
	if paused:
		pause_timer -= delta

		if pause_timer <= 0.0:
			paused = false

		return

	progress += speed * delta

	# ✅ FIX: get curve from parent Path3D
	var path_node := get_parent() as Path3D
	if path_node == null or path_node.curve == null:
		return

	var length := path_node.curve.get_baked_length()

	# LOOP RESET
	if progress > length:
		progress = 0.0
		has_paused_this_loop = false

	# STOP CHECK
	if stop_marker and not has_paused_this_loop:
		var dist := global_position.distance_to(stop_marker.global_position)

		if dist <= stop_radius:
			paused = true
			pause_timer = pause_duration
			has_paused_this_loop = true
