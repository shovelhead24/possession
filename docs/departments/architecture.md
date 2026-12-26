# Architecture and integration

Scene startup, lifecycle, system boundaries, build identity and recovery.

## Current evidence

Each demonstration inherited a working baseline as features returned after performance testing. Wilderness and Performance both extend Sky. An inherited filename may still be live. Follow the actual loading chain before consolidating anything.

**Read first** — [wilderness_demo](../../game/world/wilderness_demo.gd) · [sky_demo](../../game/world/sky_demo.gd) · [rebuild_demo](../../game/world/rebuild_demo.gd) · [tree_demo](../../game/world/tree_demo.gd) · [terrain_drive](../../game/world/terrain_drive.gd) · [terrain_baseline](../../game/world/terrain_baseline.gd)

[Background and prior work](../../WILDERNESS-DEVELOPMENT.md)

## Interfaces

Protect the loading sequence, explicit scene and saved state. Let domain owners supply settings and events. UI presents the briefing. QA verifies a clean start and shutdown.

## Maintenance

Preserve the staged performance rebuilds. Trace a class through the active scene before consolidating similar code. Record which build, launch path and saved state a change affects. Coordinate the session handover and the queue of full reviews. Verify startup, recovery and department coverage after a change to the integration process.

The `terrain-generation` checkout is opened by the Possession Terrain desktop shortcut. The Wilderness Demo shortcut opens an older copy with its own saves. Check a shortcut's project path before launching for the player. Chain the staged department check to the commit with `&&`, since a pipe or an ignored exit code lets an incomplete record through.

[Resume and record work](../engineering/departments.md) · `python -B tools/departments.py start architecture`

## Next acceptance check

Trace construction, loading and teardown in an isolated run. Verify only the intended briefing appears and report resource warnings even on a functional pass.

**Candidate scripts** — [check_wilderness_demo](../../game/benchmarks/check_wilderness_demo.gd) · [check_rebuild_integration](../../game/benchmarks/check_rebuild_integration.gd)

Inspect the target scene and side effects before running. [Test isolation](../engineering/validation.md) · [Ownership index](README.md)
