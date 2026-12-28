# Ashbound 0.5.0 mobile integration

Run `res://controls/mobile_game.tscn` with F6 or launch that scene from the release entry point. It inherits the current game and adds one `controls/mobile.tscn` child. For an existing main scene instance, add that child directly instead. The project still starts the original scene by default.

The layer temporarily replaces the game's button dictionary with an empty dictionary to suppress duplicate HUD buttons. It takes over input after the game is ready, forwards keyboard shortcuts and drives the existing fingers and perform APIs. It owns SceneTree pause while its menus are open. Keep gameplay nodes pausable and retain Godot's default mouse emulation from touch for native menu widgets.

Tap the gear or press Escape. Choose Edit touch layout, drag a circle and adjust Size and Opacity. Use the selector to reach overlapping controls. Save returns to pause. Reset restores all defaults including automatic collection. Resume saves preferences. ConfigFile stores centers relative to the safe playable rectangle below the toolbar, diameter in logical pixels and alpha in `user://touch_controls.cfg`. Rotation and viewport resizing recompute geometry and clear held touches.

## Combat and loot

Register stable unique action IDs with short labels before play. For example, from a gameplay controller with a reference to the layer:

```gdscript
mobile.register_action("bash", "BASH", Vector2(0.65, 0.72), 48, 0.85)
mobile.action_pressed.connect(func(id):
	if id == "bash":
		start_bash())
```

Press fires on each finger entering an action. Release fires when the last finger leaves. Poll `mobile.is_held("bash")` for sustained actions. The seven built-ins already dispatch to the game.

The current game only has weapon drops. Loot and E compare the same last in-range weapon as the game's pickup loop. For future shields, invoke `mobile.compare("shield", current_summary, offered_summary, equip_callback)` on an explicit pickup request. Supply short stat strings and a callback bound to the specific item. Only Equip calls it. Keep nonweapon items outside the legacy weapon-only drops array.

When a collectible enters range call `mobile.nearby("currency", coin)` or `mobile.nearby("material", ore)`. Connect `collect_requested(kind, item)` to inventory validation, credit and removal. Automatic collection defaults on. Provide manual collection when disabled. Equipment never emits this signal.

## Validation

From the repository root with Godot 4.5.1:

```sh
godot --headless --editor --quit
godot --headless -s controls/test_mobile.gd
godot --headless -s tests/hud_smoke.gd
godot --headless controls/mobile_game.tscn --quit-after 5
```

The mobile suite uses a separate per-process config. On device, check both landscape orientations with a cutout, hold movement while attacking, drag across actions, edit near each edge, and relaunch to verify the layout.
