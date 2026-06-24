extends CharacterBody3D

@export var speed             := 4.0
@export var sprint_speed      := 6.0
@export var jump_velocity     := 4.5
@export var mouse_sensitivity := 0.002
@export var gravity           := 11.8

@onready var camera = $CameraPivot/Camera3D
@onready var camera_pivot = $CameraPivot
@onready var hold_position = $CameraPivot/Camera3D/HandPosition
@onready var hand_l = $CameraPivot/Camera3D/HandL
@onready var hand_r = $CameraPivot/Camera3D/HandR
@onready var grab_ray = $CameraPivot/Camera3D/GrabRay
@onready var interact_ray = $CameraPivot/Camera3D/GrabRay
@onready var dolly_hold_point = $DollyHoldPoint
@onready var stable_hold_point = $StableHoldPoint

var current_dolly : Node = null
var held_object : RigidBody3D = null
var grabbing := false
var grab_timer := 0.0
var grab_anchor : Node3D = null
var throw_charging := false
var throw_time := 0.0
var rotation_x := 0.0
var rotation_y := 0.0

@export var grab_lerp_time := 0.12
@export var max_throw_time := 3.0
@export var max_throw_force := 35.0

var _input_dir := Vector2.ZERO
var _want_jump := false
var _want_grab := false
var _want_release := false
var _want_interact := false
var _want_sprint := false
var _cam_rotation := Vector2.ZERO

var cam_time := 0.0
var just_released := false
var held_light_yaw_offset := deg_to_rad(90.0)
var held_light_tilt := Vector3.ZERO

var current_dinghy: Node = null
const BOAT_COLLISION_LAYER := 8
var original_collision_mask: int

var wind_safe_zone_count := 0
var wind_safe := false
var wind_velocity := Vector3.ZERO


func _enter_tree() -> void:
	if name.is_valid_int():
		set_multiplayer_authority(int(name))


func _ready() -> void:
	add_to_group("player")

	var my_id = multiplayer.get_unique_id()
	var authority = get_multiplayer_authority()

	print("Player ", name, " | me: ", my_id, " | authority: ", authority)

	if authority == my_id:
		camera.current = true
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

		rotation_y = rotation.y
		rotation_x = camera_pivot.rotation.x
		_cam_rotation = Vector2(rotation_x, rotation_y)

		camera_pivot.rotation.x = rotation_x
		print("I am player ", name)
	else:
		camera.current = false

	if authority == my_id:
		_hide_local_player_model()


func _hide_local_player_model():
	for child in get_children():
		_hide_meshes_recursive(child)


func _hide_meshes_recursive(node):
	if node == hand_l or node == hand_r:
		return

	if node is MeshInstance3D:
		node.visible = false

	for c in node.get_children():
		_hide_meshes_recursive(c)


func _input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return

	if GameUi.clipboard_open or GameUi.debug_level_select_open:
		return

	if event is InputEventMouseMotion:
		rotation_y -= event.relative.x * mouse_sensitivity
		rotation_x -= event.relative.y * mouse_sensitivity
		rotation_x = clamp(rotation_x, deg_to_rad(-80), deg_to_rad(80))
		_cam_rotation = Vector2(rotation_x, rotation_y)
		rotation.y = rotation_y
		camera_pivot.rotation.x = rotation_x


