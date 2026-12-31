extends Node2D

const Run = preload("res://economy/run.gd")
const RunFlask = preload("res://progression/run_flask.gd")
const Item = preload("res://items/item.gd")
const Mobile = preload("res://controls/mobile.gd")
const Market = preload("res://economy/merchant_ui.gd")

const COLORS := {"currency":"ffce63", "material":"76dbca", "gear":"da93ff"}

var run: Run
var maximum := 100
var market := Market.new()
var _game
var _mobile: Mobile
var _cursor := 0
var _room: String
var _biome: int
var _sites: Array = []

func bind(game, mobile: Mobile, heal_center: Vector2, use_center: Vector2) -> void:
	_game = game
	game.progression_changed.connect(_refresh_pool)
	_mobile = mobile
	add_child(market)
	mobile.register_action("heal", "HEAL", Vector2(0.30,0.03), 40)
	mobile.register_action("interact", "USE", Vector2(0.50,0.91), 64)
	mobile.action_pressed.connect(action)
	mobile.collect_requested.connect(_collect)

func _refresh_pool(snapshot: Dictionary) -> void:
	if run:
		run.progression = snapshot.duplicate(true)

func start(run_seed: int) -> void:
	market.close()
	run = Run.new(run_seed)
	run.progression = _game.progression.duplicate(true)
	_cursor = 0
	_room = ""
	_sites.clear()

# Site dictionaries have kind, id, point, and optional guard IDs.
func enter(room: String, biome: int, sites: Array) -> void:
	market.close()
	run.flask.cancel()
	_room = room
	_biome = biome
	_sites = sites.duplicate(true)
	for site in _sites:
		if site.kind == "chest":
			run.chest(room, site.id, biome, site.point, site.get("guards", []))
	queue_redraw()

func slain(id: String, feet: Vector2, elite := false) -> void:
	run.defeat(_room, id, _biome, feet, elite)

func action(id: String) -> void:
	if run == null or _game.hp <= 0 or _game.won or get_tree().paused:
		return
	if id == "heal" and not _busy():
		if _game.get("chamber") and _game.chamber.blocks_healing():
			return
		run.flask.begin(_game.hp, maximum)
	elif id == "interact" and run.flask.remaining <= 0:
		_interact()

func _busy() -> bool:
	return _game.attack_time > 0 or _game.dodge_time > 0 or _game.freeze > 0 or _game.guarding

func _interact() -> void:
	var hero: Vector2 = _game.hero
	var nearby := run.nearby(_room, hero)
	if not nearby.is_empty():
		for id in nearby:
			run.collect(_room, hero, id, true)
		return
	for site in _sites:
		if hero.distance_to(site.point) > 48:
			continue
		var key := str([_room, site.id])
		match site.kind:
			"chest":
				if run.open(_room, site.id, hero):
					return
			"rest":
				if run.rest(key):
					return
			"merchant":
				_mobile.clear_input()
				market.present(run, _game.gear, key, _biome, _mobile.safe)
				return

	if not run.bag.is_empty() and not _busy():
		_cursor %= run.bag.size()
		var item := run.bag[_cursor]
		_cursor += 1
		var slot := "weapon" if item.slot == Item.Slot.WEAPON else "shield"
		var current: Item = _game.gear.current(item.slot)
		_mobile.compare(slot, _summary(current), _summary(item), _equip.bind(item))

func _summary(item: Item) -> String:
	if not item:
		return "Empty"
	if item.slot == Item.Slot.SHIELD:
		return "%s   %.0f%% block" % [item.label(), item.stat("block")] + item.comparison_suffix()
	return "%s   %.1f dmg / %.2f speed" % [item.label(), item.stat("damage"), item.stat("speed")] + item.comparison_suffix()

func _equip(item: Item) -> void:
	if not run.bag.has(item) or _game.pending_hit:
		return
	# Reuse the game's explicit equip path to update weapon IDs and stats together.
	var offer := {item=item, x=_game.hero.x}
	_game.drops.append(offer)
	_game.equip_drop(offer)
	if _game.gear.current(item.slot) == item:
		run.bag.erase(item)
	else:
		_game.drops.erase(offer)

func _collect(kind: String, token: Variant) -> void:
	if token is Dictionary and token.get("owner") == self and kind in ["currency","material"]:
		run.collect(_room, _game.hero, token.id)

func _physics_process(delta: float) -> void:
	if run == null or _room.is_empty():
		return
	if _game.hp <= 0 or _game.won:
		run.flask.cancel()
		queue_redraw()
		return
	_game.hp = run.flask.advance(delta, _game.hp, maximum, _busy())
	var nearby := run.nearby(_room, _game.hero)
	for id in nearby:
		if nearby[id] != "gear":
			_mobile.nearby(nearby[id], {owner=self, id=id})
	queue_redraw()

func _draw() -> void:
	if run == null or _room.is_empty():
		return
	var status := "%d gold   %d ore   Bag %d   Flask %d/%d" % [
		run.gold, run.materials.get("ore",0), run.bag.size(), run.flask.charges, int(run.flask.get("max_charges")) if run.flask is RunFlask else 2]
	if run.flask.cooldown > 0:
		status += "  %.1fs" % run.flask.cooldown
	if run.ward:
		status += "   Ward"
	draw_set_transform_matrix(_game.camera.screen_space())
	draw_string(ThemeDB.fallback_font, Vector2(10,49), status, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("ffda94"))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var offset := Vector2(_game.camera_x, 0)
	for site in _sites:
		var point: Vector2 = (site.point - offset).round()
		var label: String = site.kind.capitalize()
		var color := Color("f5cd80")
		if site.kind == "rest" and run.rested(str([_room,site.id])):
			label = "Spent"
			color = Color("ac9bad")
		if site.kind == "chest":
			var state := run.chest_state(_room, site.id)
			if state == "closed_out":
				continue
			if state == "guarded":
				label = "Guarded"
				color = Color("f18475")
			draw_rect(Rect2(point - Vector2(12,16),Vector2(24,16)),Color("743835"))
			draw_rect(Rect2(point - Vector2(12,11),Vector2(24,3)),color)
			draw_rect(Rect2(point - Vector2(2,10),Vector2(4,6)),color)
		else:
			draw_circle(point - Vector2(0,20),7,color)
			draw_rect(Rect2(point - Vector2(9,14),Vector2(18,14)),Color("80475d"))
		if _game.hero.distance_to(site.point) <= 48 and label not in ["Guarded","Spent"]:
			label = "USE " + label
		draw_string(ThemeDB.fallback_font, point - Vector2(48,32), label, HORIZONTAL_ALIGNMENT_CENTER,96,13,color)
	for marker in run.markers(_room):
		draw_circle(marker[0] - offset - Vector2(0,8),4,Color(COLORS[marker[1]]))
	var hero: Vector2 = _game.hero - offset
	if run.flask.remaining > 0:
		var progress := 1.0 - run.flask.remaining / run.flask.DURATION
		var lift := sin(PI * progress)
		draw_set_transform(hero + Vector2(_game.facing * 12,-20 - 18*lift), -_game.facing*lift)
		draw_rect(Rect2(-2,-8,4,5),Color("ffe7ac"))
		draw_circle(Vector2.ZERO,5,Color("d83e57"))
		draw_set_transform(Vector2.ZERO)
		draw_arc(hero - Vector2(0,30),23,-PI/2,TAU*progress-PI/2,24,Color("ffca72"),2)
