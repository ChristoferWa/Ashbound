extends RefCounted

const Service = preload("service.gd")
const Arsenal = preload("res://arsenal/catalog.gd")
const Loot = preload("res://items/loot.gd")
var _id := Service.DEFAULT
var _mods: Dictionary = Service.ROSTER[Service.DEFAULT].modifiers

func id() -> String:
	return _id

func bind(profile: Dictionary) -> void:
	var roster := Service.new()
	roster.read_profile(profile)
	_id = roster.selected_id()
	_mods = roster.modifiers()

# Called only on a fresh Pack. Do not put the engine's placeholder in the bag.
func equip_start(pack) -> void:
	var weapon := Arsenal.by_id(Loot.catalog, Service.ROSTER[_id].weapon)
	var placeholder = pack.equip(weapon)
	if placeholder:
		pack.discard(placeholder)
	# The common shield is already equipped by combat/game.gd.

func incoming(amount: int, hp: int, blocked: bool) -> int:
	if amount <= 0:
		return amount
	if _id == "vanguard" and blocked:
		return maxi(1, amount - _mods.guard)
	if _id == "revenant" and hp > 0 and hp <= _mods.threshold:
		return ceili(amount * _mods.incoming_percent / 100.0)
	return amount

func parry_cooldown(seconds: float) -> float:
	return maxf(0, seconds - _mods.get("parry_refund", 0.0))

func dodge_cooldown(seconds: float) -> float:
	return seconds * _mods.get("dodge", 1.0)

func impact(enemy: Dictionary, damage: int, hp: int) -> int:
	var statuses: Dictionary = enemy.get("statuses", {})
	match _id:
		"shade":
			if statuses.has("poison"):
				return roundi(damage * _mods.critical)
		"ashweaver":
			if statuses.has("fire") or statuses.has("poison") or statuses.has("bleed"):
				return roundi(damage * _mods.afflicted)
		"revenant":
			if hp > 0 and hp <= _mods.threshold:
				return roundi(damage * _mods.outgoing)
	return damage

# After calculating damage, so the first application cannot boost its own hit.
# Existing equipment effects may upgrade this short status to full duration.
func apply_status(enemy: Dictionary, step: int, effects) -> void:
	var key := ""
	if _id == "shade" and step == _mods.poison_step:
		key = "poison"
	elif _id == "ashweaver" and step == _mods.fire_step:
		key = "fire"
	if key.is_empty() or enemy.get("statuses", {}).has(key):
		return
	effects._apply(enemy, key)
	enemy.statuses[key].ticks = 1
