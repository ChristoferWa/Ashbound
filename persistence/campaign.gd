extends "res://world/campaign.gd"

const Service = preload("save_service.gd")
const Archivist = preload("res://ui/archivist.gd")
const Ledger = preload("res://statistics/ledger.gd")
@export var save_directory := "user://ashbound"
signal return_requested
var external_save: Service
const RunFlask = preload("res://progression/run_flask.gd")
var saves: Service
var archive := Archivist.new()
var character := preload("res://characters/runtime.gd").new()
var playing := false
const Ability = preload("res://abilities/controller.gd")
var ability := Ability.new()

var elapsed_fraction := 0.0
var reward_for: Callable
var boss_reward_for: Callable
var progression_service
var relic_service
var _last_transaction := []


func use_ability() -> bool:
	return ability.activate(self, saves.reserve_ability)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == KEY_Q and event.pressed and not event.echo:
		use_ability()
		return
	super._input(event)


func _ready() -> void:
	chamber = preload("res://exploration/chamber.gd").new()
	chamber.mount(self)
	super._ready()
	preload("res://abilities/effects.gd").new().mount(self)
	saves = external_save
	if not saves:
		saves = Service.new(save_directory)
		saves.progression = progression_service
		saves.relics = relic_service
		add_child(saves)
	archive.service = saves
	add_child(archive)
	archive.abandoned.connect(_stop)
	archive.new_run.connect(_new_run)
	archive.continue_run.connect(_continue)
	archive.dismissed.connect(_dismiss)
	saves.warning.connect(_warn)
	if not external_save:
		saves.load_profile()
	get_tree().process_frame.connect(_check_transaction)
	var button := Button.new()
	button.text = "Archivist"
	button.custom_minimum_size.y = 44
	$Mobile/Menu.add_child(button)
	button.pressed.connect(_open)
	if not external_save:
		_open()


func _warn(message: String) -> void:
	archive.notice = message
	push_warning(message)


func _open() -> void:
	$Mobile.clear_input()
	$Mobile.set_process_input(false)
	get_tree().paused = true
	archive.in_run = playing and saves.has_checkpoint()
	archive.home()


func _dismiss() -> void:
	if playing:
		get_tree().paused = $Mobile.mode != $Mobile.Mode.PLAY
	archive.hide()
	$Mobile.set_process_input(true)


func _play() -> void:
	get_tree().paused = false
	playing = true
	elapsed_fraction = 0
	_last_transaction = _transaction()
	_dismiss()
	$Mobile._switch($Mobile.Mode.PLAY)


func _stop() -> void:
	playing = false
	if external_save:
		return_requested.emit()


func _new_run() -> void:
	if saves.has_checkpoint():
		return
	character.bind(saves.profile)
	if ability.locked:
		ability = Ability.new()
	if ability.selected == "" or ability.character != character.id():
		ability.select(character.id(), preload("res://abilities/catalog.gd").LOADOUTS[character.id()][0])
	ability.begin()
	super.reset_game()
	character.equip_start(gear)
	if relic_service and relic_service.has_method("begin_run"):
		if external_save:
			relic_service.sync_progression(progression)
			relic_service.begin_run(relic_service.selected,campaign.run_seed)
		else:
			relic_service.begin_run(campaign.run_seed)
	if external_save:
		field.run.flask = RunFlask.new(progression_service.get_run_modifiers())
		field.run.relic_service = relic_service
	if saves.begin_run(self):
		_play()
	else:
		_open()


func _continue() -> void:
	if external_save:
		# Designs bought after the checkpoint are undone together with their ore.
		var saved: Dictionary = progression.duplicate(true)
		saved["discoveries"] = saves.known_designs()
		set_progression(saved)
		relic_service.sync_progression(progression)
	if saves.restore_checkpoint(self, saves.checkpoint):
		character.bind(saves.profile)
		if external_save:
			field.run.relic_service = relic_service
		_play()
	else:
		# The release discards this scene. Alone, it must not stay half mounted.
		if not external_save:
			super.reset_game()
		_warn("Could not restore checkpoint. Save retained.")
		_open()


