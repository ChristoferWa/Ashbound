# The Trial Chamber · 0.8.0

Open **The Ashen Refuge → Blacksmith or Gatekeeper → The Trial Chamber**. The Blacksmith is within talking distance at spawn. Use TALK or E. The chamber also runs directly with F6 on `training/chamber.tscn`.

![Group drill with a greatsword](group.png)
![Sparring telegraph](sparring.png)
![Temporary equipment and drill selection](setup.png)

## Route and lifetime

Two integration points are included.

1. `hub/refuge.gd` emits `training_requested` from the two conversation menus when a listener is connected. The practice row is added to a local copy. The standalone preview service and its purchase list stay separate.
2. `release/router.gd` connects the signal to deferred `open_training()`. That method accepts a refuge host only. It replaces the refuge with a fresh chamber and connects `return_requested` to deferred `show_refuge()` once. The existing save service is temporarily detached so the application pause notification cannot write a checkpoint while practicing. On return the router reattaches the same service before constructing the refuge. If the router exits mid-session, it frees the detached service.

No profile, checkpoint, relic service, account, ledger, reward listener, progression listener or campaign instance is passed to the chamber. The scene extends the inventory combat host below the campaign layer. It skips run startup, creates an isolated pack from duplicated item resources, disables drops and room clearing, and never attaches the campaign economy or statistics. A layout edit from the existing settings menu still belongs to the user's controls.

## Playing

- Use the existing movable joystick, jump, dodge, attack and guard buttons. On desktop use A/D or arrows, Space, K, J and L. Hold guard in the air and attack for the game's plunge.
- Open **Training setup** or approach the instructor and tap TRAIN. Desktop T opens setup. Select a target, weapon, shield, tier, style and effects. **Begin drill** applies the draft and resets practice. Cancel or Escape discards it. The gear menu opens the existing layout editor and session equipment inspector.
- **Clear stats** (C) clears only the meter. **Reset all** (R) restores the hero, targets, clocks and buffs while retaining the selected drill and equipment.
- Use **‹ Refuge** (H) or walk to the blue portal on the left and tap EXIT or press E. When launched directly without a router listener, leaving loads the normal release router.

## Session API

Call after the chamber is ready. Methods live on the root of `training/chamber.tscn`.

| Method | Behavior |
|---|---|
| `configure_targets(type)` | Accepts `standard`, `armored`, `moving`, `group` or `sparring`. Resets the session on success. |
| `select_equipment(weapon_id, shield, tier, heavy = true, blade = "", guard = "")` | Selects catalog visual IDs and a shared tier 0–4. Invalid IDs, slots, tiers or effects return false without changing the kit. |
| `reset_session()` | Resets HP, cooldowns, effects, damage samples, positions and targets. |
| `reset_statistics()` | Starts a fresh meter without interrupting combat. |
| `return_to_sanctuary()` | Emits the exit signal once. The router owns scene disposal. |

Example using the released catalog and effect IDs

```gdscript
chamber.configure_targets("group")
chamber.select_equipment("halberd", "heater", 3, true, "lightning", "riposte")
```

All twelve weapons and four shields can be tried without discovery. Auto uses the actual `Loot.make_item` rarity and style rules with a reproducible variant. A manual selection replaces that item's generated affixes with one existing `Item.EFFECTS` entry for isolated testing. Try fire and wildfire together on a group, or tempest with a perfect parry. Gear in setup shows base rolled stats. The local inventory inspector also displays active buffs.

## Combat and extensions

The regular `inventory/run.gd` attack normalization, `combat/game.gd` timing and guard logic, `combat/hits.gd` targeting and `items/effects.gd` secondary damage run in the chamber. The armored model takes 65% rounded direct damage. Status damage remains unchanged. Each target has 500 HP and respawns after 0.65 s. The moving target travels ±74 pixels. The sparring dummy telegraphs a 16-damage attack for 0.75 s and uses the real hurt, dodge, guard and perfect parry path. Defeat restores the player without discarding the meter.

The meter uses the last one and five seconds of unpaused simulation, including hit stop, divided by the full window. Direct hits count once per struck target, including overkill. Total damage and both DPS windows include secondary HP losses. Best hit and hit count measure direct strikes. Perfect parries come from the existing successful parry callback. The current base combat has no critical flag, so the counter displays a dash until a modifier is installed.

- Assign a session-owned `impact_modifier` callable accepting `(target: Dictionary, damage: int)` and returning `{damage = final_amount, critical = bool}` to exercise a future passive. It runs after weapon spacing and before practice armor. Do not pass permanent state or grant rewards from this callback.
- Connect a temporary ability controller to `training_step(delta)` for unfrozen simulation steps and `session_reset` to reset its cooldowns. Route an ability through the normal hit resolver, for example `chamber.Hits.resolve(chamber, reach, damage, false)` for a directional strike. The existing impact hook records its direct hits. The host's normal attack path handles on-hit affixes. A separate ability should explicitly define its own proc semantics. Dispose of ability state with the chamber.

## Validation

From the repository root using Godot 4.5.1

```sh
godot --headless --import
godot --headless -s training/test_chamber.gd
godot --headless -s hub/test_refuge.gd
godot --headless training/chamber.tscn --quit-after 120
godot -s training/capture.gd
```

The capture script needs a display and writes the three PNG previews here. The training suite creates a uniquely named test save directory, starts a real campaign there, compares profile, ledger, generation and checkpoint bytes across practice and application pause, and resumes the run. The separate release/test_departure.gd regression uses the default profile, so run that script with an isolated user data directory.

The room uses the repository's sanctuary masonry, sky, resident animation, [Pixor gateway](../assets/third_party/sanctuary/README.md), [armory](../assets/armory/LICENSE.md), [arsenal](../assets/arsenal/LICENSE.md) and [GothicVania hero](../assets/third_party/gothicvania-cemetery/LICENSE.txt). The practice dummies, weapon stand, torches and ember drawing are original. No new external assets are needed.
