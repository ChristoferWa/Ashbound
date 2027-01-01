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
const Accents = preload("res://ui/equipment_accents.gd")
var _receipts: Array[Dictionary] = []
var _opening := 0.0
var _chest_point := Vector2.ZERO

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
	_receipts.clear()
	_opening = 0.0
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
			_pickup(id, true)
		return
	for site in _sites:
		if hero.distance_to(site.point) > 48:
			continue
		var key := str([_room, site.id])
		match site.kind:
			"chest":
				var before := run.gold
				if run.open(_room, site.id, hero):
					_chest_point = site.point
					_opening = 0.65
					if run.gold > before:
						_receipt("+%d Gold" % (run.gold - before), Color(COLORS.currency))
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
		_pickup(token.id)

func _pickup(id: int, manual := false) -> void:
	var gold := run.gold
	var ore := int(run.materials.get("ore", 0))
	var count := run.bag.size()
	if not run.collect(_room, _game.hero, id, manual):
		return
	if run.gold > gold:
		_receipt("+%d Gold" % (run.gold - gold), Color(COLORS.currency))
	if run.materials.get("ore", 0) > ore:
		_receipt("+%d Ore" % (run.materials.ore - ore), Color(COLORS.material))
	if run.bag.size() > count:
		var item: Item = run.bag.back()
		_receipt("+ " + item.label(), Accents.COLORS[item.rarity])

func _receipt(text: String, ink: Color) -> void:
	_receipts.append({text=text, ink=ink, remaining=2.4})
	if _receipts.size() > 4:
		_receipts.pop_front()

func _physics_process(delta: float) -> void:
	if run == null or _room.is_empty():
		return
	if _game.hp <= 0 or _game.won:
		run.flask.cancel()
		queue_redraw()
		return
	_opening = maxf(0, _opening - delta)
	for row in _receipts:
		row.remaining -= delta
	while not _receipts.is_empty() and _receipts[0].remaining <= 0:
		_receipts.pop_front()
	_game.hp = run.flask.advance(delta, _game.hp, maximum, _busy())
	var nearby := run.nearby(_room, _game.hero)
	for id in nearby:
		if nearby[id] != "gear":
			_mobile.nearby(nearby[id], {owner=self, id=id})
	queue_redraw()

func _draw() -> void:
	if run == null or _room.is_empty():
		return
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
	if _opening > 0:
		_draw_opening(_chest_point - offset)
	for marker in run.markers(_room):
		var point: Vector2 = marker[0] - offset
		var ink := Color(COLORS[marker[1]])
		if marker[1] == "gear":
			var item: Item = marker[2]
			ink = Accents.COLORS[item.rarity]
			point.y -= 64
			var label := item.label()
			var font := ThemeDB.fallback_font
			var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 14
			var left := clampf(point.x - width / 2, 4, _game.camera.view_size().x - width - 4)
			var at := Vector2(left, point.y - 32).round()
			draw_rect(Rect2(at,Vector2(width,22)), Color("181422"))
			draw_string(font, at + Vector2(0,16), label, HORIZONTAL_ALIGNMENT_CENTER, width, 15, ink)
			draw_rect(Rect2(point - Vector2(6,6), Vector2(12,12)), Color("181422"))
			draw_line(point + Vector2(-4,4), point + Vector2(4,-4), ink, 3)
		else:
			draw_circle(point - Vector2(0,8),4,ink)
	var hero: Vector2 = _game.hero - offset
	if run.flask.remaining > 0:
		var progress := 1.0 - run.flask.remaining / run.flask.DURATION
		var lift := sin(PI * progress)
		draw_set_transform(hero + Vector2(_game.facing * 12,-20 - 18*lift), -_game.facing*lift)
		draw_rect(Rect2(-2,-8,4,5),Color("ffe7ac"))
		draw_circle(Vector2.ZERO,5,Color("d83e57"))
		draw_set_transform(Vector2.ZERO)
		draw_arc(hero - Vector2(0,30),23,-PI/2,TAU*progress-PI/2,24,Color("ffca72"),2)
	if not _receipts.is_empty():
		_draw_receipts()

func _draw_opening(point: Vector2) -> void:
	var t := 1.0 - _opening / 0.65
	var lid := point - Vector2(12, 12)
	draw_rect(Rect2(lid, Vector2(24,12)), Color("743835"))
	draw_line(lid, lid + Vector2(24,0).rotated(-minf(1, t * 4) * 1.45), Color(COLORS.currency), 4)
	for i in range(-2,3):
		var spark := point + Vector2(i * 19 * t, -14 - (68 - 6 * abs(i)) * t)
		draw_circle(spark, 3.5 * (1 - t), Color(COLORS.currency))

func _draw_receipts() -> void:
	draw_set_transform_matrix(_game.camera.screen_space())
	var safe := _mobile.safe
	var font := ThemeDB.fallback_font
	var y := safe.position.y + 52
	for row in _receipts:
		var fade := clampf(row.remaining * 3.0, 0, 1)
		var ink: Color = row.ink
		ink.a = fade
		var width := minf(safe.size.x - 16, font.get_string_size(row.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 24)
		var at := Vector2(safe.get_center().x - width / 2, y).round()
		draw_rect(Rect2(at, Vector2(width, 22)), Color(0.06,0.04,0.1,0.92 * fade))
		draw_rect(Rect2(at, Vector2(3,22)), ink)
		draw_string(font, at + Vector2(0,16), row.text, HORIZONTAL_ALIGNMENT_CENTER, width, 15, ink)
		y += 24
	draw_set_transform_matrix(Transform2D.IDENTITY)
