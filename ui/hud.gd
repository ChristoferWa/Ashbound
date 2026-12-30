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

func _physics_process(_delta: float) -> void:
	position.y = -game.position.y
	queue_redraw()

func _text(center: Vector2, value: String, size: int, color: Color) -> void:
	draw_string(game.font, center - Vector2(120, 0), value, HORIZONTAL_ALIGNMENT_CENTER, 240, size, color)

func _glyph(key: String, center: Vector2, color: Color, scale_px := 2) -> void:
	var rows: Array = GLYPHS["left" if key == "right" else key]
	var start := (center - Vector2(rows[0].length(), rows.size()) * scale_px / 2).round()
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "#":
				var column: int = rows[y].length() - x - 1 if key == "right" else x
				draw_rect(Rect2(start + Vector2(column, y) * scale_px, Vector2.ONE * scale_px), color)

func _panel(rect: Rect2, edge: Color) -> void:
	draw_rect(rect, INK)
	draw_rect(rect.grow(-2), edge, false, 1)
	for x in [rect.position.x, rect.end.x - 6]:
		for y in [rect.position.y, rect.end.y - 6]:
			draw_rect(Rect2(x, y, 6, 6), edge)
			draw_rect(Rect2(x + 2, y + 2, 2, 2), INK)

func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 32), INK)
	draw_rect(Rect2(0, 30, 640, 2), Color("826044"))
	_glyph("heart", Vector2(19, 15), BLOOD, 3)
	_panel(Rect2(34, 5, 148, 21), GOLD)
	var fill := roundf(game.hp * 1.38)
	draw_rect(Rect2(39, 10, 138, 11), Color("472036"))
	draw_rect(Rect2(39, 10, fill, 11), Color("ad263e"))
	draw_rect(Rect2(39, 10, fill, 4), BLOOD)
	for i in range(1, 10):
		draw_rect(Rect2(39 + roundf(i * 13.8), 10, 1, 11), INK)
	_text(Vector2(202, 20), str(game.hp), 13, BONE)
	var biome = game.reward_depth() if game.has_method("reward_depth") else game.get("biome")
	_text(Vector2(320, 20), "ACT %d · 0.7.0" % (biome if biome != null else 1), 12, GOLD)
	var tint := JADE if game.rarity else BONE
	_glyph("attack", Vector2(447, 15), tint)
	var caption := _item(game.weapon, game.rarity)
	var pixels := 11
	while pixels > 8 and game.font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x > 145:
		pixels -= 1
	_text(Vector2(528, 20), caption, pixels, tint)
	if game.cleared() and not game.won:
		_panel(Rect2(250, 30, 140, 23), JADE)
		_text(Vector2(320, 46), "EXIT   >>", 12, JADE)
	var drop := _pickup()
	for key in game.buttons:
		_button(key, game.buttons[key], drop)
	if not drop.is_empty() and game.hp > 0 and not game.won:
		var edge := JADE if drop.rarity else GOLD
		_panel(Rect2(215, 57, 210, 28), edge)
		_text(Vector2(320, 75), drop.item.label() if drop.has("item") else _item(drop.weapon, drop.rarity), 12, edge)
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
	draw_circle(p, 27, INK)
	draw_circle(p, 25, GOLD if held else Color("746078"))
	draw_circle(p, 23, Color("583741") if held else IRON)
	if locked:
		draw_arc(p, 24, -PI/2, -PI/2 + TAU * (1 - game.cooldown / 0.7), 36, GOLD, 3)
	var movement := key in ["left", "right"]
	_glyph(key, p if movement else p - Vector2(0, 6), accent, 3 if movement else 2)
	if not movement:
		var label: String = "%.1fs" % (ceilf(game.cooldown * 10) / 10) if locked else LABELS[key]
		_text(p + Vector2(0, 14), label, 10, accent)

func _result(victory: bool) -> void:
	var edge := GOLD if victory else BLOOD
	draw_rect(Rect2(0, 0, 640, 360), Color("08061399"))
	_panel(Rect2(136, 88, 368, 148), edge)
	_glyph("crown" if victory else "skull", Vector2(320, 116), edge, 4)
	_text(Vector2(320, 163), "RUN COMPLETE" if victory else "DEFEATED", 24, edge)
	_text(Vector2(320, 187), "ROOM %d    •    %s" % [game.room + 1, HudWeapons.NAMES[game.weapon]], 12, BONE)
	_text(Vector2(320, 218), "Tap any control or press R to restart", 12, GOLD)
