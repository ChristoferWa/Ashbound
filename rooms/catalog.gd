extends RefCounted

const NAMES := ["The Fallen Citadel", "The Hollow Sewers", "The Ashen Woods", "The Forgotten Crypt",
	"The Frozen Bastion", "The Ember Depths", "The Forsaken Cathedral", "The Hollow Realm"]
const KEYS := ["fallen_citadel", "hollow_sewers", "ashen_woods", "forgotten_crypt",
	"frozen_bastion", "ember_depths", "forsaken_cathedral", "hollow_realm"]
const Expansion = preload("res://rooms/expansion.gd")
const KINDS := {"G": "hollow_guard", "A": "ash_archer", "S": "ash_stalker", "X": "executioner"}

# Each row fixes the room ID, encounter, ledges [left, top, length],
# enemy formation [archetype, x], and optional timed hazard centers.
const CITADEL := [
	["gatehouse", "combat", [[150,240,180],[490,232,140],[820,240,160]], [["G",310],["A",640],["G",870]], []],
	["ramparts", "combat", [[220,242,260],[300,182,110],[670,228,270]], [["A",350],["G",570],["A",890]], [530]],
	["breach", "combat", [[180,255,90],[360,236,120],[620,230,110],[820,252,95]], [["S",300],["G",480],["G",780]], [555]],
	["barracks", "combat", [[260,230,185],[670,230,185]], [["G",270],["G",455],["A",730],["G",945]], []],
	["bell_tower", "combat", [[370,238,350],[440,175,215],[500,118,90]], [["A",310],["S",550],["A",850]], [755]],
	["oath_hall", "elite", [[160,235,130],[810,235,130]], [["G",540],["A",715],["G",915]], [345,765]],
	["royal_vault", "treasure", [[345,245,420],[465,185,180]], [], []],
	["armory", "merchant", [[120,243,235],[755,243,235]], [], []],
	["iron_throne", "boss", [[150,238,140],[830,238,140],[875,178,65]], [["X",720],["G",915]], []],
]
const SEWERS := [
	["sluice", "combat", [[205,264,260],[575,253,340]], [["S",280],["S",625],["A",850]], [505]],
	["runoff", "combat", [[155,256,105],[355,244,190],[655,260,280]], [["A",340],["S",520],["S",705]], [305,605]],
	["spillway", "combat", [[240,265,580],[470,202,120]], [["G",375],["S",645],["A",945]], [410,725]],
	["cistern", "combat", [[170,239,210],[245,178,90],[710,246,260],[785,189,115]], [["S",325],["A",530],["G",750],["S",935]], [555]],
	["drains", "combat", [[180,250,130],[430,265,100],[670,250,125],[910,266,80]], [["G",315],["A",675],["S",875]], [365,600,860]],
	["floodgate", "elite", [[230,255,260],[610,255,260]], [["S",440],["G",705],["S",865]], [540]],
	["silt_cache", "treasure", [[310,263,500],[380,208,120],[615,208,120]], [], []],
	["ferry", "merchant", [[160,265,800]], [], []],
	["drowned_engine", "boss", [[205,252,190],[690,252,190]], [["X",665],["S",960]], [465,615]],
]
const WOODS := [
	["thorn_path", "combat", [[175,230,95],[375,251,115],[620,233,120],[865,244,85]], [["A",325],["S",610],["A",845]], [545]],
	["canopy", "combat", [[210,238,185],[250,179,120],[590,243,275],[640,185,170],[675,129,95]], [["S",315],["A",480],["A",790],["S",915]], []],
	["hollow_oak", "combat", [[295,246,450],[365,185,280],[455,126,105]], [["S",290],["S",520],["A",875]], [805]],
	["cinders", "combat", [[175,259,80],[365,230,125],[605,250,80],[775,235,165]], [["A",320],["G",500],["A",735],["S",925]], [305,720]],
	["root_maze", "combat", [[155,250,160],[205,190,75],[530,234,140],[780,255,185]], [["S",330],["G",620],["S",855]], [425,710]],
	["hunters_blind", "elite", [[195,238,145],[640,230,305],[725,173,140]], [["A",740],["S",390],["S",940]], [530]],
	["nest", "treasure", [[435,232,250],[510,165,100]], [], []],
	["charcoal_camp", "merchant", [[235,243,125],[710,257,220],[780,192,105]], [], []],
	["burnt_grove", "boss", [[175,230,105],[725,248,175],[755,180,90]], [["X",620],["A",930]], [365]],
]
const CRYPT := [
	["ossuary", "combat", [[175,240,140],[480,240,140],[785,240,140]], [["G",315],["S",475],["G",650],["A",925]], [390,710]],
	["wailing_steps", "combat", [[180,260,170],[410,240,265],[480,180,125],[780,260,170]], [["S",305],["A",610],["G",800],["S",970]], [735]],
	["reliquary", "combat", [[210,232,260],[260,168,160],[645,232,260],[695,168,160]], [["A",290],["G",455],["S",710],["A",920]], [560]],
	["catacombs", "combat", [[145,253,820],[245,195,120],[745,195,120]], [["G",325],["G",505],["S",685],["S",925]], [445,665]],
	["epitaph", "combat", [[220,233,95],[425,233,95],[630,233,95],[835,233,95]], [["A",310],["S",530],["G",735],["A",935]], [365,575,790]],
	["black_altar", "elite", [[360,240,390],[455,180,200]], [["G",555],["S",365],["A",815],["G",945]], [310,795]],
	["sepulchre", "treasure", [[205,245,175],[465,230,180],[740,245,175]], [], []],
	["candle_market", "merchant", [[190,238,240],[685,238,240],[745,175,120]], [], []],
	["last_judgment", "boss", [[160,245,145],[485,235,145],[810,245,145]], [["X",680],["G",390],["A",945]], [325,785]],
]
const TABLES := [CITADEL, SEWERS, WOODS, CRYPT]
const TRAPS := ["flame_jet", "steam_vent", "ember_bloom", "soul_fire", "ice_fall", "lava_vent", "pendulum", "void_rift"]

