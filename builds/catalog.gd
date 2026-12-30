extends RefCounted

# Rare rolls always have an independent trigger. Epic rows pair an enabler
# with a payoff, even when the other slot is still common.
const WEAPON := ["fire", "poison", "bleed", "lightning", "chilling", "static_charge",
	"ember_strike", "toxic_edge", "executioners_edge", "bloodsteel"]
const SHIELD := ["riposte", "fury", "harvest", "frozen_guard", "thunder_guard",
	"momentum", "counterforce", "static_charge"]
const WEAPON_PAIRS := [
	["fire", "scorching"], ["fire", "combustion"], ["ember_strike", "heatwave"],
	["poison", "corrosion"], ["toxic_edge", "virulent"], ["poison", "venom_harvest"],
	["chilling", "shatter"], ["chilling", "winters_grasp"],
	["lightning", "conductive"], ["static_charge", "stormbound"],
	["bleed", "executioners_edge"], ["bloodsteel", "fury"], ["lightning", "momentum"],
	["fire", "harvest"], ["poison", "riposte"],
]
const SHIELD_PAIRS := [
	["fire", "heatwave"], ["ember_strike", "combustion"],
	["poison", "virulent"], ["toxic_edge", "venom_harvest"],
	["frozen_guard", "shatter"], ["frozen_guard", "winters_grasp"],
	["thunder_guard", "conductive"], ["static_charge", "stormbound"],
	["counterforce", "riposte"], ["momentum", "bleed"], ["fury", "harvest"],
]


static func roll(shield: bool, epic: bool, ticket: int) -> Array:
	if epic:
		var pairs := SHIELD_PAIRS if shield else WEAPON_PAIRS
		return pairs[ticket % pairs.size()]
	var pool := SHIELD if shield else WEAPON
	return [pool[ticket % pool.size()]]
