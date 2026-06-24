extends ItemBase

const ANTI_TIP_FORCE   = 2500.0
const TIP_THRESHOLD    = 8.0
const TIPPED_THRESHOLD = 75.0
const RIGHTING_FORCE   = 400.0

var is_tipped  := false
var on_dolly   := false

func _ready() -> void:
	super._ready()
	weight_class = "very_heavy"
	mass = 80.0
	
	# FIXED: Remove from grabbable group - only dolly can interact
	remove_from_group("grabbable")
	add_to_group("fridge")
	continuous_cd = true  # Better collision detection


func _physics_process(_delta: float) -> void:
	if on_dolly:
		return
		
	var euler    = global_transform.basis.get_euler()
	var tilt_x   = rad_to_deg(euler.x)
	var tilt_z   = rad_to_deg(euler.z)
	var max_tilt = max(abs(tilt_x), abs(tilt_z))
	
	if max_tilt > TIPPED_THRESHOLD:
		is_tipped = true
	elif max_tilt < 5.0:
		is_tipped = false
	
	if not is_tipped:
		_apply_anti_tip(tilt_x, tilt_z)
	else:
		_apply_righting(tilt_x, tilt_z)


func _apply_anti_tip(tilt_x: float, tilt_z: float) -> void:
	var dt = get_physics_process_delta_time()
	
	if abs(tilt_z) > TIP_THRESHOLD:
		var excess = abs(tilt_z) - TIP_THRESHOLD
		var strength = min(excess * excess * excess * 2.0, ANTI_TIP_FORCE)
		apply_torque_impulse(Vector3(0, 0, -sign(tilt_z) * strength * dt))
		
	if abs(tilt_x) > TIP_THRESHOLD:
		var excess = abs(tilt_x) - TIP_THRESHOLD
		var strength = min(excess * excess * excess * 2.0, ANTI_TIP_FORCE)
		apply_torque_impulse(Vector3(-sign(tilt_x) * strength * dt, 0, 0))


func _apply_righting(tilt_x: float, tilt_z: float) -> void:
	var dt = get_physics_process_delta_time()
	
	if abs(tilt_z) > 5.0:
		apply_torque_impulse(Vector3(0, 0, -sign(tilt_z) * RIGHTING_FORCE * dt))
	if abs(tilt_x) > 5.0:
		apply_torque_impulse(Vector3(-sign(tilt_x) * RIGHTING_FORCE * dt, 0, 0))
