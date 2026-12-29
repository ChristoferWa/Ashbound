extends RefCounted

# Session-only fixtures. Production supplies the same two methods.
const PRICES := {"axe": 45, "shield": 35, "ember": 40, "veil": 50}
var ash := 280
var flask := 1
var unlocked := []
var equipped := ""
var has_save := true
var page := ""

func records() -> Array:
	var back := row("back", "All records", "Return")
	match page:
		"equipment":
			var equipment := [back, row("", "Greatsword", "Two-handed"),
				row("", "Daggers", "Paired blades")]
			if "axe" in unlocked:
				equipment.append(row("", "Cinder axe", "Heavy weapon"))
			if "shield" in unlocked:
				equipment.append(row("", "Iron shield", "Guard"))
			return equipment
		"bestiary":
			return [back, row("", "Hollow Guard", "Melee   ·   84 slain"),
				row("", "Ash Archer", "Ranged   ·   43 slain"),
				row("", "Ash Stalker", "Ambush   ·   18 slain"),
				row("", "Executioner", "Boss   ·   2 slain")]
		"statistics":
			return [back, row("", "Runs   /   victories", "12   /   2"),
				row("", "Enemies defeated", "147"), row("", "Lifetime ash", "960")]
	return [row("equipment", "Discovered equipment", "Browse"),
		row("bestiary", "Enemy bestiary", "Browse"),
		row("statistics", "Lifetime statistics", "Browse")]

func offer(id: String, title: String, passive := false) -> Dictionary:
	if id in unlocked:
		if passive:
			return row(id, title, "Remove" if equipped == id else "Equip")
		return row("", title, "Unlocked")
	return row(id, title, "%d ash" % PRICES[id], ash >= PRICES[id])

func row(id: String, title: String, detail: String, enabled := true) -> Dictionary:
	return {"id": id, "title": title, "detail": detail, "enabled": enabled and id != ""}

func snapshot() -> Dictionary:
	var cost := flask * 30
	var upgrade := row("flask", "Healing flask   ·   Lv %d" % flask,
		"%d ash" % cost if flask < 3 else "Maximum", flask < 3 and ash >= cost)
	return {
		"preview": true, "balance": "%d ash" % ash, "has_save": has_save,
		"decor": {"forge": int("axe" in unlocked) + int("shield" in unlocked),
			"flasks": flask - 1, "relics": int("ember" in unlocked) + int("veil" in unlocked)},
		"blacksmith": [offer("axe", "Cinder axe"), offer("shield", "Iron shield")],
		"alchemist": [upgrade, row("", "Healing per charge", "%d HP" % (20 + 10 * flask))],
		"relic_keeper": [offer("ember", "Ember   ·   +5% power", true),
			offer("veil", "Veil   ·   +10 health", true),
			row("", "Active relic", equipped.capitalize() if equipped else "None")],
		"archivist": records()
	}

func perform(npc: String, id: String) -> String:
	for entry in snapshot().get(npc, []):
		if entry.id != id or not entry.enabled:
			continue
		if npc == "archivist":
			page = "" if id == "back" else id
			return page.capitalize()
		if id == "flask":
			ash -= flask * 30
			flask += 1
			return "Flask improved"
		if id in unlocked:
			equipped = "" if equipped == id else id
			return "Loadout changed"
		ash -= PRICES[id]
		unlocked.append(id)
		return "Unlocked"
	return "Unavailable"
