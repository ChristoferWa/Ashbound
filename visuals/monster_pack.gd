extends "res://visuals/enemy_visual.gd"

const PATH := "res://assets/third_party/luizmelo/"
static var catalog: Dictionary = {}
var spec: Dictionary
var clips := {}
var clock := 0.0
var state_clock := 0.0
var previous := ""
var last_x := 0.0
var moving := false
var family: String

func _init(id: int, name: String) -> void:
	super(0)
	kind = id
	family = name
	if catalog.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH+"manifest.json"))
		if parsed is Dictionary:
			catalog = parsed.enemies
	spec = catalog.get(name, {})
	if spec.is_empty():
		return
	for key in spec.animations:
		var texture: Texture2D = load(PATH + spec.animations[key].path)
		if texture:
			clips[key] = texture

func advance(enemy: Dictionary, delta: float) -> void:
	moving = absf(enemy.x-last_x) > 0.05
	last_x = enemy.x
	if enemy.dir != 0:
		facing = enemy.dir
	if enemy.hp <= 0:
		death_time += delta
	else:
		clock += delta
	state_clock += delta

func paint(canvas: Node2D, enemy: Dictionary, feet: Vector2) -> void:
	if spec.is_empty():
		return
	var ai = enemy.brain
	if kind > 3 and enemy.hp > 0:
		for zone in ai.zones:
			zone.paint(canvas, feet.y, enemy.x-feet.x)
	var name: String = spec.defaultAnimation
	if family == "mimic":
		name = "idle_transformed"
	if moving:
		for option in ["run","walk","fly","flight"]:
			if clips.has(option):
				name = option
				break
	if enemy.hp <= 0:
		name = "death"
	elif enemy.hurt > 0:
		name = "hurt" if clips.has("hurt") else "take_hit"
	elif ai.state == ai.State.WINDUP or ai.state == ai.State.ACTIVE:
		name = "attack" if clips.has("attack") else "attack_1"
	if name != previous:
		state_clock = 0.0
		previous = name
	if not clips.has(name):
		return
	var clip: Dictionary = spec.animations[name]
	var texture: Texture2D = clips[name]
	var frame_size := Vector2(spec.frame.width,spec.frame.height)
	var frame := int(state_clock * float(clip.frameRate))
	if name.begins_with("attack") and ai.state == ai.State.WINDUP:
		frame = int(clampf(1.0-ai.remaining/maxf(0.01,ai.anticipation),0,1)*float(clip.frames)*0.65)
	if clip.repeat == -1:
		frame %= int(clip.frames)
	elif name == "death" and frame >= int(clip.frames):
		return
	else:
		frame = mini(frame,int(clip.frames)-1)
	var columns := maxi(1,int(texture.get_width()/frame_size.x))
	var source := Rect2(Vector2(frame%columns,frame/columns)*frame_size,frame_size)
	source.position.y = floorf(float(frame)/columns)*frame_size.y
	var scale_factor: float = spec.render.scale * 1.35
	var extent := frame_size * scale_factor
	var lift: float = float(ai.lift) if kind > 3 else 0.0
	var anchor := feet - Vector2(0,lift)
	var tint := Color.WHITE if not enemy.get("elite",false) else Color("ffdca0")
	if enemy.hurt > 0:
		tint = Color(1.8,1.3,1.3)
	canvas.draw_set_transform(anchor.round(),0,Vector2(facing,1))
	canvas.draw_texture_rect_region(texture,Rect2(-extent*Vector2(spec.render.origin.x,spec.render.origin.y),extent),source,tint)
	canvas.draw_set_transform(Vector2.ZERO)
	if enemy.hp > 0:
		var bar := anchor-Vector2(16,45)
		canvas.draw_rect(Rect2(bar,Vector2(32,3)),Color("3a2831"))
		canvas.draw_rect(Rect2(bar,Vector2(32.0*enemy.hp/enemy.max_hp,3)),Color("c25858"))
		warning(canvas, ai, bar + Vector2(16,5))
		if enemy.get("elite",false):
			canvas.draw_string(ThemeDB.fallback_font,bar-Vector2(0,4),"ELITE",HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("ffdca0"))
