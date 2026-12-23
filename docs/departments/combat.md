# Combat

On-foot control, weapons, aim behaviour, damage, obstruction, explosions and the tactical exchange.

## Current evidence

Squads can select multiple predators. The bolt damage path compares a hit against one manager reference. Test this mismatch with two spawn orders before claiming a fix.

**Read first** — [tree_on_foot](../../game/world/tree_on_foot.gd) · [rebuild_weapons](../../game/world/rebuild_weapons.gd) · [weapon_aim](../../game/world/weapon_aim.gd) · [weapon_obstruction](../../game/world/weapon_obstruction.gd) · [bolts](../../game/world/aliens/bolts.gd) · [warthog_turret](../../game/world/warthog_turret.gd)

[Background and prior work](../../WEAPONS-REBUILD.md)

Every reptile soldier fires the same plasma bolt. Damage, cadence and colour are written into [squad_enemy](../../game/world/aliens/squad_enemy.gd) and bolt speed into `bolts.gd`, chosen only by captain or grunt. No vehicle in Wilderness has `take_hit`, so none can be damaged by shots. [Enemy work handoff](../handovers/2026-12-23-enemy-work-handoff.md)

## Interfaces

UI represents ammo, aim and input. Intelligence chooses targets. Physics supplies impact events. World owns the resulting crater. Judge the sound and visible response alongside the hit.

## Maintenance

Preserve the player's ability to read an attack and respond. For damage changes record the actual target, weapon, obstruction, hit region and resulting health. Keep the two-predator case open until both spawn orders agree with the intended rule.

[Resume and record work](../engineering/departments.md) · `python -B tools/departments.py start combat`

## Next acceptance check

Run the same engagement on foot and from a vehicle. Track projectile contacts, damage, blocked shots and the player’s opportunity to counter. Repeat with a second predator.

**Candidate scripts** — [check_rebuild_weapons](../../game/benchmarks/check_rebuild_weapons.gd) · [check_weapon_obstruction](../../game/benchmarks/check_weapon_obstruction.gd) · [check_wilderness_hover_weapon](../../game/benchmarks/check_wilderness_hover_weapon.gd)

Inspect the target scene and side effects before running. [Test isolation](../engineering/validation.md) · [Ownership index](README.md)
