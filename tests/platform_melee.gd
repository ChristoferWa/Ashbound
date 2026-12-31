extends SceneTree

# Melee and abilities must use the height where an enemy is drawn. Everything runs
# through game._simulate, so traversal.move_enemy maintains floor_y as in a real run.
# Expected feet are read from raw state here, never from the helper under test.
# See docs/PLATFORM_MELEE_092.md.
const Arena = preload("res://enemies/expansion_090/arena.tscn")
const Registry = preload("res://enemies/expansion/registry.gd")
const Expansion = preload("res://enemies/expansion_090/registry.gd")
const Rooms = preload("res://rooms/catalog.gd")
const Hits = preload("res://combat/hits.gd")
const Ability = preload("res://abilities/controller.gd")
const DT := 1.0 / 60
const LEDGE := Rect2(300, 190, 300, 12)
const REACH := 85.0
var game
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


# A vertical room of the given biome with explicit ledges and no enemies.
func stage(biome: int, ledges: Array) -> void:
	var data: Dictionary = game.campaign.room().duplicate(true)
	data.biome_id = biome
	data.encounter_type = "vertical"
	data.features = {"vertical": true}
	data.platforms = ledges
	data.enemies = []
	data.hazards = []
	data.traversal = {"overrides": {}, "hazards": []}
	enter(data)


func enter(data: Dictionary) -> void:
	game.enemies.clear()
	game.visuals.clear()
	game.drops.clear()
	game.arrows.clear()
	game.dead.clear()
	game.hp = 100
	game.freeze = 0
	game._clear_actions()
	game.platforms.assign(data.platforms)
	game.traversal.configure(game, data)
	hero(Vector2(65, 300))


func hero(feet: Vector2, facing := 1) -> void:
	game.hero = feet
	game.velocity = Vector2.ZERO
	game.jumps = 0
	game.facing = facing
	game.aerial = false


func add(kind: int, at: Vector2) -> Dictionary:
	if Registry.EnemyKinds.ordinary(kind):
		return Expansion.spawn(game, kind, at, "floor" if at.y >= game.GROUND else ("ledge" if "ledge" in Expansion.ROSTER[kind][9] else "air"))
	return Registry.spawn(game, at.x, kind)


# One frame of the real loop with the hero held in place and unharmed.
func frame(feet: Vector2) -> void:
	var facing: int = game.facing
	hero(feet, facing)
	game.hp = 100
	game.invulnerable = 1
	game.freeze = 0
	game._simulate(DT)
	hero(feet, facing)


# Swing at a frozen moment. Restores the target, so one pose can be probed repeatedly.
func swing(enemy: Dictionary, from: Vector2, facing := 1, slam := false, aerial := false) -> bool:
	hero(from, facing)
	game.aerial = aerial
	var saved := enemy.duplicate()
	enemy.hp = enemy.max_hp
	Hits.resolve(game, REACH, 10, slam, 78.0 if aerial else 58.0)
	var landed: bool = enemy.hp < enemy.max_hp
	for key in ["hp", "x", "hurt"]:
		enemy[key] = saved[key]
	game.aerial = false
	return landed


func brain_hold(enemy: Dictionary) -> void:
	enemy.brain.state = enemy.brain.State.RECOVER
	enemy.brain.remaining = 1000.0


# The reported bug: the enemy follows the hero up and becomes untouchable.
func follows_player() -> void:
	for kind in range(13, 29):
		stage(5 + (kind - 13) / 4, [LEDGE])
		var enemy := add(kind, Vector2(420, 300))
		var stand := Vector2(470, 190)
		var ranged: bool = Expansion.spec(kind).role in ["ranged", "caster"]
		check(not swing(enemy, stand, -1), "%d on the ground is out of reach from the ledge" % kind)
		if ranged:
			# Casters hold their floor and attack upwards, so only a ledge spawn is elevated.
			if kind == 28:
				continue
			enemy = add(kind, Vector2(420, 190))
			frame(stand)
		else:
			for i in 400:
				frame(stand)
				if enemy.brain.travel_time <= 0 and enemy.y <= 190:
					break
		# Flyers hover above the ledge, or attack once within 45 px below it.
		var lowest := 235.0 if "air" in Expansion.ROSTER[kind][9] else 190.0
		check(enemy.y <= lowest and enemy.y >= 155, "%d reaches the ledge" % kind)
		brain_hold(enemy)
		enemy.x = 420.0
		frame(stand)
		check(swing(enemy, stand, -1), "%d is hit on the hero's own platform" % kind)
		check(not swing(enemy, Vector2(470, 300), -1), "%d is not hit through the platform from below" % kind)
		check(not swing(enemy, Vector2(470, 80), -1), "%d is not hit from far above" % kind)
		check(not swing(enemy, stand, 1), "%d behind the hero is not hit" % kind)
		check(not swing(enemy, Vector2(420 + REACH + 1, 190), -1), "%d beyond reach" % kind)
		check(swing(enemy, Vector2(420 + REACH, 190), -1), "%d at exact reach" % kind)


