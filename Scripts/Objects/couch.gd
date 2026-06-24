extends ItemBase

var mat_held: PhysicsMaterial
var mat_released: PhysicsMaterial

var player_hold: Node3D = null
var ai_hold: Node3D = null

var sway_time: float = 0.0
const SWAY_AMOUNT := 0.015
const SWAY_SPEED := 1.8

var player_ref: CharacterBody3D = null
var ai_ref: CharacterBody3D = null

var last_couch_pos := Vector3.ZERO
var couch_stuck := false


func _ready() -> void:
	super._ready()

	item_name = "Couch"
	item_type = "couch"
	weight_class = "heavy"
	hold_force = 120.0

	freeze = false
	gravity_scale = 1.0

	mat_released = PhysicsMaterial.new()
	mat_released.friction = 0.9
	mat_released.bounce = 0.0

	mat_held = PhysicsMaterial.new()
	mat_held.friction = 0.3
	mat_held.bounce = 0.0

	physics_material_override = mat_released


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return

	var holders := get_active_holders()

	if holders >= 2 and player_hold and ai_hold:
		_do_two_person_carry(delta)

	elif holders == 1:
		_do_one_person_drag()

	else:
		_do_released_physics()

	# IMPORTANT:
	# This keeps ItemBase sync, velocity limiting, and other base logic working.
	super._physics_process(delta)


func _do_two_person_carry(delta: float) -> void:
	freeze = true
	gravity_scale = 0.0

	global_position = (player_hold.global_position + ai_hold.global_position) * 0.5

	var axis: Vector3 = ai_hold.global_position - player_hold.global_position

	if axis.length() > 0.01:
		var right: Vector3 = axis.normalized()
		var up: Vector3 = Vector3.UP
		var forward: Vector3 = up.cross(right).normalized()

		var base_basis := Basis(right, up, forward)

		var space_state := get_world_3d().direct_space_state
		var origin := global_position
		var end := origin + Vector3.DOWN * 2.5

		var query := PhysicsRayQueryParameters3D.create(origin, end)
		query.exclude = [self]

		var result := space_state.intersect_ray(query)

		if result:
			var ground_normal: Vector3 = result.normal
			forward = ground_normal.cross(right).normalized()
			up = ground_normal
			base_basis = Basis(right, up, forward)

		sway_time += delta * SWAY_SPEED

		var sway := sin(sway_time) * SWAY_AMOUNT
		var sway_basis := Basis(Vector3.RIGHT, sway)

		global_transform.basis = (base_basis * sway_basis).orthonormalized()

	physics_material_override = mat_held
	couch_stuck = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


func _do_one_person_drag() -> void:
	freeze = false
	gravity_scale = 1.0

	angular_velocity.y = 0.0
	physics_material_override = mat_held

	last_couch_pos = global_position


func _do_released_physics() -> void:
	freeze = false
	gravity_scale = 1.0

	player_hold = null
	ai_hold = null
	player_ref = null
	ai_ref = null
	sway_time = 0.0
	couch_stuck = false

	physics_material_override = mat_released

	var tilt: float = max(
		abs(rad_to_deg(global_transform.basis.get_euler().x)),
		abs(rad_to_deg(global_transform.basis.get_euler().z))
	)

	if tilt < 10.0:
		linear_velocity *= 0.85
		angular_velocity *= 0.80


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not multiplayer.is_server():
		return

	if ski_lift_safe:
		return

	var speed: float = state.linear_velocity.length()

	if state.get_contact_count() > 0 and speed > 1.5:
		var force: float = speed * mass

		var couch_damage_threshold: float = 5.0
		var couch_damage_scale: float = 0.025

		if force > couch_damage_threshold:
			var damage: float = (force - couch_damage_threshold) * couch_damage_scale
			damage /= max(durability, 0.1)
			damage = round(damage)

			if damage >= 1.0:
				condition -= damage
				condition = clamp(condition, 0.0, 100.0)

				print(item_name, " took ", int(damage), " damage | force: ", int(force), " | condition: ", int(condition))

	if get_active_holders() == 1:
		var movement := global_position - last_couch_pos

		if player_ref and player_ref.velocity.length() > 0.5 and movement.length() < 0.01:
			couch_stuck = true
		else:
			couch_stuck = false


func set_holder(anchor: Node3D, hand: Node3D) -> void:
	super.set_holder(anchor, hand)

	var holder := _find_holder_body(hand)

	if holder == null:
		if player_hold == null:
			player_hold = hand
		else:
			ai_hold = hand
		return

	if holder.is_in_group("player"):
		if player_hold == null:
			player_hold = hand
			player_ref = holder
		else:
			ai_hold = hand
			ai_ref = holder

	elif holder.is_in_group("ai_partner"):
		ai_hold = hand
		ai_ref = holder


func clear_holder(anchor: Node3D) -> void:
	super.clear_holder(anchor)

	if player_hold and _anchor_belongs_to(anchor, player_hold):
		player_hold = null
		player_ref = null

	elif ai_hold and _anchor_belongs_to(anchor, ai_hold):
		ai_hold = null
		ai_ref = null


func _find_holder_body(hand: Node3D) -> CharacterBody3D:
	var current: Node = hand

	while current:
		if current is CharacterBody3D:
			return current as CharacterBody3D

		current = current.get_parent()

	return null


func _anchor_belongs_to(anchor: Node3D, hand: Node3D) -> bool:
	if hand == null:
		return false

	var anchor_l := get_node_or_null("AnchorL")
	var anchor_r := get_node_or_null("AnchorR")

	if anchor == anchor_l and hand == player_hold:
		return true

	if anchor == anchor_r and hand == ai_hold:
		return true

	if anchor == anchor_l and hand == ai_hold:
		return true

	if anchor == anchor_r and hand == player_hold:
		return true

	return false


func _nobody_holding() -> void:
	freeze = false
	gravity_scale = 1.0

	player_hold = null
	ai_hold = null
	player_ref = null
	ai_ref = null

	sway_time = 0.0
	couch_stuck = false

	physics_material_override = mat_released


func is_sticky_hold() -> bool:
	return get_active_holders() == 1


func get_hand_target_position(anchor: Node3D) -> Vector3:
	if anchor:
		return anchor.global_position

	return Vector3.ZERO
