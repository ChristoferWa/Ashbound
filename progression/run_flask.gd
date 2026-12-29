extends "res://consumables/flask.gd"

var max_charges: int

func _init(modifiers: Dictionary) -> void:
	max_charges = clampi(modifiers.get("max_flask_charges", CAPACITY), CAPACITY, 4)
	charges = max_charges

func refill() -> bool:
	if charges >= max_charges or remaining > 0:
		return false
	charges += 1
	return true
