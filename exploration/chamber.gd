extends CanvasLayer

const Rules = preload("rules.gd")
const Registry = preload("res://enemies/expansion/registry.gd")
const RUNES = [470, 180, 730]
const BLUE = Color("#84efed")
const GOLD = Color("#ffcf77")

var game
var site := {}
var active := false
var wave_id := ""
var step := 0
var clock := 0.0
var damage := 0
var saved_drops := []
var saved_traps := []
var banner := Label.new()
var enter := Button.new()
var notice := 0.0

func mount(host) -> void:
	game = host
	layer = 8
	host.add_child(self)
	banner.position = Vector2(0,55)
	banner.size = Vector2(640,22)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size",14)
	banner.add_theme_color_override("font_color",GOLD)
	banner.add_theme_constant_override("outline_size",5)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(banner)
	enter.position = Vector2(110,84)
	enter.custom_minimum_size.y = 48
	enter.size = Vector2(420,48)
	enter.add_theme_font_size_override("font_size",15)
	enter.pressed.connect(begin)
	add_child(enter)

func bind_room() -> void:
	active = false
	site = Rules.describe(game.campaign, game.campaign.current)
	enter.hide()
	banner.text = ""
	notice = 0
	clock = 0

func state() -> String:
	return game.campaign.exploration.get(site.id,"")

func blocks_healing() -> bool:
	return active and site.kind == 4

func record(value: String) -> bool:
	var states: Dictionary = game.campaign.exploration
	var old := state()
	states[site.id] = value
	if game.saves.capture_checkpoint(game):
		game._last_transaction = game._transaction()
		return true
	if old.is_empty():
		states.erase(site.id)
	else:
		states[site.id] = old
	game._open()
	return false

func tick(delta: float) -> void:
	if site.is_empty() or game.hp <= 0 or game.won:
		return
	var safe: Rect2 = game.get_node("Mobile").safe
	banner.position.x = safe.get_center().x - 320
	enter.position.x = safe.get_center().x - enter.size.x / 2
	clock += delta
	if active:
		progress()
		return
	if not game.cleared():
		return
	notice -= delta
	if notice <= 0:
		banner.text = ""
	if state() in ["spent","claimed"]:
		return
	if site.clue == 2 and state() == "":
		var ledge := Rect2(site.x-45,235,90,10)
		if not game.platforms.has(ledge):
			game.platforms.append(ledge)
			game.art.set_platforms(game.platforms)
	var near := absf(game.hero.x - site.x) < 90
	if state() == "":
		if near:
			banner.text = Rules.HINTS[site.clue]
		if not Rules.discovered(site,game.hero,game.attack_time > 0):
			return
		if not record("found"):
			return
		if site.clue == 2:
			game.platforms.assign(game.campaign.room().platforms)
			game.art.set_platforms(game.platforms)
		game.burst(Vector2(site.x,265),BLUE)
		notice = 1.4
		banner.text = "Secret discovered • " + Rules.NAMES[site.kind]
	enter.visible = near and notice <= 0
	if near:
		if notice <= 0:
			banner.text = Rules.TASKS[site.kind]
		enter.text = "Enter Trial of %s • one attempt" % Rules.NAMES[site.kind] if site.kind != 6 else "Enter treasure chamber"
	elif notice <= 0:
		banner.text = "%d onward routes • 1 secret passage open" % game.campaign.routes().size()

func begin() -> void:
	if active or not game.playing or get_tree().paused or not enter.visible or game.hp <= 0:
		return
	if state() != "found" or not game.cleared() or not record("spent"):
		return
	enter.hide()
	active = true
	step = 0
	clock = 0
	damage = game.saves.run_stats.damage_taken
	game.field.enter(site.id,game.reward_depth(),[])
	saved_drops = game.drops.duplicate()
	saved_traps = game.traps.duplicate()
	game.drops.clear()
	game.traps.clear()
	game.field.run.flask.cancel()
	game.platforms.clear()
	if site.kind == 2:
		for i in 4:
			game.platforms.append(Rect2(164+i*145,245-(i%2)*42,92,12))
	game.art.set_platforms(game.platforms)
	reset_at(90)
	spawn_wave()

func reset_at(x: float) -> void:
	game.hero = Vector2(x,300)
	game.velocity = Vector2.ZERO
	game.camera_x = clampf(x-270,0,480)
	game.jumps = 0
	game.arrows.clear()
	game._clear_actions()

func spawn_wave() -> void:
	wave_id = site.id + "/wave/" + str(step)
	game.enemies.clear()
	game.visuals.clear()
	game.dead.clear()
	if site.kind in [2,6]:
		return
	var elite: bool = site.kind == 3
	var first := 1 if site.kind == 5 else step % 2
	var base: int = {2:4,3:7,4:10}.get(game.biome,0)
	first += base
	var enemy := Registry.spawn(game, 450 if game.hero.x < 330 else game.hero.x-260, first, elite)
	if elite:
		enemy.elite = true
		enemy.max_hp *= 2
		enemy.hp = enemy.max_hp
	if site.kind == 1 or (site.kind == 0 and step == 2):
		Registry.spawn(game, 530, base + 1)


func hot(index: int) -> bool:
	return fmod(clock + index * 0.65, 2.4) > 1.65

