extends "res://inventory/run.gd"

const Encounters = preload("registry.gd")
var selected := 40

func load_room() -> void:
	_clear_actions()
	enemies.clear()
	visuals.clear()
	particles.clear()
	arrows.clear()
	platforms.clear()
	drops.clear()
	hero = Vector2(188,GROUND)
	camera_x = 0
	velocity = Vector2.ZERO
	biome = Encounters.TABLE[selected][0]
	Encounters.spawn(self,434,selected)
	if is_instance_valid(art):
		art.free()
	art = preload("res://environment/biome.gd").new()
	art.z_index = -1
	art.configure([3,2,0,1][biome-5], WIDTH, GROUND, platforms)
	art.modulate = Color(Encounters.TABLE[selected][3]).lerp(Color.WHITE,.54)
	add_child(art)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_8:
			selected = 40 + event.keycode-KEY_1
			reset_game()
			return
	super._input(event)

func spawn_drop(_x: float) -> void:
	pass

func cleared() -> bool:
	return false

func _draw() -> void:
	super._draw()
	draw_set_transform_matrix(camera.screen_space())
	draw_string(font,Vector2(120,79),"Practice    ·    1–8 select or restart encounter",1,400,12,Color.WHITE)