static func legacy(id: int) -> Array:
	return _decode(id, TABLES[id - 1])

static func biome(id: int) -> Array:
	assert(id >= 1 and id <= KEYS.size())
	var rows: Array = Expansion.EXTRAS[id - 1]
	if id <= TABLES.size():
		rows = TABLES[id - 1] + rows
	var rooms := _decode(id, rows)
	for room in rooms:
		room.biome_key = KEYS[id - 1]
		room.progression_depth = 1 + (id - 1) % 4
		room.features = {}
		match room.encounter_type:
			"secret":
				var ledge: Rect2 = room.platforms[0]
				for platform in room.platforms:
					if platform.position.y < ledge.position.y:
						ledge = platform
				room.features.secret_entrance = Vector2(ledge.get_center().x, ledge.position.y)
			"challenge":
				room.features.challenge = room.room_id
			"vertical":
				room.features.vertical = true
			"boss":
				room.features.boss = room.biome_key
				room.enemies.resize(1) # The original campaign ignores arena adds.
				room.hazards.clear()
	return rooms

static func _decode(id: int, rows: Array) -> Array:
	var result := []
	for row in rows:
		var room := {
			"biome_id": id, "room_id": row[0], "encounter_type": row[1],
			"width": 1120, "ground_y": 300, "platforms": [],
			"spawn_points": {"player": Vector2(65, 300), "interaction": Vector2(560, 300)},
			"enemies": [], "hazards": [], "exits": [Vector2(1070, 300)]
		}
		for ledge in row[2]:
			room.platforms.append(Rect2(ledge[0], ledge[1], ledge[2], 12))
		for unit in row[3]:
			var rank: String = row[1] if room.enemies.is_empty() else "normal"
			room.enemies.append({"archetype": KINDS[unit[0]], "position": Vector2(unit[1], 300),
				"rank": rank if rank in ["elite", "boss"] else "normal"})
		for x in row[4]:
			room.hazards.append({"type": TRAPS[id - 1], "bounds": Rect2(x - 15, 276, 30, 24),
				"period": 4.0, "active_seconds": 1.0})
		result.append(room)
	return result
