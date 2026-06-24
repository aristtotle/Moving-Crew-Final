extends RigidBody3D

var active : bool = false
var player_ref : CharacterBody3D = null
var mounted_fridge : RigidBody3D = null
var fridge_secured: bool = false

const OFFSET_FORWARD : float = 0.8
const OFFSET_HEIGHT  : float = 0.0  

var tilt_current : float = 0.0
const TILT_MAX   : float = 0.35
const TILT_SPEED : float = 5.0
const RETURN_SPEED : float = 3.0
const FRIDGE_TILT_FACTOR : float = -1.0

# NEW: Wheel pivot point
@onready var wheel_pivot : Node3D = null

func _ready() -> void:
	add_to_group("dolly")
	contact_monitor = true
	max_contacts_reported = 2
	
	# NEW: Create pivot point at back wheels
	wheel_pivot = Node3D.new()
	wheel_pivot.name = "WheelPivot"
	add_child(wheel_pivot)
	
	# Position it at the back bottom edge (adjust these to match your model)
	# Assuming dolly is ~1m tall, wheels at the back
	wheel_pivot.position = Vector3(0, -0.5, -0.4)  # Adjust Z value to match your wheel position


func _physics_process(delta: float) -> void:
	if not active:
		return
	
	# Dolly follows player
	var forward = -player_ref.transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	
	var target = player_ref.global_position + forward * OFFSET_FORWARD
	target.y = player_ref.global_position.y + OFFSET_HEIGHT
	global_position = target
	
	rotation.y = player_ref.rotation.y
	
	# Dolly tilt based on movement
	var move_speed = Vector2(player_ref.velocity.x, player_ref.velocity.z).length()
	var target_tilt = TILT_MAX if move_speed > 0.1 else 0.0
	tilt_current = lerp(tilt_current, target_tilt, delta * TILT_SPEED)
	
	# Dolly returns upright if stopped
	if move_speed < 0.1:
		tilt_current = lerp(tilt_current, 0.0, delta * RETURN_SPEED)
	
	# NEW: Apply rotation around wheel pivot point instead of center
	# Reset rotation first
	rotation.x = 0.0
	rotation.z = 0.0
	
	# Calculate rotation around the pivot
	# Move dolly so pivot is at origin, rotate, move back
	var pivot_global = wheel_pivot.global_position
	var offset_to_pivot = global_position - pivot_global
	
	# Rotate the offset vector
	var rotated_offset = offset_to_pivot.rotated(Vector3.RIGHT, tilt_current)
	
	# Set new position and rotation
	global_position = pivot_global + rotated_offset
	rotation.x = tilt_current
	
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	
	# Fridge follows dolly and tilts with it
	if mounted_fridge:
		var mount = get_node_or_null("FridgeMount")
		if mount:
			mounted_fridge.global_transform = mount.global_transform
			mounted_fridge.linear_velocity = linear_velocity
			mounted_fridge.angular_velocity = Vector3.ZERO
			
			# Apply tilt to fridge
			mounted_fridge.rotation.x = tilt_current * FRIDGE_TILT_FACTOR


func start_using(player: CharacterBody3D) -> void:
	active     = true
	player_ref = player
	_set_freeze.rpc(true)


func stop_using() -> void:
	active = false
	_set_freeze.rpc(false)
	
	# Release fridge if not secured
	if mounted_fridge and not fridge_secured:
		mounted_fridge.freeze = false
		mounted_fridge.gravity_scale = 1.0
		mounted_fridge.linear_velocity = linear_velocity
		mounted_fridge.angular_velocity = angular_velocity
		mounted_fridge = null
	
	player_ref = null


@rpc("authority", "call_local", "reliable")
func _set_freeze(val: bool) -> void:
	freeze = val


func try_mount_fridge(fridge: RigidBody3D) -> bool:
	if mounted_fridge:
		return false
	mounted_fridge = fridge
	mounted_fridge.freeze = true
	mounted_fridge.gravity_scale = 0.0
	mounted_fridge.remove_from_group("grabbable")
	return true


func unmount_fridge() -> void:
	if not mounted_fridge:
		return
	mounted_fridge.freeze = false
	mounted_fridge.gravity_scale = 1.0
	mounted_fridge.held = false
	mounted_fridge.add_to_group("grabbable")
	mounted_fridge = null
