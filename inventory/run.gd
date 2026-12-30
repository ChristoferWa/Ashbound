extends "res://combat/game.gd"

const Pack = preload("res://inventory/pack.gd")
const Effects = preload("res://items/effects.gd")
const PanelUI = preload("res://ui/equipment_inventory.gd")
var effects := Effects.new()
var _contacts: Array[Dictionary] = []
var inventory_ui := PanelUI.new()
var biome := 1
var _seeds := RandomNumberGenerator.new()


func _ready() -> void:
	_seeds.randomize()
	super._ready()
	inventory_ui.mount(self)


func reset_game() -> void:
	start_run(_seeds.randi())


func start_run(run_seed: int) -> void:
	super.reset_game()
	loot = Loot.new(run_seed, progression)
	if not has_method("_travel"):
		biome = 1
	effects = Effects.new()
	var pack := Pack.new()
	pack.changed.connect(_equipped)
	pack.equip(gear.current(Item.Slot.WEAPON))
	pack.equip(gear.current(Item.Slot.SHIELD))
	gear = pack


func _equipped(slot: Item.Slot, item: Item) -> void:
	effects.clear_buffs()
	if slot == Item.Slot.WEAPON:
		equipped = Weapons.NAMES.find(item.title)
		weapon = equipped
		rarity = item.rarity
		combo_window = 0
	else:
		shield_id = Arsenal.shield_sprite(item)


func reward_depth() -> int:
	return biome


func spawn_drop(x: float) -> void:
	var item := loot.roll(reward_depth())
	drops.append({"x": x, "weapon": maxi(0, Weapons.NAMES.find(item.title)),
		"rarity": item.rarity, "item": item})


func _take(drop: Dictionary) -> bool:
	if pending_hit or absf(drop.x - hero.x) >= PICKUP_RANGE:
		return false
	for i in drops.size():
		if is_same(drops[i], drop):
			var item: Item = drop.get("item")
			if not item:
				item = Loot.catalog[drop.weapon].duplicate(true)
				item.rarity = drop.get("rarity", 0)
				drop.item = item
			if not (gear as Pack).collect(item):
				return false
			drops.remove_at(i)
			return true
	return false


func store_nearby() -> bool:
	for i in range(drops.size() - 1, -1, -1):
		if absf(drops[i].x - hero.x) < PICKUP_RANGE:
			return _take(drops[i])
	return false


func perform(action: String) -> void:
	if action == "loot" and hp > 0 and not won:
		store_nearby()
	else:
		var rolling := dodge_time > 0
		super.perform(action)
		if action == "dodge" and not rolling and dodge_time > 0:
			effects.build.dodge(gear.active_effects())


# Only the explicit Equip button in Mobile/Comparison invokes this callback.
func equip_drop(drop: Dictionary) -> void:
	if attack_time <= 0 and not plunging and _take(drop):
		(gear as Pack).equip_carried(drop.item)


func _start_attack() -> void:
	super._start_attack()
	var item := gear.current(Item.Slot.WEAPON)
	var stats := gear.stats(hp, effects.riposte, effects.build.speed_factor())
	# Normalize the opener to the resource card. Preserve the chain's relative
	# windup, recovery, damage and extra reach on subsequent swings.
	var opener: Vector4 = Weapons.CHAINS[equipped][0]
	var factor: float = item.stat("speed") / stats.speed / (item.speed * (opener.x + opener.y))
	move.x *= factor
	move.y *= factor
	move.w = roundf(move.w * stats.damage / item.stat("damage") * item.damage / opener.w)
	move.z += stats.reach - opener.z
	attack_duration = move.x + move.y
	attack_time = attack_duration
	combo_window = 0 if aerial else attack_duration + .36


func hurt_player(amount: int) -> void:
	var perfect := parry > 0 and invulnerable <= 0
	super.hurt_player(amount)
	if perfect and parry == 0:
		effects.on_parry(self)
		if has_method("relic_parry"):
			call("relic_parry")


# Record only genuine contacts. Parry pulses and delayed damage must not
# enter the direct-hit or relic pipeline during a swing.
func build_impact(enemy: Dictionary, damage: int, slam: bool) -> int:
	_contacts.append(enemy)
	return effects.build.impact(gear.active_effects(), enemy, damage, hp, slam)


func _simulate(delta: float) -> void:
	if freeze > 0 or hp <= 0 or won:
		super._simulate(delta)
		return
	if has_method("relic_tick"):
		call("relic_tick",delta)
	effects.tick_status_effects(self, delta)
	_contacts.clear()
	var hall := room
	var old_x := hero.x
	var blocking := guarding and dodge_time <= 0
	super._simulate(delta)
	if hall != room:
		return
	if blocking and guarding:
		var shield := gear.current(Item.Slot.SHIELD)
		hero.x = old_x + (hero.x - old_x) * (1.0 + shield.stat("mobility") / 100.0)
		hero.x = traversal.limit_x(Vector2(old_x, hero.y), hero.x)
	for i in _contacts.size():
		effects.on_hit(self, _contacts[i], true, i == 0)
	_contacts.clear()
	if has_method("relic_finish_hits"):
		call("relic_finish_hits")