# The same bug through player input: button, windup, contact, damage.
func real_attack() -> void:
	stage(5, [LEDGE])
	var enemy := add(13, Vector2(420, 300))
	for i in 400:
		frame(Vector2(470, 190))
		if enemy.brain.travel_time <= 0 and enemy.y == 190:
			break
	brain_hold(enemy)
	enemy.x = 430.0
	hero(Vector2(470, 190), -1)
	game.perform("attack")
	var before: int = enemy.hp
	for i in 40:
		game.invulnerable = 1
		game._simulate(DT)
	check(enemy.hp < before, "attack button damages an enemy on the same platform")
	check(game.hero.y == 190 and enemy.y == 190, "both stay on the platform")


# Every frame of the climb and the drop: contact follows the drawn feet within
# the original limits, 35 up and 58 down.
func jump_and_fall() -> void:
	stage(5, [LEDGE])
	var enemy := add(13, Vector2(420, 300))
	var airborne := 0
	for goal in [190.0, 300.0]:
		for i in 400:
			frame(Vector2(470, goal))
			var y: float = enemy.y
			if y != 190 and y != 300:
				airborne += 1
			for from in [190.0, 300.0]:
				var expected: bool = y - from >= -35 and y - from <= 58
				check(swing(enemy, Vector2(enemy.x - 30, from)) == expected, "airborne at %.1f, hero at %.0f" % [y, from])
			check(swing(enemy, Vector2(enemy.x - 30, y - 78), 1, false, true), "aerial attack from 78 above")
			check(not swing(enemy, Vector2(enemy.x - 30, y - 79), 1, false, true), "aerial limit")
			if enemy.brain.travel_time <= 0 and y == goal:
				break
		check(enemy.y == goal, "arrives at %.0f" % goal)
	check(airborne > 20, "sampled frames in the air")


# Species 4-12 raise lift above their floor instead of writing y.
func lift() -> void:
	for kind in [8, 9]:
		stage(3, [Rect2(300, 226, 300, 12)])
		var enemy := add(kind, Vector2(420, 300))
		var peak := 0.0
		for i in 240:
			frame(Vector2(520, 300))
			var height: float = enemy.brain.lift
			peak = maxf(peak, height)
			var at := Vector2(enemy.x - 30, 226)
			var expected: bool = 300 - height - 226 <= 58
			check(swing(enemy, at) == expected, "%d lift %.1f seen from a ledge" % [kind, height])
			check(swing(enemy, Vector2(enemy.x - 30, 300)), "%d stays hittable from its own floor" % kind)
			check(swing(enemy, Vector2(enemy.x - 30, 300), 1, true), "%d ground slam" % kind)
		check(peak > 50, "%d hops" % kind)


# Guards, archers, stalkers, 0.6.0 species, elites, minibosses and bosses fight on the floor.
func ground() -> void:
	for kind in range(0, 13) + range(13, 29) + range(40, 48):
		stage(5, [LEDGE])
		var enemy := add(kind, Vector2(420, 300))
		brain_hold(enemy)
		frame(Vector2(65, 300))
		check(swing(enemy, Vector2(enemy.x - 30, 300)), "%d on the ground" % kind)
		check(swing(enemy, Vector2(enemy.x - 30, 300), 1, true), "%d ground slam" % kind)
		check(swing(enemy, Vector2(enemy.x - 30, 242)), "%d upper limit" % kind)
		check(not swing(enemy, Vector2(enemy.x - 30, 241)), "%d above the limit" % kind)
		check(not swing(enemy, Vector2(enemy.x - 30, 190)), "%d hero on a ledge above" % kind)
		check(not swing(enemy, Vector2(enemy.x - REACH - 1, 300)), "%d reach" % kind)
	for kind in [13, 17, 24]:
		stage(5, [LEDGE])
		var elite := Expansion.spawn(game, kind, Vector2(420, 190), "ledge", 0, "armored")
		frame(Vector2(470, 190))
		check(elite.elite and swing(elite, Vector2(470, 190), -1), "%d elite on a platform" % kind)
		check(not swing(elite, Vector2(470, 300), -1), "%d elite from below" % kind)


