extends RefCounted

const EnemyKinds = preload("res://enemies/expansion_090/kinds.gd")

const Expansion = preload("res://enemies/expansion_090/registry.gd")
const Brain = preload("brain.gd")
const Visual = preload("res://visuals/expansion/creature.gd")
const Bosses = preload("res://bosses/expansion_090/registry.gd")
const Legacy = preload("res://visuals/enemy_visual.gd")
const Executioner = preload("res://visuals/boss_visual.gd")

const BIOMES := {
	1: {"name": "Fallen Citadel", "packs": [[0], [0, 1], [2, 0]], "boss": 3},
	2: {"name": "Hollow Sewers", "packs": [[4], [5], [4, 5]], "boss": 6},
	3: {"name": "Ashen Woods", "packs": [[7], [8], [7, 8]], "boss": 9},
	4: {"name": "Forgotten Crypt", "packs": [[10], [11], [10, 11]], "boss": 12},
}
const TYPES := {
	4: {"name": "Blight Rat", "hp": 42, "speed": 97, "range": 55, "moves": ["Fang"]},
	5: {"name": "Gutter Toad", "hp": 38, "speed": 54, "range": 235, "moves": ["Spit"]},
	6: {"name": "Cistern Hydra", "hp": 230, "speed": 65, "range": 220, "moves": ["Flood", "Spit"], "late": ["Delta", "Flood"]},
	7: {"name": "Cinder Wolf", "hp": 55, "speed": 138, "range": 125, "moves": ["Rush"]},
	8: {"name": "Coalwing", "hp": 44, "speed": 93, "range": 178, "moves": ["Dive"]},
	9: {"name": "Briar Stag", "hp": 245, "speed": 105, "range": 190, "moves": ["Vault", "Rush"], "late": ["Quake", "Vault", "Rush"]},
	10: {"name": "Oathless Knight", "hp": 68, "speed": 76, "range": 65, "moves": ["Cleave", "Thrust"]},
	11: {"name": "Bone Caller", "hp": 48, "speed": 58, "range": 245, "moves": ["Raise"]},
	12: {"name": "Sepulchral King", "hp": 260, "speed": 78, "range": 230, "moves": ["Seal", "Raise"], "late": ["Procession", "Seal"]},
}

# Call after load_room, when both parallel arrays are populated.
static func spawn(game, x: float, kind: int, elite := false) -> Dictionary:
	if EnemyKinds.ordinary(kind):
		var modifier: String = Expansion.MODIFIERS[kind % Expansion.MODIFIERS.size()] if elite else ""
		return Expansion.spawn(game, kind, Vector2(x, game.GROUND), "floor", 0, modifier)
	if Bosses.TABLE.has(kind):
		return Bosses.spawn(game,x,kind)
	if kind < 0 or (kind > 3 and not TYPES.has(kind)):
		return {}
	if kind <= 3:
		game.spawn(x, kind)
		game.visuals.append(Executioner.new() if kind == 3 else Legacy.new(kind))
		return game.enemies.back()
	var spec: Dictionary = TYPES[kind]
	var enemy := {
		"x": clampf(x, 30, game.WIDTH - 30), "kind": kind, "dir": -1.0,
		"hp": spec.hp, "max_hp": spec.hp, "hurt": 0.0, "timer": 0.0,
		"elite": elite and not spec.has("late"), "brain": Brain.new(spec),
	}
	game.enemies.append(enemy)
	game.visuals.append(Visual.new(kind))
	return enemy
