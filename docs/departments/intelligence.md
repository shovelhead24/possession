# Intelligence

Perception, squad tactics, navigation, morale, patrol execution and predator decisions.

## Current evidence

The predator scan timer reuses a positive target. Empty searches can repeat on each eligible tick. Local grids need at least 91 steps at the shared 12-cell ceiling. Check which terrain changes invalidate them.

**Read first** — [manager](../../game/world/aliens/manager.gd) · [navigation](../../game/world/aliens/navigation.gd) · [squad_enemy](../../game/world/aliens/squad_enemy.gd) · [trex](../../game/world/aliens/trex.gd) · [forest_sight](../../game/world/aliens/forest_sight.gd) · [assault_pairs](../../game/world/aliens/assault_pairs.gd)

[Background and prior work](../../AI-DIAGNOSTICS-CRATES.md)

[cover](../../game/world/aliens/cover.gd) offers standing points beside constructed parts, corridor boulders and landscape rocks. A rock counts when its visible half is wide and high enough to hide a crouching soldier. Rock points are surveyed one side per tick near the camera and forgotten when the ground is edited. [Squads](../../game/world/aliens/reptile_squad.gd) hold a point while it blocks the target's line and lies within 37 m, lean out to fire, leave a rock that gives no shot, and make one cover search per round of orders. Baked landscape rocks are sparse, so [boulder groups](../../game/world/landscape_boulder_plan.gd) stand around the squads placed on 23 December 2026. Elsewhere, check the supply near an encounter with the squad list from `fight_corridor.gd --crater-only`.

In play a squad arrives one soldier at a time over several drawn frames, captain first. `spread_arrivals` is off by default so that checks can stream a squad and inspect it at once.

[flush_attack](../../game/world/aliens/flush_attack.gd) gives a squad with a rocket one more move. A target that stays within 4.5 m for 5 s, seen or not, draws the rocket. After the blast two riflemen rush from either side while the rest cover. It uses only the squad's last known position. Squads without a rocket are unaffected. [Handover](../handovers/2026-12-23-enemy-rocket-squad.md).

The player chose enemy weapons, tactics and vehicles as the next focus. [Enemy work handoff](../handovers/2026-12-23-enemy-work-handoff.md)

## Interfaces

World supplies surface changes. Operations retains encounter outcomes. Characters and Combat depend on stable attack targets. QA records the actual target and visible cue.

Friendly soldiers do not use squad tactics. [friendly_soldier.gd](../../game/world/friendly_soldier.gd) follows the player and shoots what it can see. [warthog_driver.gd](../../game/world/warthog_driver.gd) picks the most open heading near the one it wants, from short ground and wall probes. Enemies choose the nearer of the player, a soldier on foot and a vehicle soldiers hold. [Rules](../../.decisions/combat.md)

[patrol_view.gd](../../game/world/patrol_view.gd) draws patrol routes on the ground, and `paused` in [actor_route.gd](../../game/world/actor_route.gd) stops every patrol where it stands.

A squad arrives one soldier at a time from the `arrivals` list in [manager.gd](../../game/world/aliens/manager.gd). Do not turn it back into a waiting function: closing the game during the wait crashed it.

Enemy Ghosts are [ghost_rider.gd](../../game/world/aliens/ghost_rider.gd). They belong to no squad and use no navigation routes: they share the soldier driver's ground and wall probes. They sit in the manager's `raiders` list. Use `foes()` for every enemy, `enemies` for those on foot.

## Maintenance

Track the decision the actor made and what it could perceive at that moment. Record candidate count, scan interval, invalidation event and time to the first useful route. Keep empty searches and crowded encounters separate in performance reports.

[Resume and record work](../engineering/departments.md) · `python -B tools/departments.py start intelligence`

## Next acceptance check

Compare empty, occluded and visible candidates. Log query counts and acquisition delay. Detonate a remote grenade and a local one, then time the first useful path. Check hidden predator versus visible player.

**Candidate scripts** — [check_patrol_replan](../../game/benchmarks/check_patrol_replan.gd) · [check_dynamic_tactics](../../game/benchmarks/check_dynamic_tactics.gd) · [profile_aliens_world](../../game/benchmarks/profile_aliens_world.gd)

Inspect the target scene and side effects before running. [Test isolation](../engineering/validation.md) · [Ownership index](README.md)
