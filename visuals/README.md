# Integrated visuals (0.4.0)

PlayerVisual reads simulation via sync_from_game. EnemyVisual and BossVisual are advanced after simulation and painted directly by main.gd; no temporary enemy array replacement. Room scenes are rebuilt on load_room and receive platform geometry and camera offset. HUD and CombatEffects are read-only children. See environment/README.md and UI-VFX.md for details. GothicVania art is CC0. Player sword is baked into the art; weapon-specific arcs remain separate. Dodge, death, boss and enemy attack poses use fallbacks.
