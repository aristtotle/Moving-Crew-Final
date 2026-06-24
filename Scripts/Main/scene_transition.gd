extends CanvasLayer

var pending_scene := ""

@onready var fade_rect = $ColorRect
@onready var animation_player = $AnimationPlayer


func change_scene(scene_path: String):

	pending_scene = scene_path

	visible = true

	animation_player.play("fade_out")

	await animation_player.animation_finished

	get_tree().change_scene_to_file(scene_path)


func fade_in():

	visible = true

	animation_player.play("fade_in")

	await animation_player.animation_finished

	visible = false
