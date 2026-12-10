# Authoring tools

Construction, terrain and vegetation brushes, actor placement, authoring controls, layout formats and undo.

## Current evidence

The editor loads separately selected layouts. Terrain and painted-tree paths also determine adjacent files. Direct edits to a scene can invalidate player content. Limited editor reload does not replace clean-run validation.

**Read first** — [actor_editor](../../game/world/actor_editor.gd) · [actor_store](../../game/world/actor_store.gd) · [forge_editor](../../game/world/forge_editor.gd) · [forge_store](../../game/world/forge_store.gd) · [terrain_drive_editor](../../game/world/terrain_drive_editor.gd) · [tree_paint](../../game/world/tree_paint.gd) · [grass_paint](../../game/world/grass_paint.gd) · [rebuild_dev_reload](../../game/world/rebuild_dev_reload.gd)

[Background and prior work](../../CONSTRUCTION-EDITOR.md)

## Interfaces

Tools owns what a brush, placement or undo means. UI owns common interaction conventions. World applies geometry. Operations interprets authored starting conditions.

## Maintenance

List every file a tool reads or writes, including sibling data and backups. Record compatibility and undo behaviour before changing a format. For development tools document the difference between reading, creating a new file and installing a local hook. Preserve existing work on retries.

[Resume and record work](../engineering/departments.md) · `python -B tools/departments.py start tools`

## Next acceptance check

Place a structure, door, patrol and painted grove. Edit terrain, undo and redo. Save copies, restart, verify coordinates, counts, collision, door use and patrol state across a rebase.

**Candidate scripts** — [check_forge_integration](../../game/benchmarks/check_forge_integration.gd) · [check_actor_data](../../game/benchmarks/check_actor_data.gd) · [check_wilderness_doors](../../game/benchmarks/check_wilderness_doors.gd)

Inspect the target scene and side effects before running. [Test isolation](../engineering/validation.md) · [Ownership index](README.md)
