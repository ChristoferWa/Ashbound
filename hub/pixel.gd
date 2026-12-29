extends Node2D

const INK := Color("100f20")
const GOLD := Color("f5b765")
const BRASS := Color("a06340")
const STONE := Color("41374a")
const PALE := Color("ffe6a4")
const TEAL := Color("7dfbe3")
const VIOLET := Color("d79fff")

func block(x: float, y: float, w: float, h: float, tint: Color) -> void:
	draw_rect(Rect2(roundf(x), roundf(y), roundf(w), roundf(h)), tint)

func diamond(x: int, y: int, r: int, color: Color) -> void:
	for i in range(-r, r + 1):
		var w := r - absi(i)
		block(x - w, y + i, w * 2 + 1, 1, color)

func glow(x: int, y: int, radius: int, color: Color, strength := 0.6) -> void:
	for i in range(16, 0, -1):
		draw_circle(Vector2(x,y), radius * i / 16.0, Color(color, strength * (17 - i) / 115))
