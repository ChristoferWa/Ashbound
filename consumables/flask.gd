extends RefCounted

const CAPACITY := 2
const DURATION := 0.65
const COOLDOWN := 4.0
var charges := CAPACITY
var remaining := 0.0
var cooldown := 0.0
var _start_hp := 0

func begin(hp: int, maximum: int) -> bool:
	if hp <= 0 or hp >= maximum or charges <= 0 or cooldown > 0 or remaining > 0:
		return false
	_start_hp = hp
	remaining = DURATION
	return true

func cancel() -> void:
	if remaining > 0:
		remaining = 0
		cooldown = 0.75

func advance(delta: float, hp: int, maximum: int, interrupted := false) -> int:
	delta = maxf(delta, 0)
	cooldown = maxf(0, cooldown - delta)
	if remaining <= 0:
		return hp
	if interrupted or hp < _start_hp or hp >= maximum:
		cancel()
		return hp
	remaining = maxf(0, remaining - delta)
	if remaining > 0:
		return hp
	charges -= 1
	cooldown = COOLDOWN
	return mini(maximum, hp + maxi(1, roundi(maximum * 0.30)))

func refill() -> bool:
	if charges >= CAPACITY or remaining > 0:
		return false
	charges += 1
	return true
