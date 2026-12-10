# World

Ring coordinates, data sources, surface queries, streamed ground, collision publication and persisted deformation.

## Current evidence

Home terrain streams 200 m tiles. The four detailed sites use a different edit path over baked surfaces. Their shared save checks every site hash. A scene change can reject edits for unaffected sites. Preserve safe rejection until migration is tested.

**Read first** — [ring_frame](../../game/world/ring_frame.gd) · [terrain_drive_ring](../../game/world/terrain_drive_ring.gd) · [terrain_drive_stream](../../game/world/terrain_drive_stream.gd) · [terrain_drive_backdrop](../../game/world/terrain_drive_backdrop.gd) · [performance_floating_origin](../../game/world/performance_floating_origin.gd) · [showcase_height_source](../../game/world/showcase_height_source.gd) · [showcase_sdf_edits](../../game/world/showcase_sdf_edits.gd) · [terrain_drive_destruction](../../game/world/terrain_drive_destruction.gd)

[Background and prior work](../../FLOATING-ORIGIN.md)

## Interfaces

Physics needs support under wheels. Intelligence needs ground-change bounds. Environment needs stable roots. Keep ring-space identity through rebasing. A visible surface alone cannot certify contact.

## Maintenance

Preserve ring-space identity, authored edits and procedural detail. Treat the reported distant seam as unresolved. Record the first failing coordinates, direction, tile boundary, origin shift and surface heights before deciding whether the fault is in sampling, display or collision. Protect the original saves and compare edited and untouched ground.

[Resume and record work](../engineering/departments.md) · `python -B tools/departments.py start world`

## Next acceptance check

Log the first bad crossing in both directions. Compare rendered and collision heights before and after rebasing. Edit near the boundary, undo, reload and verify the original save stays intact. Test an unrelated site change on copies.

**Candidate scripts** — [test_floating_origin](../../game/benchmarks/test_floating_origin.gd) · [check_stream_cache_revisit](../../game/benchmarks/check_stream_cache_revisit.gd) · [check_wilderness_sdf_integration](../../game/benchmarks/check_wilderness_sdf_integration.gd)

Inspect the target scene and side effects before running. [Test isolation](../engineering/validation.md) · [Ownership index](README.md)
