# World enemies

Run `godot enemies/expansion_090/arena.tscn` with Godot 4.5.1. Use the arrows to change opponents, the name to replay, and the modifier button to cycle normal and six elites. This scene uses the campaign room loader at depth 12. It does not change the main scene or select a route for the player.

## Room generation

Preload `res://enemies/expansion_090/registry.gd` as Roster. Numeric and string biome keys are interchangeable. The order below is the numeric kind order.

|Biome|Kinds|Attacks|
|---|---|---|
|5 frozen_bastion|13–16|Guarded cleave, frost bolt, delayed echo, ground shock|
|6 ember_depths|17–20|Pounce, lingering cinders, marked fire pit, hammer blow|
|7 forsaken_cathedral|21–24|Timed frontal block, dive, two curse marks, paired strikes|
|8 hollow_realm|25–28|Phase cut, floating orb shooter, directional lance, staggered rupture|

```gdscript
var options = Roster.query("frozen_bastion", "skirmisher", "air")
var sockets = [
    {"position": Vector2(365, 300), "surface": "floor", "role": "guard"},
    {"position": Vector2(490, 180), "surface": "air"}
]
room_data.enemies = Roster.encounter(5, sockets, room_seed, progression_depth, elite_room)
```

Use empty strings as wildcards in query. Roles are guard, melee, heavy, ranged, caster and skirmisher. Inspect Roster.spec(kind, depth) for stats and supported surfaces. Supply reachable, separated feet positions in world coordinates. Floor snaps to GROUND. Ledge requires a platform top within two pixels. Air uses the supplied height within bounds. Unsupported combinations may yield fewer units. Install platforms before calling spawn_unit. It returns an empty dictionary on invalid placement.

The world team supplies biome routing, art and hazards for 5–8. The 0.8 generator still creates the original four biomes. Use explicit expansion descriptors in ordinary rooms. Keep boss rooms separate and dispatch 40–47 through the boss team's loader before legacy biome indexing. Use kinds.gd is_boss for classification, including legacy bosses. Its ordinary predicate covers only 13–28. SPECIES indexes stable ledger IDs through 28. Register future boss slugs separately without shifting these indices.

For checkpoint replay regenerate the same ordered sockets, seed, depth and elite flag from the saved route. Keep unit order stable because reward claims use room and enemy index. The campaign consumes kind or archetype, position, surface, depth, rank and a single modifier string. Entry replay restarts the encounter. Leave death claims to campaign.dead and field.slain, and bestiary events to the existing ledger. Never pay out from animation or AI callbacks. Enemy y is feet height, with GROUND as legacy fallback. Keep enemies and visuals in matching order.

## Pressure and counterplay

A private generator picks up to two enemies before depth 8 and three thereafter, with at most one ranged or caster unit and one elite. At depth 24 scaling caps at +12% approach speed, +2 attack damage and 8% shorter recovery. Health and loot tables are unchanged. Dodge the fixed marks or cross behind directional attacks. Repositioning itself causes no contact damage.

Armored reduces direct weapon damage and resists repeated stagger. Swift closes faster. Empowered adds three damage. Regenerating heals four after uninterrupted intervals, capped at twelve. Volatile marks a delayed blast at the attack origin. Relentless adds one telegraphed follow-up with longer recovery, or extends the Penitent's existing second strike. Each has a named colored indicator.

## Artwork and verification

The bundled [LuizMelo packs](../../assets/third_party/luizmelo/README.md) and [GothicVania Cemetery by Luis Zuno](../../assets/third_party/gothicvania-cemetery/README.md) are [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). See also the [bundled license](../../assets/third_party/gothicvania-cemetery/LICENSE.txt). Original articulated pixel art and accessories live in sprites.gd. No external downloads are needed.

```sh
godot --headless --import
godot --headless -s enemies/expansion_090/test_roster.gd
godot --headless -s enemies/expansion_090/test_integration.gd
```
