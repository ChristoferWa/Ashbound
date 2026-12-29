extends SceneTree

const Service = preload("res://progression/service.gd")
const Flask = preload("res://progression/run_flask.gd")
const PanelScene = preload("res://progression/ui/upgrade_panel.tscn")

var failures := 0
var notifications := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _run() -> void:
	_transactions()
	_replays()
	_imports()
	_campaign()
	await _panel()
	print("Progression failures: ", failures)
	quit(int(failures > 0))

func _transactions() -> void:
	var account := Service.new()
	account.changed.connect(func(): notifications += 1)
	var initial := account.on_new_run()
	check(initial == {"max_flask_charges": 2, "weapon_discovery_tier": 0, "relic_slots": 0}, "baseline")
	check(not account.purchase("unknown") and not account.owns("unknown"), "unknown ID")
	check(not account.purchase("healing_flask_1"), "empty wallet")
	check(not account.grant_reward("", "test", 4), "missing run")
	check(not account.grant_reward("run", " ", 4), "blank event")
	check(not account.grant_reward("run", "test", -1), "negative reward")
	check(not account.grant_reward("run", "test", 0), "zero reward")
	check(notifications == 0, "rejections do not notify")
	check(account.grant_reward("run", "test", 485), "fund tree")
	for id in ["healing_flask_2", "advanced_arsenal", "relic_slot_2"]:
		check(not account.can_purchase(id) and not account.purchase(id), "requires prerequisite " + id)
	check(account.balance() == 485 and notifications == 1, "failed purchases are atomic")
	var ids := ["healing_flask_1", "healing_flask_2", "weapon_discovery", "advanced_arsenal", "relic_slot_1", "relic_slot_2"]
	var costs := [25, 100, 40, 120, 50, 150]
	for i in ids.size():
		var id: String = ids[i]
		var before := account.balance()
		check(account.can_purchase(id) and account.purchase(id), "purchase " + id)
		check(account.owns(id) and not account.purchase(id), "duplicate " + id)
		check(account.balance() == before - costs[i], "price " + id)
		var modifiers := account.on_new_run()
		check(modifiers.max_flask_charges == mini(4, i + 3), "flask tier")
		check(modifiers.weapon_discovery_tier == clampi(i - 1, 0, 2), "weapon tier")
		check(modifiers.relic_slots == clampi(i - 3, 0, 2), "slot tier")
		var flask := Flask.new(modifiers)
		check(flask.charges == modifiers.max_flask_charges and not flask.refill(), "full flask")
		flask.charges -= 1
		check(flask.refill() and not flask.refill(), "refill limit")
	check(account.balance() == 0 and notifications == 7, "exact funds and one signal per transaction")
	check(initial.max_flask_charges == 2, "active run snapshot unchanged")

func _replays() -> void:
	var account := Service.new()
	for i in 50:
		account.on_new_run()
	check(account.balance() == 0, "no restart income")
	check(not account.on_run_completed("a") and not account.on_biome_cleared("a", 1), "no premature clear")
	check(not account.on_boss_killed("a", 5) and not account.on_elite_killed("a", 0), "invalid biome")
	for run_id in ["a", "b"]:
		var before := account.balance()
		for biome in range(1, 5):
			check(account.on_elite_killed(run_id, biome), "elite")
			check(not account.on_elite_killed(run_id, biome), "elite replay")
			check(account.on_boss_killed(run_id, biome), "boss")
			check(account.on_biome_cleared(run_id, biome), "clear")
			var restored := Service.new()
			check(restored.import_state(JSON.parse_string(JSON.stringify(account.export_state()))), "restore checkpoint")
			account = restored
			check(not account.on_boss_killed(run_id, biome), "boss replay")
			check(not account.on_biome_cleared(run_id, biome), "clear replay")
		check(account.on_run_completed(run_id) and not account.on_run_completed(run_id), "victory once")
		check(account.balance() - before == (125 if run_id == "a" else 110), "first victory once per profile")
	check(account.grant_reward("a/b", "c", 1) and account.grant_reward("a", "b/c", 1), "distinct ID pairs")

func _imports() -> void:
	var account := Service.new()
	account.grant_reward("run", "fixture", 101)
	var stale := account.export_state()
	account.purchase("healing_flask_1")
	var saved := account.export_state()
	var restored := Service.new()
	check(restored.import_state(JSON.parse_string(JSON.stringify(saved))), "JSON import")
	check(restored.export_state() == saved and restored.balance() == 76, "round trip")
	check(not restored.grant_reward("run", "fixture", 500), "changed amount replay")
	check(not restored.import_state(stale), "purchase rollback")
	check(not restored.import_state(Service.new().export_state()), "receipt rollback")
	for key in ["balance", "claims", "owned", "version"]:
		var broken := saved.duplicate(true)
		broken[key] = null
		check(not restored.import_state(broken), "invalid " + key)
	var bad := saved.duplicate(true)
	bad.balance = 77
	check(not restored.import_state(bad), "inconsistent balance")
	bad.owned = ["healing_flask_2"]
	bad.balance = 1
	check(not Service.new().import_state(bad), "impossible ownership")
	check(restored.export_state() == saved, "atomic rejection")
	saved.claims.clear()
	check(account.export_state() == restored.export_state(), "detached export")

func _panel() -> void:
	var account := Service.new()
	var panel = PanelScene.instantiate()
	panel.bind(account)
	root.add_child(panel)
	await process_frame
	await process_frame
	for tab in panel._tabs.get_children():
		tab.pressed.emit()
		await process_frame
		check(panel.get_combined_minimum_size().x <= 640 and panel.get_combined_minimum_size().y <= 360, "mobile fit " + tab.text)
	panel._tabs.get_child(0).pressed.emit()
	var buy: Button = panel._cards.healing_flask_1.action
	check(buy.disabled, "unfunded")
	account.grant_reward("run", "test", 125)
	check(not buy.disabled and panel._cards.healing_flask_2.action.disabled, "prerequisite lock")
	buy.pressed.emit()
	check(buy.disabled and buy.text == "Purchased" and account.balance() == 100, "panel purchase")
	check(not panel._cards.healing_flask_2.action.disabled, "live unlock")
	panel.free()

func _campaign() -> void:
	var account := Service.new()
	var world = preload("res://world/run.gd").new(601)
	var hooks = preload("res://progression/run_hooks.gd").new(account, world, "profile-run-1")
	world.enter()
	var elites := 0
	while not world.finished:
		var kind: String = world.room().encounter_type
		var before := account.balance()
		check(world.resolve(world.current), "resolve encounter")
		if kind == "elite":
			elites += 1
		elif kind != "boss":
			check(account.balance() == before, "no ordinary room income")
		if not world.finished:
			var next: int = world.routes()[0]
			for route in world.routes():
				if world.graph[route].room.encounter_type == "elite":
					next = route
			check(world.travel(next), "travel")
	check(account.balance() == 109 + 4 * elites, "campaign signals pay once")
	var final_balance := account.balance()
	hooks = preload("res://progression/run_hooks.gd").new(account, world, "profile-run-1")
	check(hooks != null and account.balance() == final_balance, "finished checkpoint replay")
