extends RefCounted

const MAJOR := [3, 6, 9, 12, 40, 41, 42, 43]
const MINI := [44, 45, 46, 47]
const ALL := MAJOR + MINI
const IDS := {
	40:"frostbound_king", 41:"molten_colossus", 42:"fallen_archbishop", 43:"hollow_sovereign",
	44:"ice_warden", 45:"cinder_beast", 46:"cathedral_guardian", 47:"rift_devourer",
}

static func is_boss(kind: int) -> bool:
	return kind in ALL

static func is_major(kind: int) -> bool:
	return kind in MAJOR

static func is_miniboss(kind: int) -> bool:
	return kind in MINI
