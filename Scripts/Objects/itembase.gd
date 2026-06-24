class_name ItemBase
extends RigidBody3D

@export var weight_class: String = "light"
@export var hold_force: float = 50.0

@export var item_name: String = "Item"
@export var item_type: String = "default"
@export var condition: float = 100.0
@export var durability := 1.0

var held := false
var grab_anchor: Node3D = null
var anchor_offset: Vector3 = Vector3.ZERO
var holder_l: Node3D = null
var holder_r: Node3D = null

var being_carried := false
var carry_target: Node3D = null
var carry_time := 0.0

var current_drop_zone: DropZone = null

var last_hit_time := 0.0
var hit_cooldown := 0.15

var holder_peer_by_anchor := {}

var ski_lift_safe := false


func _ready() -> void:
	add_to_group("grabbable")
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4

	set_multiplayer_authority(1)

	if not multiplayer.is_server():
		freeze = true
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		gravity_scale = 0.0
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		contact_monitor = false
		lock_rotation = true


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		if being_carried and carry_target:
			_update_carried(delta)

		_sync_state.rpc(
			global_position,
			global_transform.basis.get_rotation_quaternion(),
			condition,
			Time.get_ticks_msec()
		)


func _update_carried(delta: float) -> void:
	carry_time += delta

	var player = carry_target.get_parent()
	if player == null:
		return

	var forward = -player.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()

	var target_pos = player.global_transform.origin + forward * 1.3
	target_pos.y = player.global_transform.origin.y - 0.6

	var bob_strength = 0.025
	var bob_speed = 8.0
	var bob = sin(carry_time * bob_speed) * bob_strength
	target_pos.y += bob

	var sway_strength = 0.03
	var sway = cos(carry_time * bob_speed * 0.7) * sway_strength
	var right = player.global_transform.basis.x
	target_pos += right * sway

	var lag = 0.1 + (0.1 * durability)
	var motion = (target_pos - global_transform.origin) * lag

	var max_speed = 10.0
	if motion.length() > max_speed * delta:
		motion = motion.normalized() * max_speed * delta

	var collision = move_and_collide(motion)
	if collision:
		move_and_collide(collision.get_remainder().slide(collision.get_normal()))

	var to_player = global_transform.origin - player.global_transform.origin
	to_player.y = 0.0
	if to_player.length() > 0.01:
		rotation.y = atan2(to_player.x, to_player.z)

	var rot = rotation
	rotation = Vector3(0.0, rot.y, 0.0)


func set_holder(anchor: Node3D, hand: Node3D) -> void:
	if anchor == get_node_or_null("AnchorL"):
		holder_l = hand
	elif anchor == get_node_or_null("AnchorR"):
		holder_r = hand


func clear_holder(anchor: Node3D) -> void:
	if anchor == get_node_or_null("AnchorL"):
		holder_l = null
	elif anchor == get_node_or_null("AnchorR"):
		holder_r = null


func get_active_holders() -> int:
	var count = 0
	if holder_l != null:
		count += 1
	if holder_r != null:
		count += 1
	return count


func set_carried(target: Node3D) -> void:
	if not multiplayer.is_server():
		return

	being_carried = true
	carry_target = target
	carry_time = 0.0

	lock_rotation = true
	freeze = true
	gravity_scale = 0.0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO

	if carry_target:
		var player = carry_target.get_parent()
		if player:
			var forward = -player.global_transform.basis.z
			forward.y = 0.0
			forward = forward.normalized()

			global_transform.origin = player.global_transform.origin + forward * 1.3
			global_transform.origin.y = player.global_transform.origin.y - 0.6


func release() -> void:
	if not multiplayer.is_server():
		return

	being_carried = false

	if current_drop_zone:
		current_drop_zone.confirm_item(self)

	carry_target = null

	set_multiplayer_authority(1)

	lock_rotation = false
	freeze = false
	gravity_scale = 1.0

	collision_layer = 1
	collision_mask = 1

	sleeping = false