func reset_game() -> void:
	if not saves:
		super.reset_game()
	elif not playing:
		if external_save:
			return_requested.emit()
		else:
			_open()


func load_room() -> void:
	super.load_room()
	chamber.bind_room()

func spawn_drop(x: float) -> void:
	if not chamber.active:
		super.spawn_drop(x)

func _draw() -> void:
	super._draw()
	chamber.paint()

func _travel(destination: int) -> void:
	if chamber.active:
		return
	# Leaving before the cleared room is saved would lose what it paid.
	if playing and cleared() and saves.has_checkpoint() and not saves.checkpoint.cleared:
		_checkpoint()
		if not saves.checkpoint.get("cleared", false):
			return
	var old: int = campaign.current
	super._travel(destination)
	if old != campaign.current:
		_checkpoint()


# The save service calls these two inside its commits. Never credit elsewhere.
func _pay_room() -> void:
	if not external_save or hp <= 0 or not cleared() or saves.checkpoint.cleared:
		return
	var kind: String = campaign.room().encounter_type
	if not enemies.is_empty() and Encounters.TABLE.has(enemies[0].kind):
		Encounters.reward(progression_service,saves.checkpoint.run_id,campaign.room().room_id,enemies[0])
	elif kind == "boss":
		progression_service.on_boss_killed(saves.checkpoint.run_id,reward_depth())
		progression_service.on_biome_cleared(saves.checkpoint.run_id,reward_depth())
	elif kind == "elite":
		progression_service.on_elite_killed(saves.checkpoint.run_id,reward_depth())


func _pay_ending() -> void:
	_pay_room()
	if external_save and won:
		progression_service.on_run_completed(saves.checkpoint.run_id)


func _checkpoint() -> void:
	if saves.capture_checkpoint(self, _pay_room):
		_last_transaction = _transaction()
	else:
		_open()


func _transaction() -> Array:
	var wallet = field.run
	return [wallet.gold, wallet.materials.get("ore", 0), wallet.bag.size(), wallet.ward,
		wallet._serial, wallet._rested.size(), wallet.flask.charges, drops.size(),
		gear.current(0), gear.current(1), gear.carried()]


# The market and inventory transact while physics is paused.
func _check_transaction() -> void:
	if playing and not chamber.active and not archive.visible and cleared() and not won and hp > 0:
		if _last_transaction != _transaction():
			_checkpoint()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and playing and not chamber.active and not archive.visible:
		if cleared() and hp > 0 and not won and _last_transaction != _transaction():
			_checkpoint()


func _start_attack() -> void:
	super._start_attack()
	ability.modify_attack(self)
	if playing:
		Ledger.discover(saves.run_stats, gear.current(0), true)


func hurt_player(amount: int) -> void:
	var before := hp
	var perfect := parry > 0 and invulnerable <= 0
	super.hurt_player(ability.incoming(amount))
	if playing:
		saves.run_stats.damage_taken += maxi(0, before - hp)
		saves.run_stats.perfect_parries += int(perfect and parry == 0)


func _simulate(delta: float) -> void:
	if not playing:
		return
	var stats := saves.run_stats
	elapsed_fraction += delta * 1000
	stats.playtime_ms += int(elapsed_fraction)
	elapsed_fraction -= int(elapsed_fraction)
	var before: Array[int] = []
	for enemy in enemies:
		before.append(enemy.hp)
	ability.update(self, delta)
	super._simulate(delta)
	for i in enemies.size():
		var enemy: Dictionary = enemies[i]
		if i >= before.size() or enemy.has("summoner"):
			continue
		stats.damage_dealt += maxi(0, before[i] - maxi(0, enemy.hp))
		if before[i] > 0 and enemy.hp <= 0:
			var elite: bool = enemy.get("elite", false) or (i == 0 and campaign.room().encounter_type == "elite")
			Ledger.encounter(stats, enemy.kind, true, elite)
	if hp > 0 and cleared() and not saves.checkpoint.cleared and boss_reward_for.is_valid():
		var room_data := campaign.room()
		if room_data.encounter_type == "boss":
			var amount: int = boss_reward_for.call(room_data.room_id, reward_depth())
			saves.claim_reward(saves.checkpoint.run_id, "boss/" + room_data.room_id, amount)
	if hp <= 0 or won:
		var result := "victory" if won else "death"
		var award: int = reward_for.call(result, stats.duplicate(true)) if reward_for.is_valid() else 0
		playing = false
		chamber.banner.text = ""
		chamber.enter.hide()
		if not saves.settle(saves.checkpoint.run_id, result, award, _pay_ending):
			_open()
	elif cleared() and not saves.checkpoint.cleared:
		_checkpoint()
	if playing and not get_tree().paused and freeze <= 0:
		chamber.tick(delta)


