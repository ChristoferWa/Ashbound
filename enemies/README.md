# Ashbound 0.5.0 combat

The root of main.tscn uses combat_adapter.gd, a subclass of main.gd.
Keep this script on the root when merging scene changes. The inherited room
loader calls spawn for each kind in order (Guard, Archer, Stalker, Executioner).
Each dictionary owns one brain. Reloading a room replaces those dictionaries.

The adapter sets a negative timer before the parent simulation to suppress
legacy decisions. The parent still advances hurt, player strikes, arrows,
room transitions and hit stop. Afterward tick publishes a scaled timer for
the existing sprites and uses hurt_player for melee. If main.gd gains an
enemy update hook, call tick there after hurt decay and remove the cooldown
override. Never run both decision loops.

Gold fills the red attack lane during anticipation. Cross behind the locked
facing, jump a sweep, or dodge through a charge. At half health the boss adds
sweeps between close smashes. Recovery begins even on a miss.

Run from the project root using Godot 4.5.1.

    godot --headless --import
    godot --headless -s tests/enemy_combat.gd
