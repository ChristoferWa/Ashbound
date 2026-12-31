extends "res://visuals/enemy_visual.gd"

# Original pixel stamps. Origin is the bottom middle of each stamp.
const RAT := [
	"  ss  ss    ", "  shhhs     ", "  sllhs     ", " sshhhssss  ",
	"shhhhhhhhes ", "shhllhhhhhhs", " sshhhssssss", "   ss   l l ",
]
const TOAD := [
	"   sss  sss ", "  shles shes", " sshhhsshhhs", "shhhhhhhhhhs",
	"shhllhssssss", "shllhhhhllls", " shhlllllls ", "ssshhsssssss",
]
const MAW := [
	"ss      ss    ", "shs    shs    ", " shsssshhss   ", " shllhhhhhhss ",
	" sshhhhsheehs ", "  shhhhhhhhhss", " sshhlhsssssss", " shllhsl   l  ",
	"shllhhss  ss  ", "shhhhhlsssss  ",
]
const SKULL := [
	"   ssssss   ", "  shhhhhhs  ", " shllllllhs ", " shllssllls ",
	" shhleslses ", "  shlllslls ", "   sslllls  ", "    slsls   ",
]
const WING := [
	"ssss        ", " shhsss     ", " shllhhss   ", "  shllhhss  ",
	"  shhlhhhs  ", "   s shshhs ", "      s  shs",
]
const CROWN := ["e   e   e", "hs shs sh", "hhlhlhlhh", "shhhehhhs"]
const ANTLERS := ["s   s   s  s", "l s l   l sl", "hlh l   hlh ", "  hlh   hl  ", "   hlh hl   ", "     hlh    "]
const STAFF := ["  e  ", " hele", "hsesh", " hhh ", "  l  ", "  h  ", "  h  ", "  h  ", "  h  ", "  h  ", "  h  ", "  h  ", "  h  ", "  h  ", "  l  ", "  s  ", "  h  ", "  l  "]
const BLADE := ["  l  ", " hl  ", " hl  ", " hl  ", " hl  ", " hl  ", " hl  ", " hl  ", " hl  ", " hl  ", " hl  ", "shlhs", "  s  ", "  h  ", "  h  ", "  s  ", "  h  ", "  l  "]

var ink: Dictionary
var size_px: int
var clock := 0.0

func _init(id: int) -> void:
	super(0)
	kind = id
	size_px = 3 if kind in [6, 9, 12] else 2
	var palette: Array = [
		["646445", "c6bb73", "baff39"], ["447054", "94c461", "ecff59"],
		["247366", "94d889", "dfff36"], ["864038", "dc8752", "ffdb64"],
		["723752", "d36244", "ffbd55"], ["83412b", "e6ad68", "ffed85"],
		["455777", "d4d5ba", "70faff"], ["604781", "bccbdd", "70ffff"],
		["41427a", "efc780", "68edff"],
	][kind - 4]
	ink = {"s": Color("191523"), "h": Color(palette[0]), "l": Color(palette[1]), "e": Color(palette[2])}

func advance(enemy: Dictionary, delta: float) -> void:
	super.advance(enemy, delta)
	if enemy.hurt <= 0:
		clock += delta

func _stamp(c: Node2D, art: Array, at: Vector2) -> void:
	for y in art.size():
		var row: String = art[y]
		for x in row.length():
			if row[x] != " ":
				c.draw_rect(Rect2(at + Vector2(x - floori(row.length() * 0.5), y - art.size()), Vector2.ONE), ink[row[x]])

