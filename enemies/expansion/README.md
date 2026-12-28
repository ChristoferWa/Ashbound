# Ashbound 0.6.0 enemy expansion

The campaign stays on its current room list. Run the separate preview from the repository root with Godot 4.5.1.

```sh
godot --headless --import
godot enemies/expansion/preview.tscn
godot --headless -s enemies/expansion/test_expansion.gd
```

The preview reuses the flat Citadel arena and real combat controller. N cycles through nine enemies and four traps. B toggles elite mode for regular enemies. R resets the selected fight. Use the usual movement, jump, dodge and shield controls.

## Stable IDs and encounter order

| Biome | Introductions, then suggested pair | Boss |
|---|---|---|
| 1 Fallen Citadel | 0 Hollow Guard, 1 Ash Archer, 2 Ash Stalker. Keep the existing rooms. | 3 Executioner, 220 HP, existing charge and half-health sweep |
| 2 Hollow Sewers | 4 Blight Rat (42 HP) closes for a venom bite. 5 Gutter Toad (38) spits a lingering toxic patch. Start them 260 px apart. | 6 Cistern Hydra, 230 HP |
| 3 Ashen Woods | 7 Cinder Wolf (55) rushes to a marked spot. 8 Coalwing (44) dives in an arc. Stagger their approaches by 1.5 s. | 9 Briar Stag, 245 HP |
| 4 Forgotten Crypt | 10 Oathless Knight (68) alternates cleave and thrust. 11 Bone Caller (48) raises two staggered spectral attacks. Put the necromancer behind the knight. | 12 Sepulchral King, 260 HP |

Use Registry.BIOMES for ordered pack IDs and bosses. Introduce each enemy alone. Replace a pair with one crowned elite after the player learns both moves. Elites reacquire after 0.22 s for a second fully telegraphed attack, then retreat for 1.05 s. HP and damage stay unchanged. Bosses fight alone. Keep 150 px of clear floor on each side of the player and avoid overlapping trap warnings with casts.

Ordinary hits progress from 9–10 to 12–13 to 13–15 against 100 player HP. A 30-damage greatsword opener takes two to three hits against regular enemies and eight to nine against bosses. The half-health mark changes the next pattern without interrupting an existing warning. No healing or extra health bars.

## Reading attacks

Colored brackets mark the locked floor span and gold fills toward impact. Player feet determine contact. An enemy crossing the player during a rush or leap causes no contact damage. Each footprint can hit once, including a blocked or dodged contact. The game's hurt_player handles invulnerability, shield reduction and parry. All enemy strikes have at least 0.62 s warning and 26 px clearance. Jump about 0.2 s before a short strike, dodge at impact, or leave the marker. At 180 px/s, 58 px from the middle of the widest patch takes about 0.39 s including acceleration. Walk out of persistent venom before landing.

* **Hydra** alternates a wide flood and pinpoint spit. At half health, three simultaneous poison islands alternate with flood. Stand about 53 px from the center in either safe gap.
* **Stag** alternates a vault and a ground rush. In phase two, Quake lands first and two flank eruptions follow 0.72 s later. Let the center flash pass and return before the flanks erupt.
* **King** seals two locations or raises a delayed spectral attack behind the marked player. Phase two sends three spectral strikes 92 px apart at 0.75 s intervals along the locked facing. Move against the procession or follow behind its first strike.

## Integration

Use the combat/game.gd host after load_room has completed. See preview.gd for a running example.

```gdscript
const Registry = preload("res://enemies/expansion/registry.gd")
const Trap = preload("res://hazards/trap.gd")

var traps: Array[Trap] = []

func add_encounter() -> void:
    Registry.spawn(self, 400, 4, true)
    traps.append(Trap.new("toxic_pool", 780, 1.5))
```

Registry.spawn appends both the dictionary and its matching visual. IDs 0–3 delegate to the host. Unknown IDs return an empty dictionary. Use the fourth argument only for new non-boss elites. Clear enemies and visuals together when replacing a pack. The inherited adapter already ticks brains and advances visuals. Do not feed expansion IDs to the legacy spawn or visual constructor. The inherited hit resolver still uses its general enemy knockback rules for IDs above 3.

Clear traps on room changes. Tick each trap once with trap.tick(self, delta) after the host simulation, skipping hit stop, room transitions, victory and death. Call trap.paint(self) during _draw after super._draw(). Positions are world pixels on GROUND. The optional third constructor argument delays the first warning in seconds.

| Trap key | Suggested biome | Warning / active / rest (s) | Damage | Response |
|---|---|---|---|---|
| spikes | 1 | 0.8 / 0.35 / 2.2 | 9 | Jump across the 64 px strip |
| toxic_pool | 2 | 1 / 1.6 / 2.5 | 8 | Leave the 92 px patch |
| falling_debris | 3 | 1.1 / 0.14 / 3 | 12 | Walk sideways out of the column, jumping alone is unsafe |
| timed_blades | 4 | 0.85 / 0.2 / 1.8 | 13 | Roll through or jump above 32 px |

## Art and verification

All new pixel stamps, blade, staff, animations and hazard effects are original GDScript drawings. Weapon poses rotate about pixel (2, 14) of the 5 × 18 stamp and mirror around the same hand. Death uses the existing Gothicvania Cemetery sequence by Luis Zuno under [CC0](../../assets/third_party/gothicvania-cemetery/LICENSE.txt). No new external assets.

The expansion test covers registry compatibility, both boss patterns, movement, locked targeting, damage windows, elite cadence, death, defenses, trap cycles and preview selection. Run tests/enemy_combat.gd, tests/enemy_visuals.gd and tests/player_visual.gd with the same headless script command for legacy coverage.
