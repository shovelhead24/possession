# Quality assurance

Reproduction, benchmark validity, save isolation, diagnostics, regression evidence and visual evaluation.

## Current evidence

Existing tests range from pure checks to full scenes and asset writers. Some name an older scene or a fixed output path. A functional success can coexist with a shutdown leak. The rare scene can report success and then leak three autumn stone resources. Verbose shutdown crashed during two runs. Keep the external timeout and inspect the log after the functional result. Diagnostic recording can affect timing.

**Read first** — [terrain_drive_trace](../../game/world/terrain_drive_trace.gd) · [vehicle_trace](../../game/world/vehicle_trace.gd) · [ai_diagnostics](../../game/world/ai_diagnostics.gd) · [rebuild_collision_debug](../../game/world/rebuild_collision_debug.gd)

[Background and prior work](../../WILDERNESS-DEVELOPMENT.md)

## Interfaces

Every department supplies the expected result and failure case. QA independently checks the real scene, documented limitations and player-save integrity. Only the player grants approval.

[random_play.gd](../../game/benchmarks/random_play.gd) plays at random for ten minutes to find crashes and lost controls. A crash after a check has passed is still a failure: read the exit code.

## Maintenance

Retain the smallest reproduction, expected failure, fixture provenance and exact verification command. Separate recorded observations, visual inspection and player approval. Changes to the handover checker need a disposable repository test covering both an incomplete and a finished session.

[Resume and record work](../engineering/departments.md) · `python -B tools/departments.py start qa`

## Next acceptance check

Use the [validation protocol](../engineering/validation.md). Confirm scene identity and settings, distinguish diagnostic overhead, record slow frames and compare cold and warm runs. Retain the smallest reproducible failure.

**Candidate scripts** — [profile_wilderness_play](../../game/benchmarks/profile_wilderness_play.gd) · [profile_wilderness_compare](../../game/benchmarks/profile_wilderness_compare.gd) · [check_wilderness_demo](../../game/benchmarks/check_wilderness_demo.gd) · [check_terrain_drive_trace](../../game/benchmarks/check_terrain_drive_trace.gd)

Follow the [autumn protocol](../engineering/validation.md#repeating-the-autumn-performance-run) on disposable copies. Check actual client size, the saved start and incoming fire. Run the [shader coverage probe](../engineering/validation.md#checking-shader-coverage) across play and the viewpoint list. Measure time to briefing, memory pressure and late programs on a new private cache, then repeat against the same cache. Use full relative paths to distinguish shader families. Run the [ridge check](../engineering/validation.md#repeating-the-ridge-hitch-investigation) with a fresh transition shader and repeat drives. Include the parked camera switch in the diagnosis and verify teardown after the success marker. [Baseline and limitations](../handovers/2026-12-10-forest-performance.md).

Inspect the target scene and side effects before running. [Test isolation](../engineering/validation.md) · [Ownership index](README.md)
