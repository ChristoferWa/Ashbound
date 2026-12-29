# The Ashen Refuge · 0.7.1 Sanctuary Visual Update

Each resident has an original 8-frame pixel-art strip (40×48 per pose) and
an AnimatedSprite2D scene under `hub/npcs/`. Keep the feet aligned with
Hall.STATIONS at y=300. The scene instances follow Hall's existing camera
transform. All conversation distances and actions still live in refuge.gd.

The gateway uses the first 12 front-facing 96×96 frames of the unmodified
[Pixor CC0 sheet](../assets/third_party/sanctuary/README.md). Trails and
runes are drawn over it at 24 Hz. Talking to the Gatekeeper starts a flare.
Start and resume requests retrigger it without holding the scene open.
The router may replace the scene before another frame is displayed.

Open **hub/refuge.tscn** with F6 in Godot 4.5.1. Walk right from the forge to the gate. Use the existing joystick, jump and dodge, or A/D, arrows, Space and K. The existing Interact slot reads **TALK** within 67 pixels of a resident. Press E on desktop. Close a conversation with Close or Escape. Scroll long records vertically. The gear opens the campaign layout editor. Combat slots remain editable there and are hidden during hub play.

Reference captures from 0.7.0 follow.

![Forge and sanctuary](../assets/hub/forge.png)
![Gatekeeper and portal](../assets/hub/gate.png)

[Smith](../assets/hub/smith.png) · [Relic shrine](../assets/hub/relics.png) · [Bestiary](../assets/hub/archive.png) · [Departure](../assets/hub/departure.png)

## Release owner

Keep the hub and campaign as mutually exclusive scenes. In the release scene router, show the hub at boot, after resolving death and after recording a completed run. Clear stale tree pause and finish any progression writes before mounting it. Remove the old scene and its input handlers first. The release router mounts the refuge at boot.

Example for a router Node with a long-lived adapter and existing run callbacks:

```gdscript
func mount_refuge(adapter) -> void:
    var refuge = preload("res://hub/refuge.tscn").instantiate()
    refuge.service = adapter
    refuge.start_run_requested.connect(begin_new_run)
    refuge.resume_run_requested.connect(restore_checkpoint)
    refuge.npc_interaction_requested.connect(record_visit)
    add_child(refuge)
```

The two run signals have no arguments. The router owns checkpoint validation, replacement confirmation, scene switching and run initialization including flask, gear and selected passive effects. Defer scene teardown from signal callbacks. The visit signal carries a String ID from the table below. The hub opens its own panel. No second interaction UI is needed.

## Service adapter

Assign an object before adding the scene to the tree. The preview fixture in `preview_service.gd` implements this synchronous contract. It has **no save file**. Its ash, item names, effects, records and example checkpoint are illustrative. Depart and Resume emit requests only. Set the fixture's `has_save` to false to preview the no-checkpoint state.

* `snapshot() -> Dictionary` returns the fields below plus a row array per resident except the Gatekeeper.
* `perform(npc: String, id: String) -> String` handles an enabled row and returns a short status message. Validate the ID, balance, ownership, prerequisites and loadout in the adapter. Commit through the production service before returning success. A fresh snapshot follows each action. Never trust a displayed price as authorization.
* Use `preview = false` for backed data. Set `balance` to a short display string, `has_save` to a verified resumable checkpoint flag and `decor` to a dictionary of integer tiers `forge`, `flasks`, `relics` (0–2 each). These add forged blades, potions and shrine jewels. Only the static hall drawing is invalidated on a tier change. No nodes are rebuilt.
* Every row contains String fields `id`, `title`, `detail` and a bool `enabled`. Use a disabled row with empty ID for read-only records. The adapter can return its own stable IDs and catalog. The hub forwards each choice without interpreting its cost or effect.

| Resident ID | Adapter responsibility |
| --- | --- |
| blacksmith | Weapon and shield unlock offers |
| alchemist | Current flask level, next upgrade and cap |
| relic_keeper | Passive ownership and active loadout, including unequip |
| archivist | Equipment discoveries, bestiary and lifetime statistics, including navigation rows |
| gatekeeper | Reads has_save. The hub handles the run signals directly |

The root subclasses the existing player simulation and suppresses legacy room clearing, combat actions and damage. It uses the original PlayerVisual scene and the inherited camera. The local Mobile subclass specializes visibility, context and interaction only. The campaign's layout preferences still apply. The test service never touches progression storage.

## Validation and limits

From the repository root, with Godot 4.5.1:

```sh
godot --headless --import
godot --headless -s hub/test_refuge.gd
godot --headless -s tests/player_visual.gd
godot --rendering-method gl_compatibility -s hub/capture.gd
```

The capture script needs a display and writes six PNGs to assets/hub. Use a default control layout to reproduce the screenshots. That directory is excluded from Godot asset imports. Linux Xvfb with Mesa llvmpipe was used at 640×360. Physical Android touch, cutouts, performance and release service wiring still need device validation. The hub tests exercise inset panel bounds, modal isolation, joystick, customized interaction hitboxes, camera movement, service actions, both departure signals and unavailable resume.

The older `controls/test_mobile.gd` fails on unmodified 0.6.1 at 26d58ae and on this branch. It assumes Interact is always hittable and references a removed left button. The hub suite uses the current joystick and conditional Interact slot.
