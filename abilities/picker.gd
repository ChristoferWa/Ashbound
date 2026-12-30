extends RefCounted

const Catalog = preload("catalog.gd")
var character := "vanguard"
var selected := "shield_bash"

func set_character(id: String) -> void:
	if Catalog.LOADOUTS.has(id) and character != id:
		character = id
		selected = Catalog.LOADOUTS[id][0]

func rows() -> Array:
	return [
		{"id":"cycle_ability", "title":"Active ability   ›",
			"detail":"%s  %ds" % [selected.capitalize(), Catalog.entry(selected).cooldown], "enabled":true}
	]

func cycle(id: String) -> bool:
	var options: Array = Catalog.LOADOUTS[character]
	match id:
		"cycle_ability":
			selected = options[(options.find(selected)+1) % options.size()]
		_:
			return false
	return true
