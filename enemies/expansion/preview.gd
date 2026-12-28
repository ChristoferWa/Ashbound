extends "res://combat/game.gd"

const Registry = preload("registry.gd")
const Trap = preload("res://hazards/trap.gd")

var selection := 4
var elite := false
var trap: Trap
var caption := ""

func reset_game() -> void:
	super.reset_game()
	# Reuse the flat boss arena and the actual player controller.
	room = 2
	load_room()
	enemies.clear()
	visuals.clear()
	trap = null
	if selection <= 12:
		var enemy := Registry.spawn(self, 375, selection, elite)
		caption = ("Elite " if enemy.elite else "") + Registry.TYPES[selection].name
	else:
		caption = Trap.DEFINITIONS.keys()[selection - 13]
		trap = Trap.new(caption, 315)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_N:
				selection = wrapi(selection + 1, 4, 13 + Trap.DEFINITIONS.size())
				reset_game()
				return
			KEY_B:
				elite = not elite
				reset_game()
				return
	super._input(event)

func _simulate(delta: float) -> void:
	var running := freeze <= 0 and hp > 0 and not won
	super._simulate(delta)
	if running and trap and hp > 0 and not won:
		trap.tick(self, delta)

func _draw() -> void:
	super._draw()
	if trap:
		trap.paint(self)
	draw_string(font, Vector2(145, 66), caption + "   [N] Next   [B] Elite", HORIZONTAL_ALIGNMENT_CENTER, 350, 13)
