# Combat presentation for 0.5.0

![Idle, contact, and mirrored enemy poses](preview.png)
![Greatsword hit in Fallen Citadel](contact.png)

## Integration

The existing PlayerVisual and CombatEffects scene children and EnemyVisual.paint call are sufficient on main (0.4.0). The effects observe simulation state. They never assign damage, change hitboxes, advance a timer or use the simulation RNG.

| ID | Equipment | Current availability |
|---|---|---|
| 0 | Greatsword | Starting weapon |
| 1 | Longsword | Loot |
| 2 | Paired daggers | Loot |
| 3 | Spear | Presentation API |
| 4 | Warhammer | Presentation API |
| 5 | Axe | Presentation API |

For a standalone pose, instantiate player_visual.tscn and call
`present(feet, facing, &"attack", 0.4, weapon_id, shield_id)`.
Shield IDs are -1 for none, 0 for round and 1 for kite. The current parry uses weapon rarity for the shield and keeps it visible during successful block freeze. A future shield inventory can supply its ID in sync_from_game.

Before enabling IDs 3–5 in gameplay, extend the simulation's name, reach, power, attack time and loot tables and the HUD's equipment lookup. Keep the IDs above. The new presentation tests isolate the HUD for that reason. CombatEffects reads enemy HP by visual instance and recognizes the existing 0.35 s block and 0.65 s damage windows. Update those observers and the player shield hold together if timings change.

## Art and timing

- The body and weapons share the Facing parent on the player. Enemy wrists use bottom-center offsets in the original 44 × 52 frames. Frame zero holds the extended arm during windup. The negative timer starts at -0.55 on release. The bow drops the nocked arrow then. Hell-gato stays unarmed.
- Armory textures point up with grip at (10, height − 8). Bow grip is (18, 17). Nearest filtering preserves the dark outline. The five attack frames reach contact at 40% of attack duration. Long weapons use a shallow carry angle for ground clearance.
- The player caches copies of the 100 × 59 frames with blade regions cleared and small coat repairs. The dodge, hurt and death poses retain the original baked blade because it overlaps the folded silhouette. Recheck masks and wrists before replacing source sheets.
- Original sprites and WAVs have [CC0 terms](../assets/armory/LICENSE.md). GothicVania Cemetery by Luis Zuno retains its [original license](../assets/third_party/gothicvania-cemetery/LICENSE.txt).

## Verification

Run from the repository root with Godot 4.5.1. Use a graphical display for the last command, which rewrites both previews.

```sh
godot --headless --editor --quit
godot --headless -s tests/player_visual.gd
godot --headless -s tests/enemy_visuals.gd
godot --headless -s tests/hud_smoke.gd
godot --headless -s visuals/test_combat.gd
godot -s visuals/preview.gd
```

With a live audio driver, use J near an enemy and L just before a strike. Check for one impact per damaged enemy, a brighter clang and gold sparks on block, and a lower thud on damage. Dummy audio runs select streams without starting playback.