func abilities() -> void:
	stage(5, [LEDGE])
	var above := add(14, Vector2(420, 190))
	var below := add(14, Vector2(420, 300))
	brain_hold(above)
	brain_hold(below)
	frame(Vector2(350, 190))
	var ability := Ability.new()
	check(ability._point(above, game) == Vector2(420, 190), "ability target on a ledge")
	check(ability._point(below, game) == Vector2(420, 300), "ability target on the floor")
	for id in ["shield_bash", "fan_of_blades", "flame_wave"]:
		for target in [above, below]:
			ability = Ability.new()
			ability.selected = id
			ability.spec = Ability.Catalog.entry(id)
			ability.origin = Vector2(370, target.y)
			ability.age = Ability.FLIGHT
			for enemy in game.enemies:
				enemy.hp = 40
				enemy.erase("rewarded")
			if id == "shield_bash":
				ability._area(game)
			else:
				# Advance the front in steps as update() does.
				for i in 21:
					ability.age = minf(Ability.FLIGHT, i * DT)
					ability._sweep(game)
			var other := below if is_same(target, above) else above
			check(target.hp < 40 and other.hp == 40, "%s hits only its own floor" % id)
			check(not ability.hits.is_empty() and ability.hits[0].point.y == target.y, "%s effect height" % id)


# Enemy damage zones and bolts already start at the drawn height.
func enemy_attacks() -> void:
	stage(5, [LEDGE])
	var enemy := add(13, Vector2(420, 190))
	frame(Vector2(465, 190))
	check(enemy.brain.state == enemy.brain.State.WINDUP and enemy.brain.zones[0].floor_y == 190, "melee zone height")
	for height in [300.0, 190.0]:
		var zone = enemy.brain.zones[0]
		game.hp = 100
		game.invulnerable = 0
		hero(Vector2(zone.center, height))
		zone.tick(game, zone.warning + DT - zone.age)
		check((game.hp < 100) == (height == 190), "enemy strike with the hero at %.0f" % height)
	stage(5, [LEDGE])
	enemy = add(14, Vector2(420, 190))
	frame(Vector2(560, 190))
	check(enemy.brain.zones[0].start == Vector2(420, 167), "bolt muzzle")


# The same swings with the camera at another zoom and position.
func camera() -> void:
	stage(5, [LEDGE])
	var enemy := add(14, Vector2(420, 190))
	brain_hold(enemy)
	frame(Vector2(470, 190))
	var saved_zoom: float = game.camera.zoom
	var saved_position: Vector2 = game.camera.position
	var ability := Ability.new()
	for zoom in [0.5, 11.0 / 12.0, 1.0, 2.0]:
		for view in [Vector2.ZERO, Vector2(400, -200), Vector2(-90, 77)]:
			game.camera.zoom = zoom
			game.camera.position = view
			game.position = -view * zoom
			game.scale = Vector2.ONE * zoom
			var label := "zoom %.2f view %s" % [zoom, view]
			check(swing(enemy, Vector2(470, 190), -1), label + " same platform")
			check(not swing(enemy, Vector2(470, 300), -1), label + " below")
			check(swing(enemy, Vector2(420 + REACH, 190), -1), label + " reach")
			check(not swing(enemy, Vector2(421 + REACH, 190), -1), label + " beyond reach")
			check(ability._point(enemy, game) == Vector2(420, 190), label + " ability")
	game.camera.zoom = saved_zoom
	game.camera.position = saved_position
	game.camera.track(game, DT)


# Every ledge of every room: hittable there, and only from connected heights.
func rooms() -> void:
	var seen := 0
	for biome in range(1, 9):
		for room in Rooms.biome(biome):
			var data: Dictionary = room.duplicate(true)
			data.enemies = []
			data.hazards = []
			enter(data)
			if data.platforms.is_empty():
				continue
			seen += 1
			for ledge in data.platforms:
				game.enemies.clear()
				game.visuals.clear()
				var mid: float = roundf(ledge.get_center().x)
				var enemy := add(14, Vector2(mid, ledge.position.y))
				if enemy.is_empty():
					check(false, "%s spawn" % data.room_id)
					continue
				brain_hold(enemy)
				frame(Vector2(65, 300))
				var y: float = enemy.y
				check(y == ledge.position.y, "%s keeps its ledge" % data.room_id)
				check(swing(enemy, Vector2(mid - 25, y)), "%s ledge %.0f" % [data.room_id, y])
				for other in data.platforms:
					var from: float = other.position.y
					check(swing(enemy, Vector2(mid - 25, from)) == (y - from >= -35 and y - from <= 58),
						"%s from %.0f to %.0f" % [data.room_id, from, y])
				check(swing(enemy, Vector2(mid - 25, 300)) == (y >= 265), "%s from the ground to %.0f" % [data.room_id, y])
	check(seen >= 60, "room coverage %d" % seen)


func run() -> void:
	game = Arena.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	for part in [follows_player, real_attack, jump_and_fall, lift, ground, abilities, enemy_attacks, camera, rooms]:
		var before := failures
		part.call()
		print("%-16s %d failures" % [part.get_method(), failures - before])
	print("Platform melee checks: %d, failures: %d" % [checks, failures])
	quit(int(failures > 0))
