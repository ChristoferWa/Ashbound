extends SceneTree

const Service = preload("service.gd")
const Adapter = preload("adapter.gd")
const RelicPanel = preload("res://ui/relic_panel.gd")
const Effects = preload("res://items/effects.gd")
const Equipment = preload("res://items/equipment.gd")
const Loot = preload("res://items/loot.gd")
const Flask = preload("res://consumables/flask.gd")
const BOTH := {"relic_slot_1": true, "relic_slot_2": true}
const DIRECT := {"source": "direct", "target": "r/0", "hp": 25, "damage": 40, "alive": true,
	"elite": true, "melee": true, "burning": true, "poisoned": true, "nearby": "r/1",
	"distance": 100, "arc": "r/1"}
var wallet := 2000
var checks := 0
var failed := 0
var service := Service.new()
var gear := Equipment.new()
var enemies := [{"kind": 4, "hp": 100, "x": 0}, {"kind": 5, "hp": 30, "x": 75}]
var hp := 25
var drops := 0

func spawn_drop(_x: float) -> void:
	drops += 1

func pay(cost: int) -> bool:
	if wallet < cost:
		return false
	wallet -= cost
	return true

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func start(ids: Array) -> void:
	service.end_run()
	check(service.begin_run(ids, 701), str(ids))

func damage(c := DIRECT) -> float:
	return service.modify_attack({"damage": 100}, c).damage

func profile() -> void:
	check(service.capacity() == 0 and not service.begin_run(["ember_heart"], 1), "fresh")
	check(service.begin_run([], 1), "no slots needed")
	service.end_run()
	service.sync_progression({"relic_slot_2": true})
	check(service.capacity() == 0, "missing prerequisite")
	service.sync_progression(BOTH)
	check(not service.valid_loadout(["ember_heart"]), "locked")
	check(not service.unlock("fake", pay), "unknown")
	check(not service.unlock("iron_oath", func(_n): return false), "no funds")
	for id in Service.DATA:
		var before := wallet
		check(service.unlock(id, pay) and not service.unlock(id, pay), "one purchase " + id)
		check(wallet == before - Service.DATA[id].cost, "price")
	service.sync_progression({"relic_slot_1": true})
	check(not service.valid_loadout(["iron_oath", "glass_crown"]), "one slot")
	service.sync_progression(BOTH)
	check(not service.valid_loadout(["iron_oath", "iron_oath"]), "duplicate")
	check(not service.valid_loadout(Service.DATA.keys().slice(0, 3)), "hard cap")
	check(not service.import_state({"version": 1, "owned": [7]}), "bad profile")
	var future := Service.new()
	check(future.import_state({"version": 1, "owned": ["no"]}), "retired relic kept")
	check(not future.owns("no") and future.inactive() == ["no"] and not future.unlock("no", pay), "retired relic inactive")
	check(future.export_state().owned == ["no"], "retired relic round trip")
	var ids := ["iron_oath"]
	start(ids)
	ids.clear()
	service.loadout().clear()
	check(not service.begin_run([], 9) and not service.sync_progression({}), "lock")
	check(not service.restore(service.checkpoint()) and not service.import_state({}), "no live imports")
	check(service.loadout() == ["iron_oath"], "immutable")

