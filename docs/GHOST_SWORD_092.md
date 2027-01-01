# Ghost sword · 0.9.2

Reproduced before editing on origin/main 9bd8e7c with Godot 4.5.1 stable
f62fdbde1, Linux Xvfb, OpenGL Compatibility, Mesa llvmpipe. Android device
verification remains open. These are full 1280 × 720 viewport captures.

| Location | Before | After |
| --- | --- | --- |
| Sanctuary | ![Before](ghost-sword-092/before-hub.png) | ![After](ghost-sword-092/after-hub.png) |
| Campaign | ![Before](ghost-sword-092/before-run.png) | ![After](ghost-sword-092/after-run.png) |

To reproduce with a fresh disposable profile, instantiate release/router.tscn
under the SceneTree root. Inspect current.player_visual.print_tree_pretty()
and weapon_visual.get_path(). Wait five process frames and frame_post_draw,
then save root.get_texture().get_image() as PNG. Repeat after calling
router._open_campaign(false). Inspect the red hilt below the boots.

## Runtime evidence and ownership

Before, replace_by moved the packed Facing subtree to the replacement.
Freeing the empty old controller left Body, WeaponVisual and Carry alive.
Both legacy poses call Art.draw at their default zero grip, drawing the
blade and hilt together. There are no separate blade or hilt nodes.
The new controller's Facing name collided. Its actual weapon path ended
in @Node2D@10/WeaponVisual in Sanctuary and @Node2D@31/WeaponVisual in
the campaign. Both campaign accent children were under the stale Facing.

After, the only branch is PlayerVisual/Facing with Body, WeaponVisual
and the character effects node. The controller owns animation, wrists,
mirroring and effects. WeaponVisual draws the current weapon (including
intentional paired weapons), reuses its shield sprite at the offhand and
updates independent finish materials. Inventory mounts equipment_accents.gd
only for the original player controller, including Training Chamber, where
each pose owns one overlay. Freeing the pose also frees its overlay.

## Integration contract

Agent 2 overlap is confined to release/router.gd. Keep the CharacterVisual
constant and _replace_visual implementation. Preserve Agent 2's save and
transition logic. Call the helper on each newly instantiated refuge or
campaign before add_child and before @onready references are cached.
Only the packed legacy PlayerVisual is disposable at this point. Keep
gameplay state outside it and add runtime attachments after installation.
The replacement retains the sibling index and path. Repeated calls reuse
the controller, including before its generated nodes enter the tree.
Selection uses select_character once ready. No checkpoint or save changes.

## Verification

Run each path below with Godot 4.5.1 --headless -s after project import
using a fresh HOME per suite. All 16 headless scripts exited 0.

| Script | Result |
| --- | --- |
| release/test_ghost_sword.gd | 0 failures through return, training, continue, death and next run |
| visuals/characters/test_characters.gd | 416 frames, 0 failures, all four characters, repeated installation, pickup and six weapon/shield/finish updates per character |
| characters/test_characters.gd | 152 checks, 0 failures |
| tests/player_visual.gd | Passed |
| arsenal/test_arsenal.gd | Passed sprites, shields, swaps and combat checks |
| inventory/test_inventory.gd | Passed ownership |
| inventory/test_run.gd | Passed compare, carry, equip, discard and replay |
| items/test_loot.gd | Passed, 5 legendary drops per 10,000 eligible |
| items/test_affixes.gd | Passed status, parry and kill rewards |
| persistence/test_save.gd | Passed recovery, migration and settlement |
| persistence/test_campaign.gd | Passed campaign lifecycle and death |
| release/test_departure.gd | Passed departure, clear, loot, travel and resume |
| training/test_chamber.gd | Passed combat, kit isolation, input and checkpoint round-trip |
| tests/camera/test_camera.gd | 1,904 checks, 0 failures |
| tests/camera/test_hazards.gd | 7,200 phase and timer samples matched |
| tests/readability.gd | Passed |

Rendered tests/camera/alignment.gd at 640 × 360 with gl_compatibility
under Xvfb. All 29 checks passed. inventory/test_run.gd and
items/test_affixes.gd logged RID and resource leaks at shutdown.
Both logs matched fresh runs against 9bd8e7c byte for byte.