func do_throw(direction: Vector3, force: float) -> void:
	if not multiplayer.is_server():
		return

	release()

	lock_rotation = false
	freeze = false
	gravity_scale = 1.0

	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO

	direction += Vector3(
		randf_range(-0.1, 0.1),
		randf_range(-0.05, 0.05),
		randf_range(-0.1, 0.1)
	)
	direction = direction.normalized()

	var spin_axis = Vector3(
		randf_range(-1.0, 1.0),
		randf_range(-1.0, 1.0),
		randf_range(-1.0, 1.0)
	).normalized()

	var spin_strength = 12.0 / durability
	apply_torque_impulse(spin_axis * spin_strength)

	var offset = Vector3(
		randf_range(-0.3, 0.3),
		randf_range(-0.2, 0.2),
		randf_range(-0.3, 0.3)
	)

	apply_impulse(offset, direction * force)


func apply_damage(force: float) -> void:
	if ski_lift_safe:
		return

	if not multiplayer.is_server():
		return

	var current_time = Time.get_ticks_msec() / 1000.0

	if current_time - last_hit_time < hit_cooldown:
		return

	last_hit_time = current_time

	var damage = force / 5.0
	damage /= durability

	condition -= damage
	condition = clamp(condition, 0.0, 100.0)

	print(item_name, " took ", int(damage), " damage | condition: ", int(condition))


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not multiplayer.is_server():
		return

	for i in range(state.get_contact_count()):
		var impulse = state.get_contact_impulse(i).length()
		var impact_velocity = linear_velocity.length()
		var impact_force = impulse + (impact_velocity * mass)

		if impact_force > 2.0:
			apply_damage(impact_force)


func get_anchor_claim_key(anchor: Node3D) -> String:
	if anchor == get_node_or_null("AnchorL"):
		return "L"
	if anchor == get_node_or_null("AnchorR"):
		return "R"
	return ""


func is_anchor_claimed(anchor: Node3D) -> bool:
	var key := get_anchor_claim_key(anchor)
	if key == "":
		return false

	return holder_peer_by_anchor.has(key)


func claim_anchor_for_peer(peer_id: int, hit_pos: Vector3, hand: Node3D) -> Node3D:
	var anchor_l: Node3D = get_node_or_null("AnchorL")
	var anchor_r: Node3D = get_node_or_null("AnchorR")

	var candidates: Array[Node3D] = []

	if anchor_l and not is_anchor_claimed(anchor_l):
		candidates.append(anchor_l)

	if anchor_r and not is_anchor_claimed(anchor_r):
		candidates.append(anchor_r)

	if candidates.is_empty():
		return null

	var chosen: Node3D = candidates[0]

	if candidates.size() > 1:
		var best_dist := INF

		for anchor in candidates:
			var dist := anchor.global_position.distance_to(hit_pos)

			if dist < best_dist:
				best_dist = dist
				chosen = anchor

	var key := get_anchor_claim_key(chosen)

	if key == "":
		return null

	holder_peer_by_anchor[key] = peer_id
	set_holder(chosen, hand)

	return chosen


func clear_holder_for_peer(peer_id: int) -> void:
	var anchor_l: Node3D = get_node_or_null("AnchorL")
	var anchor_r: Node3D = get_node_or_null("AnchorR")

	if holder_peer_by_anchor.get("L", -999) == peer_id:
		holder_peer_by_anchor.erase("L")
		if anchor_l:
			clear_holder(anchor_l)

	if holder_peer_by_anchor.get("R", -999) == peer_id:
		holder_peer_by_anchor.erase("R")
		if anchor_r:
			clear_holder(anchor_r)


@rpc("authority", "unreliable", "call_remote")
func _sync_state(
	new_position: Vector3,
	new_rotation: Quaternion,
	new_condition: float,
	_sync_time: int
) -> void:
	if multiplayer.is_server():
		return

	freeze = true
	gravity_scale = 0.0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO

	global_transform = Transform3D(Basis(new_rotation), new_position)
	condition = new_condition
