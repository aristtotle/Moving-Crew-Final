extends CharacterBody3D

@export var water_height := 0.0
@export var float_offset := 0.35

@export var max_speed := 7.0
@export var reverse_speed := 2.5
@export var acceleration := 4.0
@export var water_drag := 1.15
@export var brake_strength := 8.5
@export var crash_bounce := 0.08
@export var crash_speed_loss := 0.25
@export var crash_stop_threshold := 1.0
@export var turn_speed := 2.4

@export var min_turn_speed_factor := 0.25
@export var use_negative_z_as_forward := false

@onready var driver_seat: Marker3D = $DriverSeat

var driver: Node3D = null
var current_speed: float = 0.0


func _ready() -> void:
	add_to_group("dinghy")


func start_using(player: Node3D) -> void:
	if driver != null:
		return

	driver = player

	if driver.has_method("set_dinghy_control"):
		driver.set_dinghy_control(self)

	print("Started driving dinghy")


func stop_using() -> void:
	if driver == null:
		return

	if driver.has_method("clear_dinghy_control"):
		driver.clear_dinghy_control()

	driver = null
	print("Stopped driving dinghy")


func _physics_process(delta: float) -> void:
	_keep_on_water()

	if driver != null:
		_snap_driver_to_seat()
		_drive(delta)
	else:
		_apply_water_drag(delta)

	_apply_boat_velocity()
	move_and_slide()
	_handle_crashes()

	_keep_on_water()
	velocity.y = 0.0


func _drive(delta: float) -> void:
	var forward_pressed: bool = Input.is_action_pressed("forward")
	var back_pressed: bool = Input.is_action_pressed("back")
	var left_pressed: bool = Input.is_action_pressed("left")
	var right_pressed: bool = Input.is_action_pressed("right")

	if forward_pressed:
		current_speed = move_toward(
			current_speed,
			max_speed,
			acceleration * delta
		)
	elif back_pressed:
		if current_speed > 0.2:
			current_speed = move_toward(
				current_speed,
				0.0,
				brake_strength * delta
			)
		else:
			current_speed = move_toward(
				current_speed,
				-reverse_speed,
				acceleration * delta
			)
	else:
		_apply_water_drag(delta)

	var turn_input := 0.0

	if left_pressed:
		turn_input -= 1.0

	if right_pressed:
		turn_input += 1.0

	if abs(turn_input) > 0.01 and abs(current_speed) > 0.05:
		var speed_factor: float = clamp(
			abs(current_speed) / max_speed,
			min_turn_speed_factor,
			1.0
		)

		var turn_amount: float = turn_input * turn_speed * speed_factor

		if current_speed < -0.1:
			turn_amount *= -1.0

		rotate_y(-turn_amount * delta)


func _apply_water_drag(delta: float) -> void:
	current_speed = move_toward(
		current_speed,
		0.0,
		water_drag * delta
	)


func _apply_boat_velocity() -> void:
	var forward_dir: Vector3 = _get_forward_dir()

	velocity.x = forward_dir.x * current_speed
	velocity.z = forward_dir.z * current_speed
	velocity.y = 0.0


func _handle_crashes() -> void:
	var collision_count := get_slide_collision_count()

	if collision_count <= 0:
		return

	for i in range(collision_count):
		var collision := get_slide_collision(i)

		if collision == null:
			continue

		var normal: Vector3 = collision.get_normal()
		var forward_dir: Vector3 = _get_forward_dir()

		var head_on_amount: float = abs(forward_dir.dot(normal))

		if head_on_amount > 0.45:
			if abs(current_speed) <= crash_stop_threshold:
				current_speed = 0.0
			else:
				current_speed = -current_speed * crash_bounce

			return

		current_speed *= crash_speed_loss


func _get_forward_dir() -> Vector3:
	if use_negative_z_as_forward:
		return -global_transform.basis.z.normalized()

	return global_transform.basis.z.normalized()


func _keep_on_water() -> void:
	global_position.y = water_height + float_offset


func _snap_driver_to_seat() -> void:
	if driver == null:
		return

	driver.global_position = driver_seat.global_position
