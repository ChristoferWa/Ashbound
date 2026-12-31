extends RefCounted

# Build the original button-driven scene without instantiating campaign services.
static func create(script: Script):
	var game = script.new()
	var player = preload("res://visuals/player_visual.tscn").instantiate()
	player.name = "PlayerVisual"
	game.add_child(player)
	var fx = preload("res://vfx/combat.gd").new()
	fx.name = "CombatEffects"
	game.add_child(fx)
	var hud = preload("res://ui/hud.gd").new()
	hud.name = "HUD"
	game.add_child(hud)
	return game
