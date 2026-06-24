extends Marker3D

var parent_object: RigidBody3D

func _ready():
	parent_object = get_parent()
