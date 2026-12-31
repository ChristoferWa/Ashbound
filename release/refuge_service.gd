extends RefCounted

const Selection = preload("res://characters/selection.gd")
const Account = preload("res://progression/service.gd")
const Relics = preload("res://relics/service.gd")
var account: Account
var relics: Relics
var saves
var available := true
var confirm_abandon := false

func _init(a: Account,r: Relics,s) -> void:
	account = a
	relics = r
	saves = s

func flags() -> Dictionary:
	var result := {}
	for id in Account.UPGRADES:
		result[id] = account.owns(id)
	var retired := account.inactive()
	if not retired.is_empty():
		result.retired = retired
	result.discoveries = saves.profile.get("arsenal_discoveries",[])
	return result

func snapshot() -> Dictionary:
	var modifiers := account.get_run_modifiers()
	var result := {"preview":false,"balance":"Ash Shards: %d" % account.balance(),
		"has_save":saves.has_checkpoint(),"decor":{"forge":modifiers.weapon_discovery_tier,
		"flasks":modifiers.max_flask_charges-2,"relics":modifiers.relic_slots},
		"blacksmith":[],"alchemist":[],"relic_keeper":[],"archivist":[]}
	if not available:
		result.balance = "Save could not be loaded. Original data retained."
	for id in Account.UPGRADES:
		var u: Dictionary = Account.UPGRADES[id]
		var section := "blacksmith" if u.category == "Weapons" else ("alchemist" if u.category == "Flasks" else "relic_keeper")
		result[section].append({"id":id,"title":u.name,"detail":("Unlocked" if account.owns(id) else "%d shards" % u.cost)+" · "+u.description,"enabled":available and not saves.has_checkpoint() and account.can_purchase(id)})
	relics.sync_progression(flags())
	for id in Relics.DATA:
		var r: Dictionary = Relics.DATA[id]
		var owned := relics.owns(id)
		var picked: bool = id in relics.selected
		result.relic_keeper.append({"id":"relic/"+id,"title":r.get("name",id.capitalize()),"detail":("Equipped" if picked else ("Select" if owned else "%d shards" % r.cost)),"enabled":available and not saves.has_checkpoint() and (picked or (owned and relics.selected.size()<relics.capacity()) or (not owned and account.balance()>=r.cost))})
	result.characters = Selection.snapshot(saves.profile, not available or saves.has_checkpoint())
	var stats: Dictionary = saves.profile.get("statistics",{})
	for category in stats.get("secret_categories", {}):
		result.archivist.append({"id":"","title":category,"detail":"Secret discovered","enabled":false})
	for key in stats:
		if stats[key] is int:
			result.archivist.append({"id":"","title":key.capitalize(),"detail":str(stats[key]),"enabled":false})
	if saves.has_checkpoint():
		result.archivist.append({"id":"abandon","title":"Abandon saved run","detail":"Requires confirmation","enabled":true})
	return result

func perform(_npc: String,id: String) -> String:
	if not available:
		return "Save unavailable"
	# The run is over. Whatever was asked for, its result has to be saved first.
	if saves.settlement_pending():
		return "The result of your last run was saved." if saves.save_profile() else saves.settlement_notice()
	if id == "abandon":
		if not confirm_abandon:
			confirm_abandon = true
			return "Select Abandon again to confirm."
		confirm_abandon = false
		return "Run abandoned" if saves.clear_checkpoint() else "Could not save"
	if saves.has_checkpoint():
		return "Finish or abandon the current run first."
	# Never spend anything that could not be saved.
	if not saves.finish_quarantine():
		return "Free up storage first. Nothing was changed."
	if id.begins_with("character/"):
		if not saves.select_character(id.trim_prefix("character/")):
			return "Character unavailable or save failed."
		return "Character selected"
	if id.begins_with("relic/"):
		var key := id.trim_prefix("relic/")
		if not relics.owns(key):
			if not relics.unlock(key,func(cost): return account.spend_relic(key,cost)):
				return "Not enough shards"
		elif key in relics.selected:
			relics.selected.erase(key)
		elif relics.selected.size()<relics.capacity():
			relics.selected.append(key)
		else:
			return "No free relic slot"
	elif not account.purchase(id):
		return "Upgrade unavailable"
	if not saves.save_profile():
		available = false
		return "Save failed. Restart before making further changes."
	return "Saved"
