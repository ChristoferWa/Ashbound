extends RefCounted

# Atlas row order. Each frame stores both wrist offsets relative to the feet.
const WRISTS := {
	&"idle": [Vector4i(-11, -22, 10, -23), Vector4i(-11, -23, 10, -24), Vector4i(-11, -23, 10, -24), Vector4i(-11, -23, 10, -24), Vector4i(-11, -22, 10, -23), Vector4i(-11, -22, 10, -23), Vector4i(-11, -21, 10, -22), Vector4i(-11, -21, 10, -22)],
	&"run": [Vector4i(-15, -22, 16, -24), Vector4i(-14, -23, 15, -27), Vector4i(-11, -24, 12, -30), Vector4i(-8, -23, 9, -27), Vector4i(-7, -22, 8, -24), Vector4i(-8, -25, 9, -25), Vector4i(-11, -28, 12, -26), Vector4i(-14, -25, 15, -25)],
	&"jump": [Vector4i(-12, -32, 15, -35), Vector4i(-12, -32, 15, -37), Vector4i(-12, -31, 15, -38), Vector4i(-12, -32, 15, -37), Vector4i(-12, -32, 15, -35), Vector4i(-12, -33, 15, -34), Vector4i(-12, -33, 15, -32), Vector4i(-12, -32, 15, -33)],
	&"fall": [Vector4i(-12, -32, 15, -35), Vector4i(-12, -32, 15, -37), Vector4i(-12, -31, 15, -38), Vector4i(-12, -32, 15, -37), Vector4i(-12, -32, 15, -35), Vector4i(-12, -33, 15, -34), Vector4i(-12, -33, 15, -32), Vector4i(-12, -32, 15, -33)],
	&"land": [Vector4i(-10, -17, 14, -17), Vector4i(-10, -13, 14, -13), Vector4i(-10, -14, 14, -14), Vector4i(-10, -16, 14, -16), Vector4i(-10, -18, 14, -18), Vector4i(-10, -20, 14, -20), Vector4i(-10, -22, 14, -22), Vector4i(-10, -23, 14, -23)],
	&"dodge": [Vector4i(0, -12, 5, -13), Vector4i(0, -12, 5, -13), Vector4i(0, -12, 5, -13), Vector4i(0, -12, 5, -13), Vector4i(0, -12, 5, -13), Vector4i(0, -12, 5, -13), Vector4i(0, -12, 5, -13), Vector4i(0, -12, 5, -13)],
	&"attack": [Vector4i(-12, -27, 9, -26), Vector4i(-14, -34, 6, -31), Vector4i(-9, -41, 3, -33), Vector4i(7, -37, 0, -26), Vector4i(20, -28, -2, -24), Vector4i(21, -26, -1, -23), Vector4i(15, -21, 1, -22), Vector4i(2, -21, 10, -22)],
	&"block": [Vector4i(-8, -24, 13, -27), Vector4i(-8, -25, 13, -28), Vector4i(-8, -25, 13, -28), Vector4i(-8, -25, 13, -28), Vector4i(-8, -24, 13, -27), Vector4i(-8, -24, 13, -27), Vector4i(-8, -23, 13, -26), Vector4i(-8, -23, 13, -26)],
	&"parry": [Vector4i(-8, -24, 13, -27), Vector4i(-8, -25, 16, -31), Vector4i(-8, -25, 19, -34), Vector4i(-8, -25, 18, -33), Vector4i(-8, -24, 17, -31), Vector4i(-8, -24, 15, -29), Vector4i(-8, -23, 14, -27), Vector4i(-8, -23, 13, -26)],
	&"hurt": [Vector4i(-13, -20, 8, -24), Vector4i(-17, -16, 4, -28), Vector4i(-20, -13, 1, -31), Vector4i(-19, -14, 2, -30), Vector4i(-18, -15, 3, -29), Vector4i(-16, -17, 5, -27), Vector4i(-13, -20, 8, -24), Vector4i(-11, -22, 10, -22)],
	&"death": [Vector4i(-10, -18, 12, -19), Vector4i(-10, -15, 12, -16), Vector4i(-10, -12, 12, -13), Vector4i(-10, -9, 12, -10), Vector4i(-10, -8, 12, -9), Vector4i(0, -6, 9, -7), Vector4i(0, -6, 9, -7), Vector4i(0, -6, 9, -7)],
	&"heal": [Vector4i(-11, -22, 10, -24), Vector4i(-11, -23, 10, -28), Vector4i(-11, -23, 10, -33), Vector4i(-11, -23, 10, -38), Vector4i(-11, -22, 10, -39), Vector4i(-11, -22, 10, -38), Vector4i(-11, -21, 10, -32), Vector4i(-11, -21, 10, -26)],
	&"ability": [Vector4i(-12, -21, 7, -24), Vector4i(-12, -19, 4, -28), Vector4i(-12, -19, 5, -34), Vector4i(-12, -24, 10, -40), Vector4i(-12, -26, 13, -46), Vector4i(-12, -26, 15, -43), Vector4i(-12, -25, 16, -38), Vector4i(-12, -24, 13, -29)],
}
