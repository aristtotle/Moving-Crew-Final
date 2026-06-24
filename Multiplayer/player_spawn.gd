extends Node

@export var player_scene: PackedScene
@export var spawn_points: Array[Marker3D] = []

var spawned: Dictionary = {}


func _ready() -> void:
	if not multiplayer.is_server():
		return

	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

	call_deferred("_spawn_existing_players")


func _spawn_existing_players() -> void:
	var ids: Array[int] = []

	for peer_id in NetworkManager.players.keys():
		ids.append(int(peer_id))

	ids.sort()

	print("Existing peer IDs to spawn: ", ids)
	print("Assigned spawn point count: ", spawn_points.size())

	for i in range(spawn_points.size()):
		if is_instance_valid(spawn_points[i]):
			print("Spawn slot ", i, " = ", spawn_points[i].name, " @ ", spawn_points[i].global_position)
		else:
			print("Spawn slot ", i, " = INVALID")

	for peer_id in ids:
		_spawn_player(peer_id)


func _on_peer_connected(id: int) -> void:
	call_deferred("_spawn_player", id)


func _on_peer_disconnected(id: int) -> void:
	if not spawned.has(id):
		return

	var player: Node = spawned[id]
	if is_instance_valid(player):
		player.queue_free()

	spawned.erase(id)


func _get_spawn_index(peer_id: int) -> int:
	var ids: Array[int] = []

	for id in NetworkManager.players.keys():
		ids.append(int(id))

	ids.sort()

	var idx: int = ids.find(peer_id)
	if idx == -1:
		idx = 0

	return idx


func _get_spawn_transform_for_peer(peer_id: int) -> Transform3D:
	var spawn_index: int = _get_spawn_index(peer_id)

	if spawn_points.is_empty():
		push_error("PlayerSpawner: no spawn points assigned in inspector.")
		return Transform3D(Basis(), Vector3.ZERO)

	if spawn_index >= spawn_points.size():
		push_error("PlayerSpawner: not enough spawn points assigned. Peer " + str(peer_id) + " needs index " + str(spawn_index) + " but only " + str(spawn_points.size()) + " slots exist.")
		return Transform3D(Basis(), Vector3.ZERO)

	var spawn_marker: Marker3D = spawn_points[spawn_index]
	if spawn_marker == null or not is_instance_valid(spawn_marker):
		push_error("PlayerSpawner: spawn point at index " + str(spawn_index) + " is invalid.")
		return Transform3D(Basis(), Vector3.ZERO)

	var spawn_transform: Transform3D = spawn_marker.global_transform
	spawn_transform.origin.y += 0.5

	print("Peer ", peer_id, " uses marker ", spawn_marker.name, " at ", spawn_transform.origin)
	return spawn_transform


func _spawn_player(peer_id: int) -> void:
	var spawn_transform: Transform3D = _get_spawn_transform_for_peer(peer_id)
	var node_name: String = str(peer_id)

	# Reposition existing numeric player if it already exists
	var existing: Node = get_parent().get_node_or_null(node_name)
	if existing != null:
		if existing is Node3D:
			var existing_3d: Node3D = existing as Node3D
			existing_3d.global_transform = spawn_transform
			print("Repositioned existing player ", peer_id, " to ", existing_3d.global_transform.origin)

		spawned[peer_id] = existing
		_sync_spawn_transform.rpc(peer_id, spawn_transform)
		return

	# Reposition tracked player if already known
	if spawned.has(peer_id):
		var tracked: Node = spawned[peer_id]
		if is_instance_valid(tracked) and tracked is Node3D:
			var tracked_3d: Node3D = tracked as Node3D
			tracked_3d.global_transform = spawn_transform
			print("Repositioned tracked player ", peer_id, " to ", tracked_3d.global_transform.origin)

		_sync_spawn_transform.rpc(peer_id, spawn_transform)
		return

	# Spawn new player
	if player_scene == null:
		push_error("PlayerSpawner: player_scene is not assigned.")
		return

	var player: Node3D = player_scene.instantiate() as Node3D
	if player == null:
		push_error("PlayerSpawner: failed to instantiate player_scene as Node3D.")
		return

	player.name = node_name
	player.set_multiplayer_authority(peer_id)
	player.global_transform = spawn_transform

	get_parent().add_child(player, true)
	spawned[peer_id] = player

	print("Spawned player ", peer_id, " at ", player.global_transform.origin)

	# IMPORTANT: force all peers to place the replicated copy at the same transform
	_sync_spawn_transform.rpc(peer_id, spawn_transform)


@rpc("authority", "reliable", "call_local")
func _sync_spawn_transform(peer_id: int, spawn_transform: Transform3D) -> void:
	call_deferred("_apply_spawn_transform", peer_id, spawn_transform)


func _apply_spawn_transform(peer_id: int, spawn_transform: Transform3D) -> void:
	var node_name: String = str(peer_id)
	var player: Node = get_parent().get_node_or_null(node_name)

	if player == null:
		await get_tree().process_frame
		player = get_parent().get_node_or_null(node_name)

	if player == null:
		await get_tree().process_frame
		player = get_parent().get_node_or_null(node_name)

	if player != null and player is Node3D:
		var player_3d: Node3D = player as Node3D
		player_3d.global_transform = spawn_transform
		print("Applied synced spawn transform for ", peer_id, " at ", player_3d.global_transform.origin)
	else:
		print("Failed to apply synced spawn transform for ", peer_id)
