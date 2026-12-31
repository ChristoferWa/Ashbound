# Ashbound 0.7.0 permanent progression

## Account and save contract

Create one `preload("res://progression/service.gd").new()` per account. Share
that instance across the hub and every run. Only the account persistence
owner reads or writes durable storage. This module has no file access,
autoload or run gold/material conversion.

- Restore the latest **account** snapshot with `import_state(data)` before
  binding gameplay. Check its boolean result. On failure retain the original
  data and stop the load. A fresh account needs no import.
- Subscribe to `changed` after loading. Commit `export_state()` atomically
  with the active run ID and checkpoint before acknowledging purchases,
  leaving the hub or advancing past a reward. Retry failed saves. Every
  successful transaction emits after its state is complete.
- Assign a unique nonblank string ID to each genuine new run. Persist it
  before play and reuse it across checkpoints and app restarts. A seed
  can repeat and cannot serve as the ID. Reserve `@profile` for account rewards.
- Restore run checkpoints separately. Never replace the account with an
  older embedded snapshot. Live imports reject lost receipts, changed
  amounts or missing purchases. A cold start requires the latest durable
  account from the save owner. No in-memory service can detect a rolled-back
  file on a fresh process.
- Schema 2 stores `version`, `balance`, `owned` (ID array), `prices` (ID →
  price paid), `adjustment`, `claims` (run ID → event ID → integer award) and
  `relic_spending`. Keep all receipts. Import verifies the balance against
  those recorded amounts, never against today's catalog. Prices can therefore
  change freely, and IDs that left the catalog stay owned but inactive.
  Schema 1 is still accepted, see `persistence/README.md` for migrations.
- `can_restore_profile(data)` checks a payload without changing the account.
  `with_saved_balance(data, shards)` opens a ledger for a save that had none. Next
  to a ledger, `shards` is ignored.
- `restore_profile(data)` replaces the whole account, also with an empty one. The
  save service uses it. `import_state` refuses to drop live receipts or purchases.
  `purchased(id)` also covers upgrades that left the catalog, `owns(id)` does not.
- Call on the main thread. `balance()`, `owns(id)`, `can_purchase(id)`
  and `purchase(id)` are the hub API. A rejected purchase or duplicate
  `grant_reward(run_id, event_id, amount)` returns false without mutation.
  The generic grant is a trusted integration primitive. Only game code
  should choose IDs and positive amounts. Never call it for ordinary kills.

## Run integration

Keep the hooks instance on the run owner. The 0.6.1 campaign emits
`routes_changed` after resolution and `completed` at victory. The adapter
checks the resolved encounter type, including on a resumed run.

```gdscript
const Hooks = preload("res://progression/run_hooks.gd")
const RunFlask = preload("res://progression/run_flask.gd")
var hooks: Hooks

func begin_progression(account, campaign, field, run_id: String) -> Dictionary:
    var modifiers: Dictionary = account.on_new_run()
    field.run.flask = RunFlask.new(modifiers)
    hooks = Hooks.new(account, campaign, run_id)
    return modifiers
```

Call after the world and field are created. Store the returned modifier
snapshot with the run. On resume reconstruct the flask from that snapshot,
restore its saved charges and timers, then bind Hooks with the original ID.
Use `flask.max_charges` for the upgraded HUD. The subclass inherits drinking,
healing and cooldown behavior. Never reset charges on room entry.

For immediate kill credit call `on_boss_killed(run_id, biome)` or
`on_elite_killed(run_id, biome)` only for confirmed ranked deaths. The adapter
also credits them at room resolution using identical IDs. For manual
integration call `on_biome_cleared(run_id, biome)` after the boss receipt
and `on_run_completed(run_id)` after all four bosses. Pass progression depth 1–4 for these events. Use world.progression_depth() even for biome IDs 5–8.

## Stable unlocks

| ID | Shards | Requires | Run modifier |
| --- | ---: | --- | --- |
| healing_flask_1 | 25 | — | max_flask_charges = 3 |
| healing_flask_2 | 100 | healing_flask_1 | max_flask_charges = 4 |
| weapon_discovery | 40 | — | weapon_discovery_tier = 1 |
| advanced_arsenal | 120 | weapon_discovery | weapon_discovery_tier = 2 |
| relic_slot_1 | 50 | — | relic_slots = 1 |
| relic_slot_2 | 150 | relic_slot_1 | relic_slots = 2 |

`get_run_modifiers()` returns a new dictionary. Defaults are 2 charges,
discovery tier 0 and 0 passive slots. Always include all six existing
weapon types. Append only new equipment with required tier ≤ discovery
tier. Apply existing biome rarity restrictions independently. Legendary
eligibility begins at progression depth 4. Relic consumers must cap equipped passives
at the snapshot slot count. No modifier increases damage, armor or HP.

## Balance

One boss per biome awards 12, 16, 20 and 24 respectively (`boss/N`).
Each cleared biome adds 3 (`clear/N`). Each optional elite encounter pays
4 once (`elite/N`). The first biome yields 15–19. The first room, normal
enemies, restarts, merchants and treasure yield zero. Victory pays 10
(`victory`) plus 15 once per account (`@profile` → `first_victory`).
A full clear yields 94–110 before the first-win bonus. All upgrades cost
485, roughly five successful runs. These are initial tuning assumptions.

## Hub and tests

Instantiate `res://progression/ui/upgrade_panel.tscn` under a full-screen
hub Control, call `panel.bind(account)`, and connect `close_requested` to
the hub navigation handler. Disable gameplay input while open. Category
tabs show two upgrades at a time at 640×360. The panel works while paused.

Run from the root using Godot 4.5.1.

```sh
godot --headless -s progression/test_progression.gd
```
