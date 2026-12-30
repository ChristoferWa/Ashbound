extends RefCounted

const Catalog = preload("catalog.gd")
var character := "vanguard"
var selected := "shield_bash"

func rows() -> Array:
	return [
		{"id":"cycle_character", "title":"Character   ›", "detail":character.capitalize(), "enabled":true},
		{"id":"cycle_ability", "title":"Active ability   ›",
			"detail":"%s  %ds" % [selected.capitalize(), Catalog.entry(selected).cooldown], "enabled":true}
	]

func cycle(id: String) -> bool:
	var names := Catalog.LOADOUTS.keys()
	var options: Array = Catalog.LOADOUTS[character]
	match id:
		"cycle_character":
			character = names[(names.find(character)+1) % names.size()]
			selected = Catalog.LOADOUTS[character][0]
		"cycle_ability":
			selected = options[(options.find(selected)+1) % options.size()]
		_:
			return false
	return true
