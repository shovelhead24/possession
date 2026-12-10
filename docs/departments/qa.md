# Quality assurance

Reproduction, benchmark validity, save isolation, diagnostics, regression evidence and visual evaluation.

## Current evidence

Existing tests range from pure checks to full scenes and asset writers. Some name an older scene or a fixed output path. A functional success can coexist with a shutdown leak. Diagnostic recording can affect timing.

**Read first** — [terrain_drive_trace](../../game/world/terrain_drive_trace.gd) · [vehicle_trace](../../game/world/vehicle_trace.gd) · [ai_diagnostics](../../game/world/ai_diagnostics.gd) · [rebuild_collision_debug](../../game/world/rebuild_collision_debug.gd)

[Background and prior work](../../WILDERNESS-DEVELOPMENT.md)

## Interfaces

Every department supplies the expected result and failure case. QA independently checks the real scene, documented limitations and player-save integrity. Only the player grants approval.

## Maintenance

Retain the smallest reproduction, expected failure, fixture provenance and exact verification command. Separate recorded observations, visual inspection and player approval. Changes to the handover checker need a disposable repository test covering both an incomplete and a finished session.

[Resume and record work](../engineering/departments.md) · `python -B tools/departments.py start qa`

## Next acceptance check

Use the [validation protocol](../engineering/validation.md). Confirm scene identity and settings, distinguish diagnostic overhead, record slow frames and compare cold and warm runs. Retain the smallest reproducible failure.

**Candidate scripts** — [profile_wilderness_compare](../../game/benchmarks/profile_wilderness_compare.gd) · [check_wilderness_demo](../../game/benchmarks/check_wilderness_demo.gd) · [check_terrain_drive_trace](../../game/benchmarks/check_terrain_drive_trace.gd)

Inspect the target scene and side effects before running. [Test isolation](../engineering/validation.md) · [Ownership index](README.md)
