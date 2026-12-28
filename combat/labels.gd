extends "res://ui/hud.gd"

const Weapons = preload("res://combat/weapons.gd")

# Drops carry real IDs. The equipped slot and result use a legacy sprite ID.
func _item(id: int, tier: int) -> String:
	return ("RARE" if tier else "COMMON") + "  " + Weapons.NAMES[id].to_upper()

func _text(center: Vector2, value: String, size: int, color: Color) -> void:
	var id: int = game.get("equipped")
	if center == Vector2(544, 20):
		value = _item(id, game.rarity)
	elif center == Vector2(320, 187):
		value = value.replace(Game.WEAPONS[game.weapon], Weapons.NAMES[id])
	super._text(center, value, size, color)
