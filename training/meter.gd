extends RefCounted

var seconds := 0.0
var total := 0
var highest := 0
var hits := 0
var criticals := 0
var parries := 0
var _samples: Array[Vector2] = []

func advance(delta: float) -> void:
	seconds += delta
	while not _samples.is_empty() and _samples.front().x <= seconds - 5.0:
		_samples.pop_front()

func record(amount: int, direct: bool, critical := false) -> void:
	if amount <= 0:
		return
	if direct:
		hits += 1
		criticals += int(critical)
		highest = maxi(amount, highest)
	total += amount
	_samples.append(Vector2(seconds, amount))

func dps(window: int) -> float:
	var damage := 0.0
	for sample in _samples:
		if sample.x > seconds - window:
			damage += sample.y
	return damage / window
