extends CharacterBody3D

@export var path: Path3D
@export var speed := 2.0
@export var progress := 0.0

var last_position := Vector3.ZERO
var platform_velocity := Vector3.ZERO


func _ready() -> void:
	last_position = global_position


func _physics_process(delta: float) -> void:
	if path == null:
		return

	last_position = global_position

	var curve := path.curve
	if curve == null:
		return

	var length := curve.get_baked_length()
	if length <= 0.0:
		return

	progress += speed * delta

	if progress > length:
		progress = 0.0

	var new_position := curve.sample_baked(progress)
	var next_position := curve.sample_baked(min(progress + 0.2, length))

	global_position = new_position

	if global_position.distance_to(next_position) > 0.01:
		look_at(next_position, Vector3.UP)

	platform_velocity = (global_position - last_position) / delta
