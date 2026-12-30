extends RefCounted

# Stable save IDs. Index is the numeric kind. Never insert into this array.
const SPECIES := ["hollow_guard", "ash_archer", "ash_stalker", "executioner",
	"blight_rat", "gutter_toad", "cistern_hydra", "cinder_wolf", "coalwing",
	"briar_stag", "oathless_knight", "bone_caller", "sepulchral_king",
	"frost_knight", "ice_archer", "frozen_wraith", "glacier_golem",
	"ember_hound", "magma_crawler", "flame_cultist", "furnace_brute",
	"fallen_templar", "cathedral_gargoyle", "hollow_priest", "penitent",
	"void_stalker", "rift_eye", "hollow_sentinel", "abyssal_horror"]
const BIOMES := ["frozen_bastion", "ember_depths", "forsaken_cathedral", "hollow_realm"]
const BOSS_KINDS := [3, 6, 9, 12, 40, 41, 42, 43, 44, 45, 46, 47]


static func is_boss(kind: int) -> bool:
	return kind in BOSS_KINDS


static func ordinary(kind: int) -> bool:
	return kind >= 13 and kind <= 28


static func biome_id(value) -> int:
	if value is int:
		return value if value >= 5 and value <= 8 else -1
	var index := BIOMES.find(str(value))
	return index + 5 if index >= 0 else -1
