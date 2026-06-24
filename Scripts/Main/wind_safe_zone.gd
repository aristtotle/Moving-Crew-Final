extends Area3D

@onready var shape_node: CollisionShape3D = $CollisionShape3D


func _ready():
	add_to_group("wind_safe_zone")
	monitoring = true
	monitorable = true


func contains_world_point(world_pos: Vector3) -> bool:
	if shape_node == null:
		return false

	var local_pos := shape_node.global_transform.affine_inverse() * world_pos

	if shape_node.shape is CapsuleShape3D:
		var capsule := shape_node.shape as CapsuleShape3D

		var radius := capsule.radius
		var height := capsule.height

		# cylinder part
		if abs(local_pos.y) <= height * 0.5:
			return Vector2(local_pos.x, local_pos.z).length() <= radius

		# top hemisphere
		var top_center := Vector3(0, height * 0.5, 0)
		if (local_pos - top_center).length() <= radius:
			return true

		# bottom hemisphere
		var bottom_center := Vector3(0, -height * 0.5, 0)
		if (local_pos - bottom_center).length() <= radius:
			return true

		return false

	return false
