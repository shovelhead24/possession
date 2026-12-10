# Art production

Visual direction, proportions, materials, model and rig sources, procedural geometry and asset acceptance.

## Current evidence

Seeded tree recipes and repeatable captures offer a working pattern. The separate model worker remains paused. Its two auto-framed renders can conceal scale mistakes and shared lighting errors.

**Read first** — [wilderness_vehicle_models](../../game/world/wilderness_vehicle_models.gd) · [wilderness_rare_tree_assets](../../game/world/wilderness_rare_tree_assets.gd) · [wilderness_tree_assets](../../game/world/wilderness_tree_assets.gd) · [forge_structure_catalog](../../game/world/forge_structure_catalog.gd)

[Background and prior work](../../docs/art-production-brief.md)

## Interfaces

Environment selects placement. Rendering checks in-game cost. Characters owns runtime contact. UI tests whether the player reads the asset state. Keep source, recipe and derived resource distinguishable.

## Maintenance

Keep each source model or recipe traceable to its runtime representation. Record seed, scale, rig, material assumptions and capture distance for an accepted asset. Retain the reason for rejecting a variant. A preview alone cannot settle scale or contact in play.

[Resume and record work](../engineering/departments.md) · `python -B tools/departments.py start art`

## Next acceptance check

Try a relay master and two variants only after greybox validation. Check player scale, pivot hierarchy, collision, silhouettes and deployment in daylight and twilight. Stop for diagnosis if retries exceed three.

**Candidate scripts** — [check_wilderness_vehicle_models](../../game/benchmarks/check_wilderness_vehicle_models.gd) · [preview_wilderness_rare_trees](../../game/benchmarks/preview_wilderness_rare_trees.gd) · [bake_wilderness_tree_impostors](../../game/benchmarks/bake_wilderness_tree_impostors.gd)

Inspect the target scene and side effects before running. [Test isolation](../engineering/validation.md) · [Ownership index](README.md)
