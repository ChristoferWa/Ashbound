extends RefCounted

enum { GREATSWORD, LONGSWORD, DAGGERS, SPEAR, WARHAMMER, AXE }
const NAMES := ["Greatsword", "Longsword", "Daggers", "Spear", "Warhammer", "Axe"]
const VISUAL := [0, 1, 2, 0, 0, 1]
# Each step is (windup seconds, recovery seconds, reach px, damage).
const CHAINS := [
	[Vector4(.20,.29,85,30), Vector4(.24,.34,90,42)],
	[Vector4(.12,.19,63,20), Vector4(.10,.18,60,18), Vector4(.17,.24,72,30)],
	[Vector4(.06,.12,43,11), Vector4(.07,.11,44,11), Vector4(.06,.13,43,12), Vector4(.10,.18,50,19)],
	[Vector4(.14,.23,105,19), Vector4(.12,.22,98,17), Vector4(.20,.30,119,29)],
	[Vector4(.30,.42,74,45), Vector4(.36,.48,81,62)],
	[Vector4(.17,.25,57,26), Vector4(.22,.28,67,35), Vector4(.13,.31,61,31)]
]
# Remaining recovery in which a roll can cancel the swing.
const ROLL_WINDOW := [.06, .12, .11, .10, .03, .08]

static func step(id: int, index: int, aerial: bool) -> Vector4:
	var move: Vector4 = CHAINS[id][index]
	if aerial:
		move.x *= .75
		move.y += .06
		move.w = roundf(move.w * 1.15)
	return move
