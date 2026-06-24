extends Area3D

@export var respawn_marker: Node3D


func _ready() -> void:
	monitoring = true
	monitorable = true
	collision_mask = 0xFFFFFFFF
	body_entered.connect(_on_body_entered)
	print("KillZone ready:", name, " mask:", collision_mask)


func _on_body_entered(body: Node) -> void:
	print("KILL ZONE TOUCHED BY:", body.name, " | ", body)

	var player := _find_player(body)

	if player == null:
		print("No player found from:", body.name)
		return

	print("RESPAWNING PLAYER:", player.name)

	if player.has_method("respawn_at"):
		player.respawn_at(respawn_marker)
	else:
		print("Player missing respawn_at()")


func _find_player(body: Node) -> Node:
	var current := body

	while current:
		if current.is_in_group("player"):
			return current

		current = current.get_parent()

	return null