func paint(canvas: Node2D, enemy: Dictionary, feet: Vector2) -> void:
	if enemy.hp <= 0:
		# Use the inherited death sequence without indexing legacy height tables.
		var frame := int(death_time * 12)
		if frame < death.size():
			var extent := death[frame].get_size() * (2 if size_px == 3 else 1)
			canvas.draw_texture_rect(death[frame], Rect2(feet - extent * Vector2(0.5, 1), extent), false)
		return
	var ai = enemy.brain
	for zone in ai.zones:
		zone.paint(canvas, feet.y, enemy.x - feet.x)
	var beat := int(clock * 8) % 2
	var charging: bool = ai.state == ai.State.WINDUP
	var striking: bool = ai.state == ai.State.ACTIVE
	var bob := beat + (2 if charging else 0)
	var base := (feet - Vector2(0, ai.lift)).round()
	var scale_xy := Vector2(facing, 1) * size_px
	canvas.draw_set_transform(base, 0, scale_xy)
	var body: Color = Color.WHITE if enemy.hurt > 0 else ink.h
	for side in [-1, 1]:
		var step: int = side * (1 if beat else -1)
		canvas.draw_rect(Rect2(side * 3 + step - 1, -6, 3, 6), ink.s)
		canvas.draw_rect(Rect2(side * 3 + step, -5, 2, 4), body)
	var torso := Vector2(0, -4 + bob)
	canvas.draw_rect(Rect2(torso + Vector2(-6, -8), Vector2(12, 9)), ink.s)
	canvas.draw_rect(Rect2(torso + Vector2(-5, -7), Vector2(10, 7)), body)
	canvas.draw_rect(Rect2(torso + Vector2(-4, -7), Vector2(8, 1)), ink.l)
	if kind >= 10:
		if kind != 10:
			canvas.draw_rect(Rect2(-6, -9 + bob, 12, 8), body)
		_stamp(canvas, SKULL, torso + Vector2(1, -7))
		var hand := torso + Vector2(7 if striking else 5, -6 if charging else -3)
		canvas.draw_line(torso + Vector2(2, -5), hand, ink.s, 3)
		var angle := -0.65 if charging else (1.45 if striking else 0.25)
		var grip := base + hand * scale_xy
		var pose := Transform2D(angle, Vector2.ZERO).scaled(scale_xy)
		pose.origin = grip
		canvas.draw_set_transform_matrix(pose)
		# Grip pixel (2, 14) is the local pivot in both 5x18 sprites.
		_stamp(canvas, BLADE if kind == 10 else STAFF, Vector2(0, 4))
		canvas.draw_set_transform(base, 0, scale_xy)
		canvas.draw_rect(Rect2(hand - Vector2.ONE, Vector2(3, 3)), ink.l)
	else:
		var head := torso + Vector2(6 if striking else 4, -2)
		if kind == 8:
			_stamp(canvas, WING, torso + Vector2(-5, -4 - 5 * beat))
		if kind == 6:
			_stamp(canvas, MAW, head + Vector2(-9, -6 + beat))
			_stamp(canvas, MAW, head + Vector2(-1, -10 - beat))
		if kind == 9:
			_stamp(canvas, ANTLERS, head + Vector2(0, -9))
		if kind == 4:
			canvas.draw_rect(Rect2(-11, -7 + beat, 6, 2), ink.l)
		_stamp(canvas, RAT if kind == 4 else (TOAD if kind == 5 else MAW), head)
	if kind == 10:
		canvas.draw_rect(Rect2(-6, -20 + bob, 13, 3), ink.h)
		canvas.draw_rect(Rect2(-5, -20 + bob, 11, 1), ink.l)
	if kind == 11:
		canvas.draw_rect(Rect2(-6, -21 + bob, 3, 10), ink.h)
		canvas.draw_rect(Rect2(-5, -22 + bob, 11, 3), ink.h)
	if enemy.elite or kind == 12:
		_stamp(canvas, CROWN, Vector2(0, (-20 if kind >= 10 else -15) + bob))
	if charging or ai.phase == 2:
		for i in 4:
			canvas.draw_rect(Rect2(i * 5 - 8, -int(clock * 22 + i * 6) % 24, 1, 2), ink.e)
	if ai.phase == 2:
		canvas.draw_rect(Rect2(-6, -5, 12, 1), ink.e)
	canvas.draw_set_transform(Vector2.ZERO)
	warning(canvas, ai, base - Vector2(0,62))
	if ai.spec.has("late") and not canvas.has_node("HUD"):
		var bar := feet.round() - Vector2(32, 90)
		canvas.draw_rect(Rect2(bar, Vector2(64, 4)), ink.s)
		canvas.draw_rect(Rect2(bar, Vector2(64.0 * enemy.hp / enemy.max_hp, 4)), ink.e)
		canvas.draw_rect(Rect2(bar + Vector2(31, -1), Vector2(2, 6)), Color.WHITE)