func progress() -> void:
	var k: int = site.kind
	var total: int = Rules.WAVES[k]
	if k == 2 and game.hero.x < 40:
		leave()
		game._checkpoint()
		banner.text = "Trial abandoned"
		notice = 2
		return
	banner.text = Rules.TASKS[k] + "   %d/%d" % [mini(step+1,total),total]
	if k == 2:
		banner.text += " • ← exit at start"
	if k == 1 and damage != game.saves.run_stats.damage_taken:
		banner.text = "Defeat the pair • flawless bonus lost"
	match k:
		2:
			if game.hero.y == 300 and game.hero.x > 150:
				step = 0
				reset_at(90)
			for i in 4:
				var p: Rect2 = game.platforms[i]
				if absf(game.hero.x-p.get_center().x) <= 46 and game.hero.y == p.position.y:
					if hot(i):
						step = 0
						reset_at(90)
					elif step == i:
						step += 1
			if step < total:
				return
		5:
			if step < 3:
				if absf(game.hero.x-RUNES[step]) < 27:
					step += 1
					game.burst(game.hero,BLUE)
					if step == 2 and game.cleared():
						spawn_wave()
				return
			if not game.cleared():
				return
		6:
			if absf(game.hero.x-475) > 38:
				return
			step = 1
		_:
			if not game.cleared():
				return
			step += 1
			if step < total:
				spawn_wave()
				return
	claim()

func claim() -> bool:
	if not active or not game.playing or not game.saves.has_checkpoint() or game.hp <= 0 or state() != "spent" or not game.cleared():
		return false
	if step < Rules.WAVES[site.kind]:
		return false
	var prize := Rules.reward(site,damage == game.saves.run_stats.damage_taken,game.progression)
	leave()
	var wallet = game.field.run
	var old_ward: bool = wallet.ward
	wallet.gold += prize.gold
	wallet.ward = old_ward or prize.ward
	if prize.item:
		game.drops.append({x=float(site.x),item=prize.item,rarity=prize.item.rarity,
			weapon=maxi(0,game.Weapons.NAMES.find(prize.item.title))})
	if not record("claimed"):
		wallet.gold -= prize.gold
		wallet.ward = old_ward
		game.drops.assign(saved_drops)
		return false
	notice = 3
	banner.text = "Cleared • +%d gold" % prize.gold
	if prize.ward:
		banner.text += " • Iron ward"
	if prize.item:
		banner.text += " • " + prize.item.title
	game.burst(game.hero,GOLD)
	return true

func paint() -> void:
	if site.is_empty() or not game.playing or not game.cleared() and not active:
		return
	var x: float = site.x-game.camera_x
	if active:
		# Seal the normal route and mark the chamber with hanging pennants.
		game.draw_rect(Rect2(1070-game.camera_x,232,34,68),Color("#302535"))
		for i in 6:
			var pole: float = 80.0 + 190*i - game.camera_x
			var edge := 130.0 + 3*sin(clock*2+i)
			game.draw_colored_polygon(PackedVector2Array([Vector2(pole-16,0),Vector2(pole+16,0),
				Vector2(pole+16,edge),Vector2(pole,edge+14),Vector2(pole-16,edge)]),Color("#8c3452"))
			game.draw_arc(Vector2(pole,edge-16),9,0,TAU,12,GOLD,2)
		if site.kind == 2:
			game.draw_string(ThemeDB.fallback_font,Vector2(62-game.camera_x,295),"START",0,-1,14,GOLD)
			game.draw_string(ThemeDB.fallback_font,Vector2(620-game.camera_x,167),"FINISH",0,-1,14,GOLD)
			for i in 4:
				var p: Rect2 = game.platforms[i]
				p.position.x -= game.camera_x
				game.draw_rect(p,Color.TOMATO if hot(i) else BLUE)
				if step == i:
					game.draw_circle(p.get_center()-Vector2(0,24),6,GOLD)
		elif site.kind == 5 and step < 3:
			game.draw_circle(Vector2(RUNES[step]-game.camera_x,267),12,BLUE)
			game.draw_set_transform_matrix(game.camera.screen_space())
			game.draw_string(ThemeDB.fallback_font,Vector2(290,105),"←" if game.hero.x > RUNES[step] else "→",0,-1,22,GOLD)
			game.draw_set_transform_matrix(Transform2D.IDENTITY)
		elif site.kind == 6:
			game.draw_rect(Rect2(450-game.camera_x,270,50,30),Color.SADDLE_BROWN)
			game.draw_rect(Rect2(450-game.camera_x,277,50,5),GOLD)
			game.draw_rect(Rect2(470-game.camera_x,275,10,12),GOLD)
		return
	if state() in ["claimed","spent"]:
		return
	var y := 232 if site.clue == 2 and state() == "" else 290
	game.draw_circle(Vector2(x,y),17+3*sin(clock*4),Color(0.5,1,1,0.18))
	if state() == "found" or site.clue == 1:
		game.draw_rect(Rect2(x-17,238,34,62),Color(0.05,0.09,0.12,0.85))
		game.draw_arc(Vector2(x,238),17,PI,TAU,18,BLUE,2)
	elif site.clue == 0:
		game.draw_rect(Rect2(x-20,240,40,60),Color("#474052"))
		game.draw_polyline(PackedVector2Array([Vector2(x,240),Vector2(x-9,265),Vector2(x+6,270),Vector2(x,294)]),GOLD,2)
	else:
		game.draw_rect(Rect2(x-17,y,34,6),BLUE)

func leave() -> void:
	active = false
	game.field.enter(game.campaign.room().room_id,game.reward_depth(),[])
	game.drops.assign(saved_drops)
	game.traps.assign(saved_traps)
	game.platforms.assign(game.campaign.room().platforms)
	game.art.set_platforms(game.platforms)
	reset_at(site.x)