func _physics_process(delta: float) -> void:
	_update_hover()

	var clipboard_blocking = GameUi.clipboard_open or GameUi.debug_level_select_open

	if is_multiplayer_authority():
		if current_dinghy != null:
			_input_dir = Vector2.ZERO
			_want_jump = false
			_want_sprint = false
			_want_grab = false
			_want_release = false
			_want_interact = false

			_move(delta, Vector2.ZERO, false)

			if Input.is_action_just_pressed("sprint"):
				current_dinghy.stop_using()
				current_dinghy = null

			return

		if clipboard_blocking:
			_input_dir = Vector2.ZERO
			_want_jump = false
			_want_sprint = false
			_want_grab = false
			_want_release = false
			_want_interact = false
		else:
			_input_dir = Input.get_vector("left", "right", "forward", "back")
			_want_jump = Input.is_action_just_pressed("jump")
			_want_sprint = Input.is_action_pressed("sprint")
			_want_interact = Input.is_action_just_pressed("interact")
			_want_grab = false
			_want_release = false

			if Input.is_action_just_pressed("grab_left"):
				if held_object or current_dolly:
					_want_release = true
				else:
					_want_grab = true

		_move(delta, _input_dir, _want_jump)

		if multiplayer.is_server():
			if _want_grab:
				_do_grab_attempt()
			if _want_release:
				_do_release()
			if _want_interact:
				_do_interact()
		else:
			_send_input.rpc_id(
				1,
				_input_dir,
				_want_jump,
				_want_sprint,
				_want_grab,
				_want_release,
				_want_interact,
				_cam_rotation
			)

		if Input.is_action_just_pressed("throw"):
			if held_object:
				throw_charging = true
				throw_time = 0.0

		if Input.is_action_pressed("throw") and throw_charging:
			throw_time = min(throw_time + delta, max_throw_time)

		if Input.is_action_just_released("throw") and throw_charging:
			if held_object:
				if multiplayer.is_server():
					_do_throw(throw_time)
				else:
					var direction = -camera.global_transform.basis.z.normalized()
					_request_throw.rpc_id(1, held_object.get_path(), throw_time, direction)

			throw_charging = false
			throw_time = 0.0

	if multiplayer.is_server() and held_object:
		match held_object.weight_class:
			"heavy":
				_hold_heavy(1.0)
			"very_heavy":
				_hold_heavy(0.3)
			"light":
				_hold_light(delta)

	if multiplayer.is_server() and grabbing and held_object:
		if held_object.weight_class != "light":
			grabbing = false

	var horizontal_speed = Vector2(velocity.x, velocity.z).length()

	if is_on_floor() and horizontal_speed > 0.1:
		cam_time += delta * (7.5 + horizontal_speed * 0.6)
	else:
		cam_time = 0.0

	var bob := 0.0
	if is_on_floor() and horizontal_speed > 0.1:
		var base_bob_amount = 0.06
		var bob_amount = base_bob_amount + (horizontal_speed * 0.01)
		bob = sin(cam_time) * bob_amount

	camera.position.y = 0.869 + bob


