extends RefCounted

# Warning, live window, recovery, damage, half-width, height, accent.
const TYPES := {
	"icicle": [1.15, .20, 2.8, 12, 24, 110, "92eaff"],
	"frost": [1.0, 1.6, 3.2, 0, 44, 16, "a6eaff"],
	"lava": [1.10, 1.3, 2.8, 14, 35, 14, "ff6633"],
	"vent": [1.0, .48, 2.6, 11, 25, 68, "ffae40"],
	"embers": [1.25, .26, 3.0, 9, 33, 100, "ff9354"],
	"chandelier": [1.3, .64, 3.3, 13, 53, 38, "ffd179"],
	"spikes": [.95, .65, 2.6, 10, 32, 24, "c4cce1"],
	"sigil": [1.25, .35, 3.0, 12, 35, 52, "ff9bda"],
	"eruption": [1.2, .5, 2.9, 13, 35, 78, "c583ff"],
	"gravity": [1.0, 3.0, 1.6, 0, 55, 144, "87acff"],
}
enum Phase { REST, WARNING, ACTIVE }
var kind: String
var feet: Vector2
var warning: float
var duration: float
var cooldown: float
var damage: int
var radius: float
var height: float
var color: Color
var phase := Phase.REST
var elapsed := 0.0
var spent := false
var delay := 0.0
var first_cycle := true

func _init(desc: Dictionary, offset := 0.0) -> void:
	kind = desc.type
	feet = desc.feet
	var spec: Array = TYPES[kind]
	warning = maxf(spec[0], desc.get("warning", spec[0]))
	duration = clampf(desc.get("active", spec[1]), 0.12, spec[1])
	cooldown = maxf(spec[2], desc.get("cooldown", spec[2]))
	damage = spec[3]
	radius = spec[4]
	height = spec[5]
	color = Color(spec[6])
	delay = offset

func bounds() -> Rect2:
	return Rect2(feet - Vector2(radius, height), Vector2(radius * 2, height + 1))

func covers(point: Vector2) -> bool:
	return bounds().has_point(point)

func _swing() -> float:
	if phase != Phase.ACTIVE:
		return -1.0
	return -cos(PI * elapsed / duration)

func tick(game, delta: float, visible: bool) -> void:
	# Restart offscreen traps rather than accumulating invisible warnings.
	if not visible:
		phase = Phase.REST
		elapsed = cooldown if first_cycle else 0.0
		return
	elapsed += delta
	match phase:
		Phase.REST:
			if elapsed >= cooldown + delay:
				delay = 0
				elapsed = 0
				phase = Phase.WARNING
		Phase.WARNING:
			if elapsed >= warning:
				phase = Phase.ACTIVE
				elapsed = 0
				spent = false
				first_cycle = false
		Phase.ACTIVE:
			if elapsed >= duration:
				phase = Phase.REST
				elapsed = 0
	if phase != Phase.ACTIVE or damage == 0 or spent or not covers(game.hero):
		return
	if kind == "chandelier" and absf(game.hero.x - feet.x - _swing() * 38) > 15:
		return
	spent = true
	# A successful parry avoids the pulse without generating an enemy hit,
	# counterattack, on-kill event or relic feedback loop.
	if game.invulnerable <= 0 and game.parry <= 0:
		game.hurt_player(damage)

func paint(canvas: Node2D, camera_x: float) -> void:
	var p := (feet - Vector2(camera_x, 0)).round()
	var active := phase == Phase.ACTIVE
	var alert := phase == Phase.WARNING
	var progress := elapsed / warning if alert else 0.0
	var tint := color if active or alert else color.darkened(0.55)
	var span := Vector2(radius, 0)
	canvas.draw_rect(Rect2(p - span - Vector2(0, 4), Vector2(radius * 2, 4)), Color("271c36"))
	canvas.draw_line(p - span, p + span, tint, 2)
	if alert:
		canvas.draw_rect(Rect2(p - Vector2(radius, height), Vector2(radius * 2, height)), Color(color, .13))
		canvas.draw_line(p - span - Vector2(0, 4), p - span + Vector2(radius * 2 * progress, -4), Color("ffed89"), 3)
		for side in [-1, 1]:
			var edge: Vector2 = p + span * side
			canvas.draw_line(edge, edge + Vector2.UP * 13, Color("ffe99a"), 2)
	elif active:
		canvas.draw_rect(Rect2(p - Vector2(radius, height), Vector2(radius * 2, height)), Color(color, .26))
	match kind:
		"chandelier":
			var pivot := p + Vector2(0, -122)
			var lamp := p + Vector2(38 * _swing(), -20 - 7 * absf(_swing())).round()
			canvas.draw_line(pivot, lamp, Color("a87954"), 3)
			canvas.draw_line(lamp - Vector2(14, 0), lamp + Vector2(14, 0), tint, 4)
			for i in [-10, 0, 10]:
				canvas.draw_rect(Rect2(lamp + Vector2(i - 2, -9), Vector2(4, 8)), Color("fff3b1"))
		"icicle", "embers", "spikes":
			for x in range(-int(radius) + 5, int(radius), 10):
				var top := p + Vector2(x, -3)
				var length := height if active else 4.0
				if kind != "spikes":
					top.y -= height * (1.0 - progress * progress) if not active else 22.0
					length = -18.0 if kind == "icicle" else -7.0
				canvas.draw_colored_polygon(PackedVector2Array([top - Vector2(4, 0), top + Vector2(4, 0), top + Vector2(0, -length)]), tint)
		"sigil", "gravity", "frost":
			var center := p + Vector2(0, -12)
			canvas.draw_arc(center, 10 + progress * 8, 0, TAU, 12, tint, 2)
			for i in 6:
				var ray := Vector2.UP.rotated(i * TAU / 6 + elapsed)
				canvas.draw_line(center + ray * 4, center + ray * 14, tint, 2)
			if active:
				for x in [-18, 0, 18]:
					var y := fmod(elapsed * 65 + x + 36, height)
					canvas.draw_line(p + Vector2(x,-y), p + Vector2(x,-y-7), Color.WHITE, 2)
		_:
			for i in range(-int(radius) + 2, int(radius), 6):
				var rise := 3.0 + absf(sin(i + elapsed * 8)) * (height - 3 if active else 3.0)
				canvas.draw_rect(Rect2(p + Vector2(i, -rise), Vector2(4, rise)), tint)
				if active:
					canvas.draw_rect(Rect2(p + Vector2(i, -rise), Vector2(2, 3)), Color.WHITE)
