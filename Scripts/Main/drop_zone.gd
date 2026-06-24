class_name DropZone
extends Area3D

@export var accepted_types: Array[String] = []
@export var objective_type: Array[String] = []
@export var level_manager: Node

var tracked_items := {}


func _ready():
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)


func _on_enter(body):
	var item = _find_item_base(body)

	if item == null:
		print("INVALID ITEMBASE:", body)
		return

	print("ENTERED ZONE:", item.item_type)
	print("Accepted Types:", accepted_types)

	if not item.item_type in accepted_types:
		print("INVALID:", item.item_type)
		return

	print("VALID:", item.item_type)

	if not tracked_items.has(item):
		tracked_items[item] = false

	item.current_drop_zone = self


func _on_exit(body):
	var item = _find_item_base(body)

	if item == null:
		return

	if not tracked_items.has(item):
		return

	print("EXITED ZONE:", item.item_type)

	var was_confirmed: bool = tracked_items[item]

	if was_confirmed and level_manager and level_manager.has_method("unregister_delivery"):
		level_manager.unregister_delivery(item)

	tracked_items.erase(item)

	if item.current_drop_zone == self:
		item.current_drop_zone = null


func confirm_item(item: ItemBase):
	print("CONFIRM CALLED FOR:", item.item_type)

	if item == null:
		return

	if not tracked_items.has(item):
		return

	if tracked_items[item] == true:
		return

	if not item.item_type in objective_type:
		return

	print("CONFIRMED:", item.item_type)

	tracked_items[item] = true

	if level_manager and level_manager.has_method("register_delivery"):
		level_manager.register_delivery(item)


func _find_item_base(body) -> ItemBase:
	var item = body

	while item and not (item is ItemBase):
		item = item.get_parent()

	if item and item is ItemBase:
		return item

	return null
