extends RefCounted

const Pulse = preload("pulse.gd")
# radius, damage, effect, warning, active, clearance, rest
const DEFINITIONS := {
	"spikes": [32, 9, "steel", 0.8, 0.35, 24, 2.2],
	"toxic_pool": [46, 8, "venom", 1.0, 1.6, 14, 2.5],
	"falling_debris": [30, 12, "rock", 1.1, 0.14, 150, 3.0],
	"timed_blades": [40, 13, "bone", 0.85, 0.2, 32, 1.8],
}

var pulse: Pulse
var rest: float
var remaining := 0.0

func _init(id: String, x: float, offset := 0.0) -> void:
	var spec: Array = DEFINITIONS[id]
	pulse = Pulse.new(x, spec[0], spec[1], spec[2], spec[3], spec[4], spec[5])
	rest = spec[6]
	remaining = offset

func tick(game, delta: float) -> void:
	if remaining > 0:
		remaining -= delta
		return
	pulse.tick(game, delta)
	if pulse.done():
		remaining = rest
		pulse.age = 0
		pulse.spent = false

func paint(game) -> void:
	if remaining <= 0:
		pulse.paint(game, game.GROUND, game.camera_x)