func attacks() -> void:
	start(["ember_heart", "iron_oath"])
	var c := DIRECT.duplicate()
	c.burning = false
	check(damage(c) == 100, "cold")
	service.on_parry({"perfect": false})
	check(is_equal_approx(damage(), 110), "fire")
	service.on_parry({"perfect": true})
	check(damage() == 125 and damage() == 125, "cap and no charge lost to preview")
	service.tick(4)
	check(is_equal_approx(damage(), 110), "expiration")
	service.on_parry({"perfect": true})
	var first := service.commit_hit(c)
	check(damage(c) == 100, "spent before next target")
	service.on_parry({"perfect": true})
	service.on_hit(first)
	check(is_equal_approx(damage(c), 118), "deferred effects preserve new charge")
	start(["blood_pact", "glass_crown"])
	check(damage() == 125 and service.on_damage({"hp": 30, "damage": 10}) == 14, "risks stack")
	c.hp = 31
	check(is_equal_approx(damage(c), 112) and service.on_damage({"hp": 31, "damage": 10}) == 12, "threshold")
	start(["hunters_mark", "frost_sigil"])
	service.on_hit(c)
	check(is_equal_approx(damage(), 112) and service.speed_factor("r/0") == 0.8, "focus and slow")
	service.tick(1.5)
	c.target = "r/2"
	service.on_hit(c)
	check(service.speed_factor(c.target) == 1 and damage() == 100, "retarget and cooldown")
	service.tick(3.5)
	check(damage(c) == 100, "focus expired")
	c.boss = true
	service.on_hit(c)
	check(service.speed_factor(c.target) == 1, "boss")
	c.boss = false
	c.damage = 24
	service.on_hit(c)
	check(service.speed_factor(c.target) == 1, "light hit")
	service.on_hit(DIRECT)
	check(service.speed_factor("r/0") == 0.8, "slow ready")

func defense() -> void:
	start(["phantom_feather", "guardian_stone"])
	check(is_equal_approx(service.dodge_cooldown(0.7), 0.644), "dodge")
	var guard := {"hp": 40, "damage": 8, "blocked": true}
	check(service.on_damage(guard) == 5 and service.on_damage(guard) == 8, "guard cooldown")
	service.tick(3)
	check(service.on_damage(guard) == 5, "guard ready")
	start(["last_ember", "crimson_chalice"])
	check(service.on_damage({"hp": 1, "damage": 5}) == 0, "survival")
	var flask := Flask.new()
	check(flask.begin(25, 100), "flask")
	check(service.on_kill({"source": "direct", "hp": 50}) == 0, "healing gate")
	for i in 3:
		check(service.on_kill(DIRECT) == 4 and service.on_kill(DIRECT) == 0, "heal and cooldown")
		service.tick(12)
	check(service.on_kill(DIRECT) == 0 and service.on_damage({"hp": 1, "damage": 5}) == 5, "charges")
	check(flask.advance(1, 29, 100) == 59 and flask.charges == 1, "independent flask")
	var saved := service.checkpoint()
	service.end_run()
	check(service.restore(JSON.parse_string(JSON.stringify(saved))), "charge restore")
	check(service.on_kill(DIRECT) == 0 and service.on_damage({"hp": 1, "damage": 5}) == 5, "no refunds")
	start(["last_ember"])
	check(service.on_damage({"hp": 20, "damage": 25}) == 19, "fresh run")

func rewards() -> void:
	start(["wanderers_charm", "ash_collector"])
	check(service.gold_bonus("shards", 100) == 0 and service.gold_bonus("bonus", 10) == 0, "no shards")
	check(service.gold_bonus("currency", 9) == 0 and service.gold_bonus("currency", 11) == 2, "carry")
	for id in ["a", "b", "c"]:
		check(service.chest_bonus(id) == 3 and service.chest_bonus(id) == 0, "one chest")
	check(service.chest_bonus("d") == 0, "chest limit")

