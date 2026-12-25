# Combat

On-foot control, weapons, aim behaviour, damage, obstruction, explosions and the tactical exchange.

## Current evidence

Enemy bolts damage the predator they hit, whichever spawned first. [check_enemy_weapons](../../game/benchmarks/check_enemy_weapons.gd) tests both spawn orders and fails with the old rule.

**Read first** — [tree_on_foot](../../game/world/tree_on_foot.gd) · [rebuild_weapons](../../game/world/rebuild_weapons.gd) · [weapon_aim](../../game/world/weapon_aim.gd) · [weapon_obstruction](../../game/world/weapon_obstruction.gd) · [bolts](../../game/world/aliens/bolts.gd) · [warthog_turret](../../game/world/warthog_turret.gd)

[Background and prior work](../../WEAPONS-REBUILD.md)

Enemy weapons are data in [enemy_weapons](../../game/world/aliens/enemy_weapons.gd): the two plasma rifles and a [rocket](../../game/world/aliens/enemy_rocket.gd) for one soldier in a squad. The rocket gives 1.7 s of warning, leaves no crater, spares other reptiles, and passes half its blast to someone behind a rock. See the [rocket squad handover](../handovers/2026-12-23-enemy-rocket-squad.md). [Enemy work handoff](../handovers/2026-12-23-enemy-work-handoff.md)

## Interfaces

UI represents ammo, aim and input. Intelligence chooses targets. Physics supplies impact events. World owns the resulting crater. Judge the sound and visible response alongside the hit.

The Warthog's gun is [wilderness_turret.gd](../../game/world/wilderness_turret.gd), built on the older arena's warthog_turret.gd. It uses the shared shot and damage rules. Spin-up, rate and spread are constants in the arena script, damage and reach in the Wilderness one. Its rounds travel at 240 m/s and light the ground ([tracer_rounds.gd](../../game/world/tracer_rounds.gd)).

Friendly soldiers are [friendly_squad.gd](../../game/world/friendly_squad.gd) (seats, horn, replacements), [friendly_soldier.gd](../../game/world/friendly_soldier.gd) (one man), [soldier_figure.gd](../../game/world/soldier_figure.gd) (body and poses) and [warthog_driver.gd](../../game/world/warthog_driver.gd). They sit on collision layer 64, which only enemy shots look for, so the player cannot hit or run over them.

Vehicle health, smoke, fire, explosions and the replacement Warthog are in [vehicle_damage.gd](../../game/world/vehicle_damage.gd), and wrecks in [vehicle_wreck.gd](../../game/world/vehicle_wreck.gd). A vehicle answers `vehicle_hit`, never `take_hit`, which marks living things for predators and aim assist. Enemy shots go through `strike` in the enemy [manager](../../game/world/aliens/manager.gd). [Rules](../../.decisions/combat.md)

[creature_control.gd](../../game/world/creature_control.gd) lets the player steer a reptile or the T. rex from the menu. Their own body waits where they left it, and nothing hunts it. Shift sprints on foot in [tree_on_foot.gd](../../game/world/tree_on_foot.gd).

## Maintenance

Preserve the player's ability to read an attack and respond. For damage changes record the actual target, weapon, obstruction, hit region and resulting health.

[Resume and record work](../engineering/departments.md) · `python -B tools/departments.py start combat`

## Next acceptance check

Run the same engagement on foot and from a vehicle. Track projectile contacts, damage, blocked shots and the player’s opportunity to counter. Play the rocket from behind a rock and in a vehicle, neither of which has a scripted check of the blast in the full scene.

**Candidate scripts** — [check_rebuild_weapons](../../game/benchmarks/check_rebuild_weapons.gd) · [check_weapon_obstruction](../../game/benchmarks/check_weapon_obstruction.gd) · [check_wilderness_hover_weapon](../../game/benchmarks/check_wilderness_hover_weapon.gd)

Inspect the target scene and side effects before running. [Test isolation](../engineering/validation.md) · [Ownership index](README.md)
