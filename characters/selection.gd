extends RefCounted

const Service = preload("service.gd")

# Reuse the sanctuary's scrollable, safe-area-aware dialogue panel.
static func snapshot(profile: Dictionary, locked: bool) -> Dictionary:
	var roster := Service.new()
	roster.read_profile(profile)
	var rows := []
	for id in roster.available():
		var entry: Dictionary = Service.ROSTER[id]
		var selected: bool = id == roster.selected_id()
		var owned: bool = id in roster.unlocked()
		var status := "Selected" if selected else ("Unlocked" if owned else "Locked")
		var requirement: String = entry.requirement
		if entry.goal > 0:
			requirement += "  (%d/%d)" % [roster.progress(id), entry.goal]
		rows.append({
			"id": "character/" + id,
			"title": "%s · %s\n%s\n%s + Shield" % [entry.name, status, entry.description, entry.weapon.capitalize()],
			"detail": "%s\n%s" % [entry.passive, requirement],
			"enabled": owned and not selected and not locked,
		})
	return {"id": roster.selected_id(), "name": Service.ROSTER[roster.selected_id()].name, "rows": rows}
