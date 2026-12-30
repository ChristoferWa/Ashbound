# Active abilities · 0.8.0

Launch the release router. At the Gatekeeper, tap Character and Active ability to cycle choices, then Depart. A saved run retains its selection. The campaign accepts physical **Q** or the two-letter ability button. The ring refills and the number counts down in seconds. Move, resize or fade Ability in the campaign layout editor.

## Selection and runtime

`catalog.gd` exposes `LOADOUTS`, `valid(character, id)` and `entry(id)`. Entries include name, cooldown, duration, damage, reach, color and glyph. The release router injects `picker.gd` into the Gatekeeper. When integrating a dedicated character selector, replace the two cycling rows with the same handoff before starting a new campaign. Character IDs here select abilities only. Character stats and visuals belong to the character module.

```gdscript
if candidate.ability.select("ashweaver", "arc_lightning"):
    candidate._new_run()
```

The campaign owns one `controller.gd` instance. Its public operations are:

- `select(character, id) -> bool` validates ownership before the run. `begin() -> bool` locks the loadout. The release campaign calls begin inside _new_run.
- `can_activate(game) -> bool` checks the lock, clock, combat, pause, attack, guard, dodge, flask and target conditions. Activation uses the locked ID. There is no per-cast ability argument.
- `activate(game, reserve) -> bool` reserves the cost before granting effects. Use `game.use_ability()` for production input. The optional empty callback is for isolated simulations without a save service.
- `update(game, delta)` advances cooldowns, effects and impacts once per active simulation step. Call inside the damage ledger sample before normal weapon hit detection. Do not advance it from UI or wall time.
- `serialize() -> Dictionary` returns character, id, cooldown and buff seconds. `valid_state(data)` checks ownership, finite numbers and bounds. `restore(data) -> bool` accepts a validated snapshot on a fresh instance only and locks it.

## Integration boundaries

The only shared hooks are the two Gatekeeper rows in hub/refuge.gd, loadout injection in release/router.gd and three persistence scripts. The campaign mounts effects.gd, forwards Q, applies attack timing and damage after equipment normalization, reduces incoming damage before normal defenses, combines enemy speed factors with relics and runs the ability simulation. The overlay uses Mobile.register_action, action_pressed and the same layout circle as hit testing. It draws on the existing Surface, including user opacity. No new input map or control configuration format is needed.

Checkpoint.capture stores the current ability alongside the existing run. Checkpoint.prepare rejects invalid data before applying it. Legacy checkpoints without an ability receive Vanguard / Shield Bash. SaveService.reserve_ability commits only a new ability value on the previous room snapshot, using the existing validated save mechanism. A failed write cancels activation. This avoids saving half-finished encounters or issuing free casts on reload. It costs one synchronous save per successful cast. A mid-fight restore may conservatively restart the full cooldown until the next regular checkpoint records the remaining time. No offline credit is awarded. Projectiles and pending impacts never replay. The remaining buff duration is restored from regular checkpoints. Leaving a room cancels transient attacks while retaining the clock.

## Combat rules

| Ability | Cooldown | Behavior |
| --- | ---: | --- |
| shield_bash | 8s | Forward 84 px, interrupts non-boss windups and staggers. Active attacks keep priority. |
| iron_fortress | 20s | 40% reduction for 5s, minimum one before other defenses |
| crushing_strike | 12s | 0.48s warning, 103 px radius at cast position |
| shadowstep | 7s | Instant 152 px horizontal step clamped to campaign margins. No immunity. |
| venom_burst | 12s | 132 px radius, existing five-tick poison |
| fan_of_blades | 10s | Three swept blades, one target per lane and one lane per target |
| flame_wave | 10s | Forward 202 px sweep, existing three-tick burn |
| frost_nova | 14s | 50% slow for 3s, bosses take 15% for 1.5s |
| arc_lightning | 12s | Closest target within 196 px then two 116 px jumps, decreasing damage |
| blood_rush | 15s | 30% faster weapon swings for 4s |
| soul_cleave | 14s | Forward 97 px, heals six once on contact up to campaign maximum |
| last_stand | 22s | 22% weapon bonus for 6s, 45% at or below 30 HP |

Boss kinds 3, 6, 9 and 12 take 65% direct ability damage and resist interruption. Fire and poison use items/effects.gd refresh and tick limits. Ability hits bypass direct weapon proc dispatch. Lethal hits use the existing once-only on_kill path. Shadowstep preserves vertical motion for the current one-way platform solver. If solid horizontal barriers are introduced, update _destination to sweep those barriers before stepping. The current game uses a continuous floor with no such walls.

## Validation

Godot 4.5.1 from the repository root. The smoke and release tests start a real run. Give each a fresh, disposable user directory. The Linux examples isolate user data.

```sh
godot --headless --import
godot --headless -s abilities/test_abilities.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless -s abilities/smoke.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless -s release/test_departure.gd
godot --headless -s persistence/test_campaign.gd
godot --headless -s persistence/test_save.gd
godot --headless -s hub/test_refuge.gd
XDG_DATA_HOME="$(mktemp -d)" godot --rendering-method gl_compatibility -s abilities/smoke.gd -- --capture
```

The last command needs a graphical display and writes PNGs under user://. It checks Gatekeeper selection, ability use, hub return and resume, then exercises all twelve effects. Physical mobile frame timing and balance still need playtesting. The older tests/combat.gd assertion at line 33 also fails on unmodified 0.7.2 (c0bb9fc).
