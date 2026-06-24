extends Area3D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node) -> void:
	var target := _find_safe_target(body)

	if target == null:
		return

	if target.has_method("add_wind_safe_zone"):
		target.add_wind_safe_zone()

	if target is ItemBase:
		target.ski_lift_safe = true


func _on_body_exited(body: Node) -> void:
	var target := _find_safe_target(body)

	if target == null:
		return

	if target.has_method("remove_wind_safe_zone"):
		target.remove_wind_safe_zone()

	if target is ItemBase:
		target.ski_lift_safe = false


func _find_safe_target(body: Node) -> Node:
	var current := body

	while current:
		if current is ItemBase:
			return current

		if current.is_in_group("player"):
			return current

		current = current.get_parent()

	return null
