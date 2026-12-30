extends "res://controls/mobile.gd"

func _context() -> String:
	if game.hero.x <= 115:
		return "EXIT"
	if absf(game.hero.x - 180) <= 48:
		return "TRAIN"
	return ""

func _visible_action(id: String) -> bool:
	return id != "heal" and super._visible_action(id)

func _input(event: InputEvent) -> void:
	if mode == Mode.PLAY and event is InputEventScreenTouch and event.pressed and event.position.y < safe.position.y + 44 and not $Gear.get_global_rect().has_point(event.position):
		return
	super._input(event)
