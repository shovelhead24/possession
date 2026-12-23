# Operations and campaign

Objectives, communications, forward positions, authored consequences and persistence of encounter outcomes.

## Current evidence

The [sandbox state](../../prototypes/first-operation/mission_state.gd) distinguishes link availability from support supply. The old tactical interaction jumps straight to operational. Wilderness actor streaming alone does not demonstrate mission persistence.

**Read first** — [actor_world](../../game/world/actor_world.gd) · [actor_route](../../game/world/actor_route.gd) · [performance_player_start](../../game/world/performance_player_start.gd)

[Background and prior work](../../docs/first-operation.md)

[gully_fight](../../game/world/gully_fight.gd) starts a squad in the corridor gully from Ctrl+F4, Viewpoints. It lives only in the session and never enters the actor layout. A player beaten away from home restarts at that fight, or where they fell.

## Interfaces

Operations decides whether a request succeeds. UI presents the reason and the known map. Intelligence controls individual units. Tools stores the initial layout. Persistent outcomes must survive actor retirement.

## Maintenance

Track each outcome from trigger to saved consequence. Name the build that demonstrates it. Separate relay connectivity from asset availability and distinguish player knowledge from simulation state. Preserve open campaign questions until creative direction settles them.

[Resume and record work](../engineering/departments.md) · `python -B tools/departments.py start operations`

## Next acceptance check

Use the [state fixture](../../prototypes/first-operation/test_state.gd) as a reference. Demonstrate offline, linking, connected, exhausted and interrupted states at the relay. Leave, return and verify a local victory remains.

**Candidate scripts** — [check_actor_world](../../game/benchmarks/check_actor_world.gd) · [check_actor_data](../../game/benchmarks/check_actor_data.gd)

Inspect the target scene and side effects before running. [Test isolation](../engineering/validation.md) · [Ownership index](README.md)
