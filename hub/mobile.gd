extends "res://controls/mobile.gd"

func _context() -> String:
	return "TALK" if game and game.nearby_npc() != "" else ""

func _visible_action(id: String) -> bool:
	if mode == Mode.EDIT:
		return true
	return id in ["joystick", "jump", "dodge"] or (id == "interact" and _context() != "")

func _interact() -> void:
	game.talk()
