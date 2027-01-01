extends "res://enemies/combat_adapter.gd"

const Weapons = preload("res://combat/weapons.gd")
const Hits = preload("res://combat/hits.gd")
const BUFFER := .14
const Loot = preload("res://items/loot.gd")
const Equipment = preload("res://items/equipment.gd")
const Item = preload("res://items/item.gd")
const Arsenal = preload("res://arsenal/catalog.gd")
signal progression_changed(snapshot: Dictionary)
var progression := {}
var gear := Equipment.new()
var loot := Loot.new(0)
var equipped := 0
var shield_id := 0
const PICKUP_RANGE := 100.0
var move := Vector4.ZERO
var aerial := false
var plunging := false
var guarding := false
var queued := false
var key_guard := false

func set_progression(snapshot: Dictionary) -> void:
	progression = snapshot.duplicate(true)
	loot.set_progression(progression)
	progression_changed.emit(progression.duplicate(true))

func reset_game() -> void:
	equipped = 0
	gear = Equipment.new()
	loot = Loot.new(randi(), progression)
	gear.equip(Loot.catalog[0].duplicate(true))
	gear.equip(Loot.catalog[6].duplicate(true))
	super.reset_game()

func load_room() -> void:
	_clear_actions()
	super.load_room()

func _clear_actions() -> void:
	guarding = false
	parry = 0
	queued = false
	plunging = false
	pending_hit = false
	attack_time = 0
	combo_window = 0
	combo = 0

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == KEY_L:
		key_guard = event.pressed
	super._input(event)
	if not key_guard and not fingers.values().has("parry"):
		guarding = false

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		cancel_combat_input()

func cancel_combat_input() -> void:
	fingers.clear()
	key_guard = false
	guarding = false
	parry = 0
	queued = false

func _airborne() -> bool:
	return velocity.y != 0 or jumps > 0

func perform(action: String) -> void:
	if hp <= 0 or won:
		super.perform(action)
		return
	if action == "dodge":
		if cooldown <= 0 and not plunging and attack_time <= Weapons.ROLL_WINDOW[equipped]:
			_clear_actions()
			super.perform(action)
			if has_method("relic_dodge"):
				cooldown = call("relic_dodge",cooldown)
		return
	if (dodge_time > 0 and action != "loot") or plunging:
		return
	if action == "attack":
		if attack_time > 0:
			queued = attack_time <= BUFFER
		elif _airborne() and (guarding or Input.is_physical_key_pressed(KEY_S)):
			_clear_actions()
			plunging = true
			velocity.y = maxf(velocity.y, 430)
			attack_duration = .85
			attack_time = attack_duration
		else:
			_start_attack()
	elif action == "jump" and attack_time <= 0:
		super.perform(action)
	elif action == "parry" and attack_time <= 0 and cooldown <= 0 and not guarding:
		guarding = true
		parry = .13
		cooldown = Arsenal.recovery(gear.current(Item.Slot.SHIELD))
	elif action == "loot" and not pending_hit:
		for i in range(drops.size()-1,-1,-1):
			if absf(drops[i].x-hero.x) < PICKUP_RANGE:
				equip_drop(drops[i])
				break

func _start_attack() -> void:
	guarding = false
	parry = 0
	aerial = _airborne()
	var index := 0
	if not aerial and combo_window > 0:
		index = combo % Weapons.CHAINS[equipped].size()
	combo = index + 1
	move = Weapons.step(equipped, index, aerial)
	var item := gear.current(Item.Slot.WEAPON)
	if item:
		var rate: float = item.stat("speed") / item.speed
		move.x /= rate
		move.y /= rate
		move.w *= item.stat("damage") / item.damage
	attack_duration = move.x + move.y
	attack_time = attack_duration
	combo_window = 0 if aerial else attack_duration + .36
	pending_hit = true

func hurt_player(amount: int) -> void:
	if invulnerable > 0:
		return
	if guarding and parry <= 0:
		var shield := gear.current(Item.Slot.SHIELD)
		amount = ceili(amount * (1.0 - shield.stat("block") / 100.0)) if shield else amount
	if parry <= 0 and has_method("relic_damage"):
		amount = call("relic_damage",amount,guarding)
		if amount <= 0:
			return
	super.hurt_player(amount)

func _simulate(delta: float) -> void:
	if guarding and not key_guard and not fingers.values().has("parry"):
		guarding = false
	if freeze > 0 or hp <= 0 or won:
		super._simulate(delta)
		return
	# Own the hit frame. Suppress the base game's fixed 40% trigger.
	if pending_hit and attack_time - delta <= move.y:
		pending_hit = false
		strike()
	var waiting := pending_hit
	pending_hit = false
	var previous_room := room
	super._simulate(delta)
	if room != previous_room or hp <= 0 or won:
		return
	pending_hit = waiting
	if plunging and not _airborne():
		plunging = false
		attack_time = .38
		Hits.resolve(self, 96, 34, true)
	if queued and attack_time <= 0:
		queued = false
		_start_attack()

func strike() -> void:
	Hits.resolve(self, move.z, int(move.w), false, 78.0 if aerial else 58.0)

func spawn_drop(x: float) -> void:
	var item := loot.roll(1)
	var id := Weapons.NAMES.find(item.title)
	drops.append({"x": x, "weapon": maxi(0,id), "rarity": int(item.rarity), "item": item})

func equip_drop(drop: Dictionary) -> void:
	if not drops.has(drop) or absf(drop.x-hero.x) >= PICKUP_RANGE or pending_hit:
		return
	var item = drop.get("item")
	if item == null:
		item = Loot.catalog[drop.weapon].duplicate(true)
	gear.equip(item)
	if item.slot == Item.Slot.WEAPON:
		equipped = Weapons.NAMES.find(item.title)
		weapon = equipped
		rarity = item.rarity
		combo_window = 0
	else:
		shield_id = Arsenal.shield_sprite(item)
	drops.erase(drop)
