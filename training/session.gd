extends "res://inventory/run.gd"

signal return_requested
signal session_reset
signal training_step(delta: float)
const Meter = preload("res://training/meter.gd")
const Drill = preload("res://training/drill.gd")
const Dummy = preload("res://training/dummy.gd")
const MODES := ["standard", "armored", "moving", "group", "sparring"]
var mode := "standard"
var meter := Meter.new()
var impact_modifier: Callable
var selection := {weapon="longsword", shield="shield", tier=3, heavy=true, blade="", guard=""}
var _leaving := false
var _direct := 0

func _ready() -> void:
	# Mount only a local equipment inspector. Skip campaign startup.
	inventory_ui.mount(self)
	# The chamber is exactly one screen, so it keeps its scale and never scrolls.
	camera.enter(self, Rect2(0, 0, 640, 360))
	$Mobile.register_action("interact", "TALK", Vector2(.5,.91),64)
	$Mobile.action_pressed.connect(_action)
	select_equipment(selection.weapon, selection.shield, selection.tier)
	$Display.mount(self)

func cleared() -> bool:
	return false

func spawn_drop(_x: float) -> void:
	pass

func reset_game() -> void:
	reset_session()

func configure_targets(type: String) -> bool:
	if type not in MODES:
		return false
	mode = type
	reset_session()
	return true

func build_kit(options: Dictionary) -> Array:
	var blade := Arsenal.by_id(Loot.catalog, options.weapon)
	var guard := Arsenal.by_id(Loot.catalog, options.shield)
	if not blade or not guard or blade.slot != Item.Slot.WEAPON or guard.slot != Item.Slot.SHIELD:
		return []
	if options.tier < 0 or options.tier > 4:
		return []
	var kit := []
	for base in [blade, guard]:
		var item := Loot.make_item(base, options.tier, options.heavy)
		var effect: String = options.blade if base == blade else options.guard
		if effect != "":
			if not Item.EFFECTS.has(effect):
				return []
			item.affixes.assign([effect])
		kit.append(item)
	return kit

func select_equipment(weapon_id: String, shield: String, tier: int, heavy := true, blade := "", guard := "") -> bool:
	var options := {weapon=weapon_id, shield=shield, tier=tier, heavy=heavy, blade=blade, guard=guard}
	var kit := build_kit(options)
	if kit.is_empty():
		return false
	selection = options
	gear = Pack.new()
	gear.changed.connect(_equipped)
	for item in kit:
		gear.equip(item)
	reset_session()
	return true

func reset_statistics() -> void:
	meter = Meter.new()

func reset_session() -> void:
	_clear_actions()
	$Mobile.clear_input()
	key_guard = false
	aerial = false
	hp = 100
	won = false
	facing = 1
	hero = Vector2(280, GROUND)
	velocity = Vector2.ZERO
	camera_x = 0
	jumps = 0
	cooldown = 0
	freeze = 0
	invulnerable = 0
	dodge_time = 0
	shake = 0
	effects = Effects.new()
	enemies.clear()
	visuals.clear()
	particles.clear()
	arrows.clear()
	drops.clear()
	$CombatEffects.flashes.clear()
	reset_statistics()
	var positions := [319, 353, 387] if mode == "group" else [343]
	for x in positions:
		enemies.append({x=float(x), hp=500, max_hp=500, hurt=0.0, timer=0.0,
			kind=4, dir=-1, brain=Drill.new(mode,x), respawn=0.0})
		visuals.append(Dummy.new())
	player_visual.sync_from_game(self)
	session_reset.emit()
	queue_redraw()

func _action(id: String) -> void:
	if id == "interact":
		if hero.x <= 115:
			return_to_sanctuary()
		else:
			$Display.setup()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_T: $Display.setup()
			KEY_R: reset_session()
			KEY_H: return_to_sanctuary()
			KEY_C: reset_statistics()
			_: super._input(event)
	else:
		super._input(event)

func return_to_sanctuary() -> void:
	if _leaving:
		return
	_leaving = true
	$Mobile.clear_input()
	get_tree().paused = false
	if return_requested.get_connections().is_empty():
		get_tree().change_scene_to_file.call_deferred("res://release/router.tscn")
	else:
		return_requested.emit()

# Existing inventory and hit resolvers call these extension points.
func relic_parry() -> void:
	meter.parries += 1

func relic_impact(target: Dictionary, amount: int) -> int:
	var result := {damage=amount, critical=false}
	if impact_modifier.is_valid():
		result = impact_modifier.call(target, amount)
	var damage := maxi(0, int(result.damage))
	if target.brain.mode == "armored":
		damage = roundi(damage * .65)
	_direct += damage
	meter.record(damage,true,result.get("critical",false))
	return damage

func _simulate(delta: float) -> void:
	meter.advance(delta)
	if hp <= 0:
		_recover()
	var before := 0
	for target in enemies:
		if target.hp <= 0:
			target.respawn -= delta
			if target.respawn <= 0:
				target.hp = target.max_hp
				target.erase("statuses")
				target.erase("rewarded")
				target.hurt = 0
				target.brain = Drill.new(mode,target.brain.origin)
		before += int(target.hp)
	_direct = 0
	super._simulate(delta)
	hero.x = clampf(hero.x, 32, 606)
	# Count actual status ticks and chain lightning without duplicating direct hits.
	for target in enemies:
		before -= int(target.hp)
		if target.hp <= 0 and target.respawn <= 0:
			target.respawn = .65
	meter.record(before - _direct, false)
	if hp <= 0:
		_recover()
	elif freeze <= 0:
		training_step.emit(delta)

func _recover() -> void:
	hp = 100
	invulnerable = 1.0
	cooldown = 0
	_clear_actions()