func affixes() -> void:
	var blade = Loot.catalog[0].duplicate(true)
	blade.affixes.assign(["fire", "poison", "riposte", "lightning", "fury"])
	gear.equip(blade)
	var effects := Effects.new()
	effects.on_parry(self)
	var stats := gear.stats(hp, effects.riposte)
	var by_id := Adapter.index_room("r", enemies)
	start(["ember_heart", "iron_oath"])
	service.on_parry({"perfect": true})
	var c := Adapter.impact(by_id, "r/0", hp)
	check(is_equal_approx(service.modify_attack(stats, c).damage, blade.stat("damage") * 1.2 * 1.18), "riposte")
	effects.on_hit(self, enemies[0])
	check(enemies[1].hp == 26 and enemies[0].statuses.has("poison"), "affix chain")
	c = Adapter.impact(by_id, "r/0", hp)
	check(is_equal_approx(service.modify_attack(stats, c).damage, stats.damage * 1.25), "burn cap")
	check(is_equal_approx(stats.speed, blade.stat("speed") * 1.15), "fury unchanged")
	start(["venom_fang", "thunder_rune"])
	c = Adapter.connected(by_id, c, 30, "r/1")
	var extra := service.on_hit(c)
	check(extra.size() == 1 and service.on_hit(c).is_empty(), "thunder cooldown")
	Adapter.apply_secondary(by_id, extra)
	check(enemies[1].hp == 21 and not enemies[1].has("statuses"), "no inherited affixes")
	Adapter.apply_secondary(by_id, service.tick(3))
	check(enemies[1].hp == 15 and service.on_hit(c).size() == 1, "poison ticks and thunder ready")
	check(service.tick(2).is_empty(), "no poison refresh")
	service.on_hit(c)
	enemies[1].hp = 2
	Adapter.apply_secondary(by_id, service.tick(5))
	check(enemies[1].hp == 1 and drops == 0 and not enemies[1].has("rewarded"), "nonlethal")
	effects.tick_status_effects(self, 5)
	check(enemies[0].hp == 84 and enemies[1].hp == 1, "original ticks")

func replay() -> void:
	start(["echo_blade", "venom_fang"])
	service.on_hit(DIRECT)
	service.tick(0.35)
	var copy := Service.new()
	check(copy.import_state(JSON.parse_string(JSON.stringify(service.export_state()))), "ownership JSON")
	var data: Dictionary = JSON.parse_string(JSON.stringify(service.checkpoint()))
	check(not copy.restore(data), "checkpoint cannot unlock slots")
	copy.sync_progression(BOTH)
	var broken := data.duplicate(true)
	broken.run.timers.echo = -1
	check(not copy.restore(broken) and copy.restore(data), "checkpoint validation")
	var procs := 0
	for i in 200:
		check(service.tick(0.5) == copy.tick(0.5), "timer replay")
		var hits := service.on_hit(DIRECT)
		check(hits == copy.on_hit(DIRECT), "rng replay")
		if hits.size():
			procs += 1
			check(hits[0].damage == 6 and service.on_hit(DIRECT).is_empty(), "echo cap")
	check(procs > 0 and procs <= 50, "bounded echo")

func pairs() -> void:
	var ids := Service.DATA.keys()
	var secondary := DIRECT.duplicate()
	secondary.secondary = true
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			start([ids[i], ids[j]])
			var healing := 0
			var saves := 0
			for turn in 12:
				service.on_parry({"perfect": true})
				check(service.on_hit(secondary).is_empty() and service.on_kill(secondary) == 0 and damage(secondary) == 100, "no recursion")
				check(damage() <= 125, "pair cap")
				if service.on_damage({"hp": 1, "damage": 500, "blocked": true}) == 0:
					saves += 1
				healing += service.on_kill(DIRECT)
				service.tick(13)
			check(healing <= 12 and saves <= 1, "finite pair")

func panel() -> void:
	service.end_run()
	var ui := RelicPanel.new()
	root.add_child(ui)
	var fresh := Service.new()
	ui.open(fresh, pay)
	ui._change()
	check(fresh.owns("ember_heart") and ui._action.disabled and ui._draft.is_empty(), "purchase with zero slots")
	ui.open(service, pay, ["fire"])
	ui._change()
	check("Active synergies  ·  Fire" in ui._links.text, "fire link")
	for id in Service.DATA:
		ui._select(id)
		await process_frame
		check(ui.size.x <= 640 and ui.size.y <= 360, "viewport " + id)
		check(ui._cells[id].size.x >= 44 and ui._cells[id].icon != null, "icon")
	ui._change()
	ui._select("blood_pact")
	check(ui._action.disabled, "slots full")
	start(["iron_oath"])
	ui.open(service, pay)
	check(ui._action.disabled and ui._accept.disabled, "panel locked")
	ui.free()

func run() -> void:
	profile()
	attacks()
	defense()
	rewards()
	affixes()
	replay()
	pairs()
	await panel()
	print("Relic checks: ", checks, ", failures: ", failed)
	quit(int(failed > 0))
