# Ashbound 0.8.0 character visuals

Run `res://visuals/characters/preview.tscn` with F6. Auto cycles all 13
clips. The arrows select and repeat one action. Loadout rotates three
weapon sets covering all twelve weapons and five shields. Rarity shifts
each column by one tier. Turn mirrors the entire pose.

![Four character idle poses](previews/idle.png)
![Ability silhouettes](previews/ability.png)

## Selection and gameplay

The stable IDs are `vanguard`, `shade`, `ashweaver` and `revenant`.
Each has a matching scene in this directory with a PlayerVisual root.
For a selector, use the shared scene and change it in place.

```gdscript
const CharacterView = preload("res://visuals/characters/controller.tscn")
var view = CharacterView.instantiate()

func _ready() -> void:
    add_child(view)
    view.select_character("ashweaver")
    view.present(Vector2(160, 240), 1, &"idle", -1.0, 8, -1, 4)
```

`select_character(id)` returns false for an unknown ID and leaves the
current selection intact. It never checks unlocks or writes a save.
The owner supplies a validated selection. The default is Vanguard.

To integrate with the 0.7.2 game, replace the **PlayerVisual** child before
adding the game to the tree. Keep its name and sibling order so the existing
onready reference and drawing order remain correct. For example, inside
the scene owner, with a freshly instantiated game and an approved ID:

```gdscript
var old = game.get_node("PlayerVisual")
var view = preload("res://visuals/characters/controller.tscn").instantiate()
view.name = "PlayerVisual"
view.character_id = selected_id
old.replace_by(view)
old.free()
add_child(game)
```

The existing physics loop calls `sync_from_game(game)`. The adapter reads
camera position, facing, velocity, health, attack timing, parry, guard,
dodge, weapon, shield, item tiers and the field flask. It only updates
visual nodes. For an active ability pass normalized progress as the second
argument to that same call, then return to the default -1. Avoid driving
the same view twice per tick. The ability is purely cosmetic.

## Direct pose API

`present(feet, facing, state, progress, weapon, shield, tier, guard_tier)`

- Feet are parent-local logical pixels, snapped once. Facing -1 mirrors
  around the feet. Use scale 1 in the 640×360 game.
- States are `idle`, `run`, `jump`, `fall`, `land`, `dodge`, `attack`,
  `block`, `parry`, `hurt`, `death`, `heal` and `ability`.
  Negative progress lets the animation clock run. Idle, run, fall and
  block loop. Other actions hold their last frame until the owner changes
  state. Explicit progress 0–1 supports scrubbing and hit stop. Attack
  frame four starts at 40% of visual time. The gameplay adapter uses the
  existing arsenal phase conversion for delayed strikes.
- Weapon IDs 0–11 and shield IDs 0–4 follow `arsenal/art.gd`. Use -1 for
  no shield. Daggers and twin axes show both weapons when the offhand is
  free. Gear is tucked away for dodge, death and healing. Ability poses
  free the casting hand. Tiers follow Item.Tier (0–4). Omitted guard tier
  inherits the weapon tier for previews. Gameplay reads the shield separately.
- Rare equipment catches a moving blue highlight, epic adds violet bands
  and tip sparks, legendary adds amber pulses and six short-lived motes.
  The shader preserves the original alpha silhouette.

## Asset and performance notes

Each original 640×832 sheet contains 13 rows of eight 80×64 cells. The
origin is (40, 64). Row order and per-frame weapon and offhand offsets
are in poses.gd. Wrist pairs are shared across the four body types.
No gear is rendered on the tucked roll or death frames. See
[licenses and verified sources](../../assets/characters/LICENSE.md).

The controller caches AtlasTexture regions per ID, uses nearest filtering
and draws bounded effects at 18 Hz without particle nodes or light passes.
Four RGBA8 sheets occupy about 8.1 MiB before driver overhead. Gallery
captures are excluded from Godot imports. No changes to the game entry
point, collision shapes, balance, persistence or export configuration are
needed to run the preview.

## Verification

Run from the root with Godot 4.5.1.

```sh
godot --headless --import
godot --headless -s visuals/characters/test_characters.gd
godot --headless -s tests/player_visual.gd
godot --headless -s arsenal/test_arsenal.gd
godot --rendering-method gl_compatibility visuals/characters/preview.tscn
```

The character suite checks all 416 frames, visible wrist pixels, grounded
rows, mirroring, contact timing, selection, equipment swaps, gallery
construction and a temporary replacement of PlayerVisual in main.tscn.

## 0.9.3 Longsword prototype

The equipped tier selects a 21 × 42 sprite in `assets/armory/longsword`.
All five sprites share the wrist at (10, 34). The same textures are used
in the campaign and the Trial Chamber. Existing attack timing and reach
are unchanged. This preview covers the held weapon only.

For a 640 × 360 capture of each tier and a comparison sheet, use Godot
4.5.1 after import with an empty profile and a writable output directory.

```bash
out=$(mktemp -d)
XDG_DATA_HOME=$(mktemp -d) godot --fixed-fps 30 --audio-driver Dummy --rendering-driver opengl3 --resolution 640x360 -s tools/preview_longsword.gd -- "$out"
echo "$out/Longsword.png"
```
