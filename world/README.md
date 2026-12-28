# World and run integration for 0.6.0

Open `world/preview.tscn` with F6. Change the exported run seed on Preview to explore another graph. **Clear encounter** simulates the host reporting success. Choose a destination to advance. Gold marks the current room, green marks traveled and unlocked routes, and gray marks future or bypassed rooms. The header tracks the four biomes. The map shows the current biome in detail and names the next biome's entry at the boss exit.

The project still launches the 0.5.0 game. The run model uses only Godot and the catalog. The preview has no combat, inventory, or renderer dependency.

## Host contract

Instantiate `world/run_map.tscn` under a full-screen CanvasLayer. Use a minimum logical landscape area of 640 × 360. If pausing the game while choosing, give the layer Always processing and suspend gameplay input while visible. Hide the map after travel. Connect all consumers before calling enter.

```gdscript
const Run = preload("res://world/run.gd")
var run: Run

func start_run(value: int) -> void:
    run = Run.new(value)
    $RunMap.bind(run)
    $RunMap.route_selected.connect(choose_route)
    run.room_entered.connect(build_environment)
    run.enemies_requested.connect(spawn_encounter)
    run.economy_requested.connect(open_opportunity)
    run.completed.connect(show_victory)
    run.enter()

func choose_route(destination: int) -> void:
    if run.travel(destination):
        $RunMap.hide()
```

Connect the map's route signal once per map lifetime. For a restart, bind the new model and reuse the handler. Keep the model reference for the run.

1. `room_entered(room)` arrives first. Replace old room nodes, set bounds, install one-way platforms, spawn the player and render hazards and the exit. The payload is a deep copy. The renderer can select its own art by biome and room ID.
2. `enemies_requested(units, biome_id)` sends the full formation. Map hollow_guard, ash_archer, ash_stalker and executioner to 0.5.0 kinds 0–3 respectively. Apply elite or boss behavior according to rank. Room IDs distinguish boss encounters that share a base archetype.
3. Economy rooms instead emit `economy_requested(kind, position, biome_id)`. Offer a chest or merchant at that location. Use the supplied one-based biome for rarity. For combat drops use `loot.roll(run.biome_id())` at award time, or capture that ID for deferred rewards. Never derive rarity from node index, history length or the legacy room counter.
4. Capture `run.current` at entry. Call `run.resolve(captured_id)` after all enemies die or a shop/chest interaction ends or is declined. Stale and duplicate clears are rejected. At the unlocked exit show the map. One physical exit leads to the route selector. Only `run.routes()` destinations are legal. The fourth boss clear emits `completed` immediately.
5. For release integration, give this controller ownership of room loading, rewards and progression in place of the prototype's three-room loader, automatic right-edge transition and victory check. Avoid running two spawn loops. These host changes are outside this module.

## Room schema

`rooms/catalog.gd` expands four authored tables into dictionaries via `biome(id)`. Add combat rows to broaden the pool. The generator needs at least four combat rows and one of each special type per biome. All coordinates use logical pixels from the top left. The floor is continuous.

| Field | Contract |
| --- | --- |
| biome_id | Integer 1–4, in Catalog.NAMES order |
| room_id | Globally unique stable string |
| encounter_type | combat, elite, treasure, merchant or boss |
| width, ground_y | Horizontal extent and feet baseline |
| platforms | Array of Rect2 one-way ledges |
| spawn_points | Dictionary of player and interaction Vector2 positions |
| enemies | Array of dictionaries with archetype, position and rank |
| hazards | Array with type, bounds (Rect2), period and active_seconds. Start inactive, telegraph before activation and allow safe crossing during downtime |
| exits | Array of ground-level Vector2 door positions |

Treat `graph` as read-only. Each index points to a room, local map depth and outgoing node IDs. The generator uses a private RNG, draws without replacement and swaps the order of the supply and risk forks. One lane crosses between forks. After convergence some seeds allow a shortcut around the final combat. Every route passes one boss per biome. To replay, retain the seed and chosen destinations for the same catalog and generator version.

## Pacing and checks

A run visits 20–24 rooms. The planning budget including travel is 65 seconds per combat, 90 per elite, 25 per chest, 45 per shop and 120 per boss. The resulting 22m40s–30m bounds are estimates. Time real runs by encounter type and tune formations or path lengths after device playtests. TIMING is a test budget and imposes no timer.

Run from the root with Godot 4.5.1:

```sh
godot --headless -s world/test_run.gd
godot --headless -s world/test_map.gd
godot --headless -s items/test_loot.gd
godot world/preview.tscn
```

The tests cover repeatability independent of global RNG, graph variation, forward connectivity, boss gates, signal dispatch, timing bounds and interactive map traversal. Geometry checks reproduce idle double jumps at 60 Hz with the current gravity and one-way landing rules. Authored upper ledges stack vertically so the player can walk to each center along the floor and jump straight up in stages. Revisit these checks if movement, solid walls or pit rules change.
