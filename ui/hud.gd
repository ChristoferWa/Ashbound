extends Node2D

const HudWeapons = preload("res://combat/weapons.gd")
const Game = preload("res://main.gd")
const INK := Color("0d0c17")
const IRON := Color("282336")
const GOLD := Color("ecbd76")
const BONE := Color("fff0cb")
const JADE := Color("8fe5ac")
const BLOOD := Color("ff6468")
const GLYPHS := {
	"left": ["...##", "..##.", ".##..", "##...", ".##..", "..##.", "...##"],
	"jump": ["...#...", "..###..", ".#####.", "##.#.##", "...#...", "...#...", "...#..."],
	"attack": ["....###", "....###", "...###.", "#.###..", ".###...", "..###..", ".#..#..", "#......"],
	"parry": ["...#...", "#######", "#..#..#", "#..#..#", "#..#..#", ".#.#.#.", "..###..", "...#..."],
	"dodge": ["##..##..", ".##..##.", "..##..##", ".##..##.", "##..##.."],
	"loot": [".#####.", "#.....#", "#.....#", "#######", "#..#..#", "#.....#", "#######"],
	"heart": [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."],
	"crown": ["....#....", "#..###..#", "##.###.##", "#########", ".#######.", ".........", ".#######."],
	"skull": ["..#####..", ".#######.", "#########", "#..###..#", "#..###..#", ".###.###.", "..#####..", "..#.#.#.."]
}
const LABELS := {"attack":"HIT", "jump":"JUMP", "loot":"LOOT", "parry":"PARRY", "dodge":"ROLL"}
@onready var game := get_parent() as Game

const Bosses = preload("res://bosses/expansion_090/classification.gd")
const Registry = preload("res://enemies/expansion/registry.gd")
var layer := CanvasLayer.new()
var surface := Node2D.new()
var status := {}
var last_values := []
const SLOTS := {
	"hp": Rect2(146,1,65,21), "skill": Rect2(214,1,179,21), "weapon": Rect2(396,1,195,21),
	"flask": Rect2(2,22,111,19), "resources": Rect2(116,22,179,19),
	"title": Rect2(300,22,208,14), "health": Rect2(510,22,80,14), "bar": Rect2(302,36,286,5)
}

func toolbar(safe: Rect2) -> Rect2:
	return Rect2(safe.position, Vector2(safe.size.x - 46, 43))

func _ready() -> void:
	layer.layer = 5
	add_child(layer)
	layer.add_child(surface)
	surface.draw.connect(_paint)
	visibility_changed.connect(_sync_visibility)
	_sync_visibility()

func _sync_visibility() -> void:
	layer.visible = is_visible_in_tree()

func _boss() -> Dictionary:
	if game.hp > 0 and not game.won:
		for enemy in game.enemies:
			if enemy.hp > 0 and Bosses.is_boss(enemy.kind):
				return enemy
	return {}

func _boss_title(e: Dictionary) -> String:
	var name_text := "Executioner"
	if Bosses.IDS.has(e.kind):
		name_text = Bosses.IDS[e.kind].capitalize()
	elif Registry.TYPES.has(e.kind):
		name_text = Registry.TYPES[e.kind].name
	var ai = e.get("brain")
	if ai:
		name_text += "  P%d" % ai.phase
		if ai.state == ai.State.WINDUP:
			name_text += "  " + ai.attack
		elif ai.state == ai.State.RECOVER and Bosses.IDS.has(e.kind):
			name_text += "  Broken" if ai.interrupted else ("  Exposed" if e.kind == 41 else "")
	return name_text

func _physics_process(_delta: float) -> void:
	var mobile = game.get_node_or_null("Mobile")
	var safe: Rect2 = mobile.safe if mobile else get_viewport_rect()
	var field = game.get("field")
	var run = field.run if field else null
	var f = run.flask if run else null
	var ability = game.get("ability")
	var boss := _boss()
	var ai = boss.get("brain")
	var drop := _pickup()
	var available: bool = ability and ability.locked and ability.can_activate(game)
	var legacy := not game.buttons.is_empty()
	# Only rebuild strings and draw commands when displayed values change.
	var values := [safe, game.hp, game.weapon, game.rarity, game.room, game.won, game.cleared(),
		boss.get("kind"), boss.get("hp"), boss.get("max_hp"), drop.get("item"),
		drop.get("weapon"), drop.get("rarity")]
	if ai:
		values.append_array([ai.phase, ai.state, ai.attack, ai.get("interrupted")])
	if f:
		values.append_array([f.charges, f.get("max_charges"), f.remaining > 0, ceili(f.cooldown*10),
			run.gold, run.materials.get("ore",0), run.bag.size(), run.ward])
	if ability and ability.locked:
		values.append_array([ability.selected, ceili(ability.cooldown*10), available])
	if legacy:
		values.append_array([game.fingers.values(), ceili(game.cooldown*10)])
	if values == last_values:
		return
	last_values = values
	status = {
		"safe":safe, "flask":"", "resources":"", "skill":"",
		"title":_boss_title(boss) if boss else "",
		"major":Bosses.is_major(boss.get("kind",-1)),
		"health":boss.get("hp",0), "maximum":boss.get("max_hp",1),
		"offer":"", "tier":drop.get("rarity",0)
	}
	if f:
		var capacity: int = f.max_charges if "max_charges" in f else f.CAPACITY
		status.flask = "Flask %d/%d" % [f.charges, capacity]
		if f.remaining > 0:
			status.flask += "  Using"
		elif f.cooldown > 0:
			status.flask += "  %.1fs" % (ceilf(f.cooldown * 10) / 10)
		status.resources = "%d gold   %d ore   Bag %d%s" % [
			run.gold, run.materials.get("ore",0), run.bag.size(), "   Ward" if run.ward else ""]
	if ability and ability.locked:
		status.skill = ability.selected.capitalize()
		if ability.cooldown > 0:
			status.skill += "  %.1fs" % (ceilf(ability.cooldown * 10) / 10)
		else:
			status.skill += "  READY" if available else "  —"
	if drop and game.hp > 0 and not game.won:
		status.offer = drop.item.label() if drop.has("item") else _item(drop.weapon, drop.rarity)
	surface.queue_redraw()

func _text(center: Vector2, value: String, size: int, color: Color) -> void:
	surface.draw_string(game.font, center - Vector2(120, 0), value, HORIZONTAL_ALIGNMENT_CENTER, 240, size, color)

func _glyph(key: String, center: Vector2, color: Color, scale_px := 2) -> void:
	var rows: Array = GLYPHS["left" if key == "right" else key]
	var start := (center - Vector2(rows[0].length(), rows.size()) * scale_px / 2).round()
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "#":
				var column: int = rows[y].length() - x - 1 if key == "right" else x
				surface.draw_rect(Rect2(start + Vector2(column, y) * scale_px, Vector2.ONE * scale_px), color)

func _panel(rect: Rect2, edge: Color) -> void:
	surface.draw_rect(rect, INK)
	surface.draw_rect(rect.grow(-2), edge, false, 1)
	for x in [rect.position.x, rect.end.x - 6]:
		for y in [rect.position.y, rect.end.y - 6]:
			surface.draw_rect(Rect2(x, y, 6, 6), edge)
			surface.draw_rect(Rect2(x + 2, y + 2, 2, 2), INK)

func _slot(box: Rect2, value: String, color: Color, pixels := 12) -> void:
	while pixels > 9 and game.font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x > box.size.x:
		pixels -= 1
	surface.draw_string(game.font, box.position + Vector2(0,box.size.y/2 + pixels*.35),
		value, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, pixels, color)

func _paint() -> void:
	if status.is_empty():
		return
	var safe: Rect2 = status.safe
	var width := toolbar(safe).size.x
	surface.draw_set_transform(safe.position, 0, Vector2(width / 594, 1))
	surface.draw_rect(Rect2(0,0,594,43), Color("0d0c17ed"))
	surface.draw_rect(Rect2(0,42,594,1), GOLD)
	_glyph("heart", Vector2(14,12), BLOOD)
	_panel(Rect2(26,3,118,18), GOLD)
	surface.draw_rect(Rect2(30,7,110,10), Color("472036"))
	var fill := roundf(110 * clampf(game.hp / 100.0,0,1))
	surface.draw_rect(Rect2(30,7,fill,10), Color("bf2947"))
	surface.draw_rect(Rect2(30,7,fill,3), BLOOD)
	_slot(SLOTS.hp, "%d/100" % maxi(game.hp,0), BONE,13)
	_slot(SLOTS.flask, status.flask, JADE)
	_slot(SLOTS.resources, status.resources, GOLD,11)
	_slot(SLOTS.skill, status.skill, JADE if status.skill.ends_with("READY") else BONE)
	_slot(SLOTS.weapon, _item(game.weapon,game.rarity), JADE if game.rarity else GOLD,11)
	if status.title != "":
		_slot(SLOTS.title, status.title, Color("ffcb94"),11)
		_slot(SLOTS.health, "%d/%d" % [status.health,status.maximum], BONE,11)
		surface.draw_rect(SLOTS.bar, IRON)
		surface.draw_rect(Rect2(SLOTS.bar.position,Vector2(SLOTS.bar.size.x*clampf(float(status.health)/status.maximum,0,1),5)),Color("ff993e"))
		if status.major:
			surface.draw_rect(Rect2(444,36,2,5),BONE)
	else:
		var room_label := "ROOM %d" % (game.room+1)
		if game.cleared() and not game.won:
			room_label += "    EXIT  >>"
		_slot(Rect2(300,21,290,20),room_label,GOLD)
	if status.offer != "":
		_panel(Rect2(228,46,224,22), GOLD)
		_slot(Rect2(234,46,212,22),status.offer,JADE if status.tier else GOLD)
	surface.draw_set_transform(Vector2.ZERO)
	var drop := _pickup()
	for key in game.buttons:
		_button(key, game.buttons[key], drop)
	if game.hp <= 0 or game.won:
		_result(game.hp > 0)

func _item(weapon: int, rarity: int) -> String:
	return ["COMMON", "UNCOMMON", "RARE", "EPIC", "LEGENDARY"][clampi(rarity,0,4)] + "  " + HudWeapons.NAMES[weapon].to_upper()

func _pickup() -> Dictionary:
	# Match perform("loot") when several drops overlap.
	for i in range(game.drops.size() - 1, -1, -1):
		if absf(game.drops[i].x - game.hero.x) < 100:
			return game.drops[i]
	return {}

func _button(key: String, p: Vector2, drop: Dictionary) -> void:
	var held := game.fingers.values().has(key)
	var locked := key in ["parry", "dodge"] and game.cooldown > 0
	var accent := GOLD if key == "attack" else BONE
	if key == "loot":
		accent = Color("9991a6") if drop.is_empty() else (JADE if drop.rarity else GOLD)
	if locked:
		accent = Color("94899b")
	surface.draw_circle(p, 27, INK)
	surface.draw_circle(p, 25, GOLD if held else Color("746078"))
	surface.draw_circle(p, 23, Color("583741") if held else IRON)
	if locked:
		surface.draw_arc(p, 24, -PI/2, -PI/2 + TAU * (1 - game.cooldown / 0.7), 36, GOLD, 3)
	var movement := key in ["left", "right"]
	_glyph(key, p if movement else p - Vector2(0, 6), accent, 3 if movement else 2)
	if not movement:
		var label: String = "%.1fs" % (ceilf(game.cooldown * 10) / 10) if locked else LABELS[key]
		_text(p + Vector2(0, 14), label, 10, accent)

func _result(victory: bool) -> void:
	var edge := GOLD if victory else BLOOD
	surface.draw_rect(Rect2(0, 0, 640, 360), Color("08061399"))
	_panel(Rect2(136, 88, 368, 148), edge)
	_glyph("crown" if victory else "skull", Vector2(320, 116), edge, 4)
	_text(Vector2(320, 163), "RUN COMPLETE" if victory else "DEFEATED", 24, edge)
	_text(Vector2(320, 187), "ROOM %d    •    %s" % [game.room + 1, HudWeapons.NAMES[game.weapon]], 12, BONE)
	_text(Vector2(320, 218), "Tap any control or press R to restart", 12, GOLD)
