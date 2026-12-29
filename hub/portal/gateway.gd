extends "res://hub/pixel.gd"

const AETHER := Color("71eaff")
const CORE := Color("8655ff")
var elapsed := 0.0
var tick := -1
var flare := 0.0

# Respond to the existing departure UI without owning or delaying transitions.
func on_conversation(id: String) -> void:
	if id == "gatekeeper":
		ignite()

func ignite() -> void:
	flare = 1.0
	queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	flare = maxf(0.0, flare - delta * 1.6)
	var next := int(elapsed * 24.0)
	if next == tick:
		return
	tick = next
	# Only the first row of the Pixor sheet faces the player.
	$Arch.frame = floori(elapsed * 12.0) % 12
	queue_redraw()

func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(elapsed * 2.8)
	glow(0, -84, 99, CORE, 0.45 + pulse * 0.17 + flare * 0.35)
	glow(0, -99, 46, AETHER, 0.32 + pulse * 0.2 + flare * 0.55)
	# Three trails taper into the vortex and stay inside the opening.
	for arm in 3:
		for j in 17:
			var u := j / 16.0
			var angle := elapsed * 2.6 + arm * TAU / 3.0 - u * 4.7
			var radius := 3.0 + u * 30.0
			var x := roundi(cos(angle) * radius)
			var y := -99 + roundi(sin(angle) * radius * 0.83)
			block(x, y, 3, 3, Color(AETHER, 0.88 - u * 0.65))
	diamond(0, -99, 3 + roundi(pulse * 2 + flare * 4), Color.WHITE)
	for side in [-1, 1]:
		for j in 4:
			var y := -39 - j * 22
			diamond(side * 49, y, 5, INK)
			diamond(side * 49, y, 3, AETHER if (tick / 6 + j) % 4 == 0 else VIOLET)
	for i in 26:
		var age := fmod(i * 0.618 + elapsed * (0.25 + 0.04 * (i % 5)), 1.0)
		var x := (i * 43) % 126 - 63 + sin(age * 5 + i) * 9
		block(x, -10 - age * 166, 2, 3, Color(AETHER, sin(age * PI)))
	if flare > 0.0:
		draw_arc(Vector2(0, -99), 12 + (1 - flare) * 65, 0, TAU, 48, Color(AETHER, flare), 2)
