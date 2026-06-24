extends Area3D

@export var item_damage := 15.0
@export var respawn_height_offset := 2.0

func _ready():
	body_entered.connect(_on_body_entered)


func _on_body_entered(body):
	if body == null:
		return

	# PLAYER
	if body.is_in_group("player"):
		_handle_player(body)
		return

	# ITEM
	if body.is_in_group("grabbable"):
		_handle_item(body)


func _handle_player(player):
	print("Player hit water")

	if player.has_method("die"):
		player.die()
		return

	# fallback respawn
	var spawn = get_tree().get_first_node_in_group("player_spawn")
	if spawn:
		player.global_position = spawn.global_position + Vector3(0, respawn_height_offset, 0)


func _handle_item(item):
	print("Item hit water")

	# drop it if held
	if item.has_method("release"):
		item.release()

	# damage it
	if "condition" in item:
		item.condition = max(0.0, item.condition - item_damage)

	# stop movement so it doesn't freak out
	if item is RigidBody3D:
		item.linear_velocity = Vector3.ZERO
		item.angular_velocity = Vector3.ZERO