func _move(delta: float, input_dir: Vector2, want_jump: bool) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	if want_jump and is_on_floor():
		if not held_object:
			velocity.y = jump_velocity
		elif held_object.weight_class == "light":
			velocity.y = jump_velocity * 0.9

	var direction = (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var cur_speed = _get_current_speed()

	if direction.length() > 0.01:
		velocity.x = direction.x * cur_speed
		velocity.z = direction.z * cur_speed
	else:
		velocity.x = move_toward(velocity.x, 0, cur_speed)
		velocity.z = move_toward(velocity.z, 0, cur_speed)

	if not wind_safe:
		velocity.x += wind_velocity.x
		velocity.z += wind_velocity.z
	else:
		wind_velocity = Vector3.ZERO

	move_and_slide()


func _get_current_speed() -> float:
	if not held_object:
		return sprint_speed if _want_sprint else speed

	match held_object.weight_class:
		"light":
			return sprint_speed if _want_sprint else speed * 0.95
		"heavy", "very_heavy":
			var holders = held_object.get_active_holders() if held_object.has_method("get_active_holders") else 1
			if holders >= 2:
				return speed * 0.85
			return 1.8

	return speed


func _do_grab_attempt() -> void:
	if not grab_ray.is_colliding():
		return

	var obj = grab_ray.get_collider()

	if obj.is_in_group("dolly"):
		current_dolly = obj

		if obj.mounted_fridge:
			obj.unmount_fridge()

		obj.start_using(self)
		return

	if held_object or not obj.is_in_group("grabbable"):
		return

	var hit_pos: Vector3 = grab_ray.get_collision_point()

	if obj.weight_class == "light":
		grab_anchor = null
	else:
		if obj.has_method("claim_anchor_for_peer"):
			grab_anchor = obj.claim_anchor_for_peer(
				get_multiplayer_authority(),
				hit_pos,
				hold_position
			)

			if grab_anchor == null:
				print("No free heavy anchor available on ", obj.name)
				return
		else:
			var anchor_l = obj.get_node_or_null("AnchorL")
			var anchor_r = obj.get_node_or_null("AnchorR")

			if anchor_l == null and anchor_r == null:
				grab_anchor = null
			elif anchor_l == null:
				grab_anchor = anchor_r
			elif anchor_r == null:
				grab_anchor = anchor_l
			else:
				var dist_l = anchor_l.global_position.distance_to(hit_pos)
				var dist_r = anchor_r.global_position.distance_to(hit_pos)
				grab_anchor = anchor_l if dist_l < dist_r else anchor_r

	held_object = obj
	held_object.held = true
	GameUi.set_held_item(held_object.item_type)

	if held_object.item_type == "plant":
		held_object.anchor_offset = Vector3(0, -0.6, 0)
	else:
		held_object.anchor_offset = Vector3.ZERO

	if held_object.weight_class == "light":
		grab_anchor = null
		grabbing = false
		grab_timer = 0.0

		held_object.freeze = false
		held_object.gravity_scale = 0.0
		held_object.linear_velocity = Vector3.ZERO
		held_object.angular_velocity = Vector3.ZERO
		held_object.sleeping = false

		held_light_yaw_offset = deg_to_rad(90.0)
		held_light_tilt = Vector3.ZERO

		held_object.global_position = stable_hold_point.global_position + held_object.anchor_offset
		held_object.rotation = Vector3(
			held_light_tilt.x,
			rotation.y + held_light_yaw_offset,
			held_light_tilt.z
		)

		var auth = get_multiplayer_authority()
		if auth != 1:
			_confirm_grab.rpc_id(
				auth,
				str(held_object.get_path()),
				""
			)

		return

	held_object.grab_anchor = grab_anchor

	if held_object.weight_class == "light":
		pass
	elif not held_object.has_method("claim_anchor_for_peer"):
		if held_object.has_method("set_holder"):
			held_object.set_holder(grab_anchor, hold_position)

	held_object.linear_velocity = Vector3.ZERO
	held_object.angular_velocity = Vector3.ZERO

	grabbing = true
	grab_timer = 0.0

	var auth = get_multiplayer_authority()
	if auth != 1:
		_confirm_grab.rpc_id(
			auth,
			str(held_object.get_path()),
			str(grab_anchor.get_path()) if grab_anchor else ""
		)


func _hold_light(delta: float) -> void:
	if not held_object:
		return

	var target_pos = stable_hold_point.global_position + held_object.anchor_offset
	var target_yaw = rotation.y + held_light_yaw_offset

	held_object.global_position = held_object.global_position.lerp(
		target_pos,
		clamp(delta * 24.0, 0.0, 1.0)
	)

	held_object.rotation.x = lerp_angle(
		held_object.rotation.x,
		held_light_tilt.x,
		clamp(delta * 18.0, 0.0, 1.0)
	)

	held_object.rotation.y = lerp_angle(
		held_object.rotation.y,
		target_yaw,
		clamp(delta * 18.0, 0.0, 1.0)
	)

	held_object.rotation.z = lerp_angle(
		held_object.rotation.z,
		held_light_tilt.z,
		clamp(delta * 18.0, 0.0, 1.0)
	)

	held_object.linear_velocity = Vector3.ZERO
	held_object.angular_velocity = Vector3.ZERO
	held_object.sleeping = false


func _do_release() -> void:
	if current_dolly:
		current_dolly.stop_using()
		current_dolly = null
		var auth = get_multiplayer_authority()
		if auth != 1:
			_confirm_release.rpc_id(auth)
		return

	just_released = true

	if not held_object:
		return

	var partner = get_tree().get_first_node_in_group("ai_partner")
	if partner and partner.target_item == held_object:
		partner.stop_grab()

	if held_object and held_object.has_method("remove_heavy_holder"):
		held_object.remove_heavy_holder(get_multiplayer_authority())

	if held_object.has_method("clear_holder_for_peer"):
		held_object.clear_holder_for_peer(get_multiplayer_authority())
	elif held_object.has_method("clear_holder"):
		held_object.clear_holder(grab_anchor)

	held_object.linear_velocity = Vector3.ZERO
	held_object.angular_velocity = Vector3.ZERO
	held_object.gravity_scale = 1.0

	if held_object.weight_class == "light":
		held_object.gravity_scale = 1.0
		if held_object.has_method("release"):
			held_object.release()

	if "held" in held_object:
		var still_held = false
		if "holder_l" in held_object and held_object.holder_l != null:
			still_held = true
		if "holder_r" in held_object and held_object.holder_r != null:
			still_held = true
		held_object.held = still_held

	held_object.sleeping = false

	var auth = get_multiplayer_authority()
	if auth != 1:
		_confirm_release.rpc_id(auth)

	held_object = null
	grab_anchor = null
	grabbing = false
	GameUi.clear_held_item()

	await get_tree().physics_frame
	just_released = false


func _do_interact() -> void:
	if interact_ray.is_colliding():
		var target = interact_ray.get_collider()

		if target.is_in_group("dinghy"):
			target.start_using(self)
			current_dinghy = target
			return

	if current_dolly:
		if current_dolly.mounted_fridge:
			current_dolly.unmount_fridge()
			return

		if interact_ray.is_colliding():
			var target = interact_ray.get_collider()
			if target.is_in_group("fridge"):
				var mount = current_dolly.get_node_or_null("FridgeMount")
				if mount and target.global_position.distance_to(mount.global_position) < 1.5:
					current_dolly.try_mount_fridge(target)
		return

	if interact_ray.is_colliding():
		var target = interact_ray.get_collider()
		if target.is_in_group("dolly") and target.mounted_fridge:
			target.unmount_fridge()


func _hold_heavy(strength: float) -> void:
	if not held_object or grab_anchor == null:
		return

	var anchor_pos = grab_anchor.global_position
	var target_pos = hold_position.global_position

	var offset = anchor_pos - held_object.global_position
	var to_target = target_pos - anchor_pos

	var distance = to_target.length()
	var dir = to_target.normalized()

	var base_force = held_object.mass * 60.0
	var force = dir * base_force * clamp(distance * 2.0, 0.0, 2.0)

	var max_distance = 2.2
	if distance > max_distance:
		var snap_force = (distance - max_distance) * 25.0
		force += dir * snap_force * held_object.mass

	var vel = held_object.linear_velocity

	var forward = -camera.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()

	var sideways = vel - forward * vel.dot(forward)

	held_object.linear_velocity -= sideways * 0.8
	held_object.linear_velocity *= 0.92
	held_object.angular_velocity *= 0.2
	held_object.linear_velocity.y = 0.0

	var max_speed = 6.0
	if held_object.linear_velocity.length() > max_speed:
		held_object.linear_velocity = held_object.linear_velocity.normalized() * max_speed

	held_object.sleeping = false
	held_object.apply_force(force, offset)


func _do_throw(charge_time: float) -> void:
	if not held_object:
		return

	var obj = held_object
	var force = (charge_time / max_throw_time) * max_throw_force
	var direction = -camera.global_transform.basis.z.normalized()

	obj.collision_layer = 1
	obj.collision_mask = 1
	obj.gravity_scale = 1.0
	obj.freeze = false
	obj.sleeping = false

	if obj.has_method("sync_throw"):
		obj.sync_throw(direction, force)

	if obj.has_method("release"):
		obj.release()

	obj.apply_central_impulse(direction * force)

	if obj.weight_class == "light":
		obj.angular_velocity = (
			camera.global_transform.basis.x * 8.0 +
			camera.global_transform.basis.y * randf_range(-2.0, 2.0)
		)
	else:
		obj.angular_velocity = camera.global_transform.basis.x * 3.0

	var auth = get_multiplayer_authority()
	if auth != 1:
		_confirm_release.rpc_id(auth)

	held_object = null
	grab_anchor = null
	grabbing = false
	GameUi.clear_held_item()


func _call_ai_partner() -> void:
	if not held_object:
		return

	var partner = get_tree().get_first_node_in_group("ai_partner")
	if not partner:
		return

	var anchor_l = held_object.get_node_or_null("AnchorL")
	var anchor_r = held_object.get_node_or_null("AnchorR")
	var free_anchor : Node3D = null

	if grab_anchor == anchor_l:
		free_anchor = anchor_r
	elif grab_anchor == anchor_r:
		free_anchor = anchor_l

	if free_anchor:
		partner.go_grab(held_object, free_anchor)


func _release_ai_partner() -> void:
	var partner = get_tree().get_first_node_in_group("ai_partner")
	if partner:
		partner.stop_grab()


func _update_hover() -> void:
	if not is_multiplayer_authority():
		return

	if GameUi.clipboard_open:
		return

	if current_dinghy != null:
		GameUi.hide_hover()
		GameUi.show_interact("Exit [Shift]")
		return

	if held_object:
		GameUi.hide_hover()
		GameUi.hide_interact()
		return

	if interact_ray.is_colliding():
		var obj = interact_ray.get_collider()

		if obj.is_in_group("dinghy"):
			GameUi.hide_hover()
			GameUi.show_interact("Drive [E]")
			return

		var item := obj as ItemBase
		if item != null:
			GameUi.hide_interact()
			GameUi.show_hover(item.item_name, item.condition)
			return

	GameUi.hide_hover()
	GameUi.hide_interact()


func set_dinghy_control(dinghy: Node) -> void:
	current_dinghy = dinghy

	original_collision_mask = collision_mask

	var boat_bit := 1 << (BOAT_COLLISION_LAYER - 1)
	collision_mask &= ~boat_bit

	velocity = Vector3.ZERO


func clear_dinghy_control() -> void:
	current_dinghy = null
	collision_mask = original_collision_mask


func set_wind_safe(value: bool) -> void:
	wind_safe = value

	if wind_safe:
		wind_velocity = Vector3.ZERO


func add_wind_safe_zone() -> void:
	wind_safe_zone_count += 1
	wind_safe = wind_safe_zone_count > 0

	if wind_safe:
		wind_velocity = Vector3.ZERO


func remove_wind_safe_zone() -> void:
	wind_safe_zone_count = max(0, wind_safe_zone_count - 1)
	wind_safe = wind_safe_zone_count > 0

	if wind_safe:
		wind_velocity = Vector3.ZERO


func is_wind_safe() -> bool:
	return wind_safe


func set_wind_velocity(v: Vector3) -> void:
	if wind_safe:
		wind_velocity = Vector3.ZERO
	else:
		wind_velocity = v


func clear_wind_velocity() -> void:
	wind_velocity = Vector3.ZERO
	
func respawn_at(marker: Node3D) -> void:
	if marker == null:
		return

	global_position = marker.global_position
	velocity = Vector3.ZERO

	if held_object:
		_do_release()
		
func _safe_is_server() -> bool:
	if get_tree() == null:
		return false

	var mp := get_tree().get_multiplayer()

	if mp == null:
		return false

	return mp.is_server()


@rpc("any_peer", "unreliable")
func _send_input(
	input_dir: Vector2,
	want_jump: bool,
	want_sprint: bool,
	want_grab: bool,
	want_release: bool,
	want_interact: bool,
	cam_rot: Vector2
) -> void:
	if not _safe_is_server():
		return

	rotation.y = cam_rot.y
	camera_pivot.rotation.x = cam_rot.x
	_want_sprint = want_sprint
	_move(get_physics_process_delta_time(), input_dir, want_jump)

	if want_grab:
		_do_grab_attempt()
	if want_release:
		_do_release()
	if want_interact:
		_do_interact()


@rpc("any_peer", "reliable")
func _confirm_grab(item_path: String, anchor_path: String) -> void:
	var item = get_node_or_null(item_path)
	var anchor = get_node_or_null(anchor_path) if anchor_path != "" else null
	if not item:
		return

	held_object = item
	grab_anchor = anchor

	if held_object.item_type == "plant":
		held_object.anchor_offset = Vector3(0, -0.6, 0)
	else:
		held_object.anchor_offset = Vector3.ZERO

	if held_object.weight_class == "light":
		grabbing = false
		held_light_yaw_offset = deg_to_rad(90.0)
		held_light_tilt = Vector3.ZERO
		held_object.global_position = stable_hold_point.global_position + held_object.anchor_offset
		held_object.rotation = Vector3(
			held_light_tilt.x,
			rotation.y + held_light_yaw_offset,
			held_light_tilt.z
		)
	else:
		grabbing = true
		grab_timer = 0.0

	print("Grab confirmed: ", item.name)


@rpc("any_peer", "reliable")
func _confirm_release() -> void:
	held_object = null
	grab_anchor = null
	grabbing = false
	print("Release confirmed")


@rpc("any_peer", "reliable")
func _request_throw(obj_path: String, charge_time: float, direction: Vector3) -> void:
	if not multiplayer.is_server():
		return

	var obj = get_node_or_null(obj_path)
	if not obj:
		return


	obj.collision_layer = 1
	obj.collision_mask = 1
	obj.gravity_scale = 1.0
	obj.freeze = false
	obj.sleeping = false

	if obj.has_method("release"):
		obj.release()

	var force = (charge_time / max_throw_time) * max_throw_force
	obj.apply_central_impulse(direction * force)

	if obj.weight_class == "light":
		obj.angular_velocity = Vector3(8.0, randf_range(-2.0, 2.0), 0.0)
	else:
		obj.angular_velocity = Vector3(3.0, 0.0, 0.0)

	held_object = null
	grab_anchor = null
	grabbing = false


@rpc("any_peer", "unreliable")
func _sync_camera(cam_rot: Vector2) -> void:
	if not multiplayer.is_server():
		return

	rotation.y = cam_rot.y
	camera_pivot.rotation.x = cam_rot.x
	
	
	
	
	
