extends ItemBase

func _ready():
	super()
	
	item_name = "Plant"
	item_type = "plant"
	
	weight_class = "light"
	hold_force = 40.0  # slightly softer handling
	
	condition = 100.0
