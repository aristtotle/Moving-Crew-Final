extends ItemBase

var mat_held : PhysicsMaterial
var mat_released : PhysicsMaterial

var player_hold : Node3D = null
var ai_hold : Node3D = null

var sway_time : float  = 0.0
const SWAY_AMOUNT := 0.015
const SWAY_SPEED := 1.8

# FIXED: Proper typing
var player_ref : CharacterBody3D = null
var ai_ref : CharacterBody3D = null  # Changed from Node to CharacterBody3D
var last_couch_pos := Vector3.ZERO
var couch_stuck := false


func _ready() -> void:
	super._ready()
	
	item_name = "Coffee Table"
	item_type = "coffee_table"
	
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
	var holders = get_active_holders()
	
	# TWO PERSON CARRY (locked together)
	if holders >= 2 and player_hold and ai_hold:
		freeze        = true
		gravity_scale = 0.0
		global_position = (player_hold.global_position + ai_hold.global_position) * 0.8
		var axis = ai_hold.global_position - player_hold.global_position
		
		if axis.length() > 0.01:
			var right = axis.normalized()
			var up    = Vector3.UP
			var forward = up.cross(right).normalized()
			
			var base_basis = Basis(right, up, forward)
			var space_state = get_world_3d().direct_space_state
			var origin = global_position
			var end = origin + Vector3.DOWN * 2.5
			
			var query = PhysicsRayQueryParameters3D.create(origin, end)
			query.exclude = [self]
			var result = space_state.intersect_ray(query)
			
			if result:
				var ground_normal = result.normal
				forward = ground_normal.cross(right).normalized()
				up = ground_normal
				base_basis = Basis(right, up, forward)
				
			sway_time += delta * SWAY_SPEED
			var sway = sin(sway_time) * SWAY_AMOUNT
			var sway_basis = Basis(Vector3.RIGHT, sway)
			
			global_transform.basis = (base_basis * sway_basis).orthonormalized()
			
		physics_material_override = mat_held
		couch_stuck = false
		
	# ONE PERSON DRAG (sticky hands mode)
	elif holders == 1:
		freeze = false
		gravity_scale = 1.0
		angular_velocity.y = 0.0
		physics_material_override = mat_held
		
		last_couch_pos = global_position
		
	else:
		freeze = false
		gravity_scale = 1.0
		player_hold = null
		ai_hold = null
		player_ref = null
		ai_ref = null
		sway_time = 0.0
		couch_stuck = false
		
		physics_material_override = mat_released
		
		var tilt = max(
			abs(rad_to_deg(global_transform.basis.get_euler().x)),
			abs(rad_to_deg(global_transform.basis.get_euler().z))
		)
		
		if tilt < 10.0:
			linear_velocity  *= 0.85
			angular_velocity *= 0.80


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if get_active_holders() == 1:
		var movement = global_position - last_couch_pos
		
		if player_ref and player_ref.velocity.length() > 0.5 and movement.length() < 0.01:
			couch_stuck = true
		else:
			couch_stuck = false


func set_holder(anchor: Node3D, hand: Node3D) -> void:
	super.set_holder(anchor, hand)
	
	# FIXED: Safe casting with type checks
	if hand.get_parent() and hand.get_parent().get_parent():
		var potential_player = hand.get_parent().get_parent()
		if potential_player.is_in_group("player") and potential_player is CharacterBody3D:
			player_hold = hand
			player_ref = potential_player as CharacterBody3D
			return
		
	if hand.get_parent():
		var potential_ai = hand.get_parent()
		if potential_ai.is_in_group("ai_partner") and potential_ai is CharacterBody3D:
			ai_hold = hand
			ai_ref = potential_ai as CharacterBody3D
			return
		
	# Fallback if we can't identify the holder type
	if player_hold == null:
		player_hold = hand
		if hand.get_parent() and hand.get_parent().get_parent() is CharacterBody3D:
			player_ref = hand.get_parent().get_parent() as CharacterBody3D
	else:
		ai_hold = hand
		if hand.get_parent() is CharacterBody3D:
			ai_ref = hand.get_parent() as CharacterBody3D
			
			
func clear_holder(anchor: Node3D) -> void:
	super.clear_holder(anchor)
	
	if player_hold and _anchor_belongs_to(anchor, player_hold):
		player_hold = null
		player_ref = null
	elif ai_hold and _anchor_belongs_to(anchor, ai_hold):
		ai_hold = null
		ai_ref = null
		
		
func _anchor_belongs_to(anchor: Node3D, hand: Node3D) -> bool:
	var anchor_l = get_node_or_null("AnchorL")
	var anchor_r = get_node_or_null("AnchorR")
	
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
	