const RelicAdapter = preload("res://relics/adapter.gd")
var relic_receipts := {}
var relic_arcs := {}

func _combat_room_id() -> String:
	return chamber.wave_id if chamber.active else campaign.room().room_id

func _relic_index() -> Dictionary:
	return RelicAdapter.index_room(_combat_room_id(),enemies)

func _relic_id(enemy: Dictionary) -> String:
	for i in enemies.size():
		if is_same(enemies[i],enemy):
			return _combat_room_id()+"/"+str(i)
	return ""

func relic_impact(enemy: Dictionary, damage: int) -> int:
	damage = character.impact(enemy, damage, hp)
	var hit := damage
	if external_save and relic_service.running():
		hit = _relic_hit(enemy, damage)
	if enemy.hp > hit and not aerial and not plunging:
		character.apply_status(enemy, combo, effects)
	return hit

func _relic_hit(enemy: Dictionary, damage: int) -> int:
	var id := _relic_id(enemy)
	var context := RelicAdapter.impact(_relic_index(),id,hp)
	var modified: Dictionary = relic_service.modify_attack({"damage":damage},context)
	var hit := roundi(modified.damage)
	context.damage = hit
	relic_receipts[id] = relic_service.commit_hit(context)
	context.lethal = enemy.hp <= hit
	relic_receipts[id].lethal = context.lethal
	return hit

func relic_arc(target: Dictionary, other: Dictionary) -> void:
	var id := _relic_id(target)
	if not relic_arcs.has(id) and other.hp > 0:
		relic_arcs[id] = _relic_id(other)

func relic_finish_hits() -> void:
	if not external_save or not relic_service.running():
		return
	var index := _relic_index()
	var events := []
	for id in relic_receipts:
		var receipt: Dictionary = relic_receipts[id]
		var context := RelicAdapter.connected(index,receipt,receipt.damage,relic_arcs.get(id,""))
		events.append_array(relic_service.on_hit(context))
		if receipt.lethal:
			hp += relic_service.on_kill({"source":"direct","hp":hp,"maximum":100})
	RelicAdapter.apply_secondary(index,events)
	relic_receipts.clear()
	relic_arcs.clear()

func relic_tick(delta: float) -> void:
	if external_save and relic_service.running():
		RelicAdapter.apply_secondary(_relic_index(),relic_service.tick(delta))

func relic_parry() -> void:
	cooldown = character.parry_cooldown(cooldown)
	if external_save:
		relic_service.on_parry({"perfect":true})

func relic_damage(amount: int, blocked: bool) -> int:
	amount = character.incoming(amount, hp, blocked)
	if external_save:
		return relic_service.on_damage({"hp":hp,"maximum":100,"damage":amount,"blocked":blocked})
	return amount

func relic_dodge(seconds: float) -> float:
	seconds = character.dodge_cooldown(seconds)
	return relic_service.dodge_cooldown(seconds) if external_save else seconds

func relic_enemy_speed(enemy: Dictionary) -> float:
	if external_save and enemy.brain.state == enemy.brain.State.APPROACH:
		return ability.speed_factor(enemy) * relic_service.speed_factor(_relic_id(enemy))
	return ability.speed_factor(enemy)
