extends CharacterBody3D

@export var follow_speed : float = 4.5
@export var carry_speed  : float = 4.5
@export var gravity      : float = 9.8
@export var follow_dist  : float = 2.5

@onready var nav_agent     : NavigationAgent3D = $NavigationAgent3D
@onready var hold_position : Marker3D          = $HoldPosition

var player        : CharacterBody3D = null
var target_item   : ItemBase        = null
var target_anchor : Node3D          = null
var grab_anchor   : Node3D          = null
var state         : String          = "following"


func _ready() -> void:
	add_to_group("ai_partner")
	player = get_tree().get_first_node_in_group("player")


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	match state:
		"following":        _follow_player(delta)
		"moving_to_anchor": _move_to_anchor(delta)
		"holding":          _do_hold(delta)

	move_and_slide()


func _follow_player(delta: float) -> void:
	if not player:
		return
	var dist = global_position.distance_to(player.global_position)
	if dist < follow_dist:
		velocity.x = move_toward(velocity.x, 0, follow_speed)
		velocity.z = move_toward(velocity.z, 0, follow_speed)
		return
	_move_toward(player.global_position, follow_speed, delta)


var anchor_target : Vector3 = Vector3.ZERO

func _move_to_anchor(delta: float) -> void:
	if not target_anchor:
		state = "following"
		return
	
	# Use fixed position — don't chase a moving anchor
	var dist = global_position.distance_to(anchor_target)
	if dist < 2.0:
		_grab()
		return
	_move_toward(anchor_target, follow_speed, delta)


func _do_hold(delta: float) -> void:
	if not target_item or not grab_anchor:
		state = "following"
		return
		
	var holders = target_item.get_active_holders() if target_item.has_method("get_active_holders") else 1
	
	if holders >= 2:
		# Only move when player is actually moving
		var player_moving = Vector2(player.velocity.x, player.velocity.z).length() > 0.3
		if player_moving:
			var dir = Vector2(player.velocity.x, player.velocity.z).normalized()
			velocity.x = dir.x * follow_speed
			velocity.z = dir.y * follow_speed
		else:
			velocity.x = move_toward(velocity.x, 0.0, follow_speed)
			velocity.z = move_toward(velocity.z, 0.0, follow_speed)
		_face_direction((player.global_position - global_position).normalized(), delta)
		
	else:
		var hold_force = target_item.hold_force if "hold_force" in target_item else 50.0
		var anchor_pos = grab_anchor.global_position
		var pull_dir = hold_position.global_position - anchor_pos
		var distance = pull_dir.length()
		var anchor_offset = anchor_pos - target_item.global_position
		
		var raw_force = pull_dir.normalized() * hold_force * 0.5 * min(distance * 4.0, 1.0) * target_item.mass
		if raw_force.length() > target_item.mass * 20.0:
			raw_force = raw_force.normalized() * target_item.mass * 20.0
			
		target_item.linear_velocity.x *= 0.88
		target_item.linear_velocity.z *= 0.88
		target_item.linear_velocity.y *= 0.92
		target_item.angular_velocity  *= 0.75
		
		target_item.sleeping = false
		target_item.apply_force(raw_force, anchor_offset)
		
		var away = (grab_anchor.global_position - player.global_position).normalized()
		var ideal = grab_anchor.global_position + away * 1.0
		ideal.y = global_position.y
		_move_toward(ideal, carry_speed, delta)
		
		
func _grab() -> void:
	if not target_item or not target_anchor:
		return
	print("AI is in group ai_partner: ", is_in_group("ai_partner"))
	print("hold_position parent: ", hold_position.get_parent().name)
	grab_anchor = target_anchor
	target_item.grab_anchor = grab_anchor
	target_item.held = true
	target_item.set_holder(grab_anchor, hold_position)
	print("after set_holder — ai_hold: ", target_item.ai_hold)
	print("after set_holder — player_hold: ", target_item.player_hold)
	target_item.linear_velocity  = Vector3.ZERO
	target_item.angular_velocity = Vector3.ZERO
	state = "holding"
	
	
func _move_toward(target: Vector3, spd: float, delta: float) -> void:
	nav_agent.target_position = target
	var next = nav_agent.get_next_path_position()
	var dir = (next - global_position)
	dir.y = 0.0
	dir = dir.normalized()
	velocity.x = dir.x * spd
	velocity.z = dir.z * spd
	_face_direction(dir, delta)
	
	
func _face_direction(dir: Vector3, delta: float) -> void:
	if dir.length() > 0.01:
		var target_rot = atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, target_rot, delta * 10.0)
		
		
func go_grab(item: ItemBase, anchor: Node3D) -> void:
	target_item = item
	target_anchor = anchor
	anchor_target = anchor.global_position 
	state = "moving_to_anchor"
	
	
func stop_grab() -> void:
	if target_item and grab_anchor:
		target_item.clear_holder(grab_anchor)
		target_item.held        = false
		target_item.grab_anchor = null
	target_item   = null
	target_anchor = null
	grab_anchor   = null
	state         = "following"
