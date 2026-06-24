@tool
extends Node3D

@export var plank_scene: PackedScene
@export var plank_count: int = 15
@export var plank_spacing: float = 1.2   # gap between planks
@export var bridge_width_offset: float = 0.0

@onready var anchor_left  = $Anchor
@onready var anchor_right = $Anchor2
@onready var plank_holder = $Planks
@onready var joint_holder = $Joints


var planks: Array = []

func _ready():
	if Engine.is_editor_hint():
		build_bridge()
	else:
		build_bridge()

func build_bridge():
	clear_bridge()
	planks.clear()

	# Direction from left to right anchor
	var start_pos = anchor_left.global_position
	var end_pos   = anchor_right.global_position
	var direction = (end_pos - start_pos).normalized()
	var total_dist = start_pos.distance_to(end_pos)

	# Adjust spacing to fit exactly
	var actual_spacing = total_dist / (plank_count - 1)

	# Create planks
	for i in range(plank_count):
		var plank = plank_scene.instantiate()
		plank_holder.add_child(plank)

		var pos = start_pos + direction * (i * actual_spacing)
		plank.global_position = pos

		# Face along bridge direction
		plank.look_at(pos + direction, Vector3.UP)

		# Slight sag for realism
		var t = float(i) / (plank_count - 1)
		plank.global_position.y -= sin(t * PI) * 0.5

		planks.append(plank)

	# Connect joints
	for i in range(planks.size() - 1):
		create_joint(planks[i], planks[i + 1])

	# Connect ends to anchors
	create_joint(anchor_left, planks[0])
	create_joint(planks[-1], anchor_right)

	print("Bridge built with ", plank_count, " planks")

func create_joint(a: Node3D, b: Node3D):
	var joint = PinJoint3D.new()
	joint_holder.add_child(joint)

	var pos = (a.global_position + b.global_position) / 2.0
	joint.global_position = pos

	joint.node_a = a.get_path()
	joint.node_b = b.get_path()

func clear_bridge():
	for c in plank_holder.get_children():
		c.queue_free()
	for j in joint_holder.get_children():
		j.queue_free()
	
#func _process(delta):
	#update_ropes()
#
#func update_ropes():
	#var rope_left = $Rope_Left
	#var rope_right = $Rope_Right
#
	#rope_left.clear_points()
	#rope_right.clear_points()
#
	#for plank in planks:
		#var left = plank.global_position + plank.transform.basis.x * -0.5 + Vector3.UP * 1.5
		#var right = plank.global_position + plank.transform.basis.x * 0.5 + Vector3.UP * 1.5
		#
		#rope_left.add_point(left)
		#rope_right.add_point(right)
