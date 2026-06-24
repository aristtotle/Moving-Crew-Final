extends Node3D

@export var step_count  : int   = 10
@export var step_width  : float = 2.0
@export var step_height : float = 0.25
@export var step_depth  : float = 0.4


func _ready() -> void:
	for i in step_count:
		var step          = CSGBox3D.new()
		step.size         = Vector3(step_width, step_height, step_depth)
		step.position     = Vector3(
			0,
			(i + 0.5) * step_height,
			i * step_depth
		)
		add_child(step)
