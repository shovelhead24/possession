# Rendering

Frame cost, shaders, shadows, batching, lighting, texture residency and transitions between levels of detail.

## Current evidence

The [ridge investigation](../handovers/2026-12-10-ridge-hitch.md) found the first draw of the tree transition with fog and the nearby fill light could stall the Warthog view. The [Compatibility warmup](../../game/world/wilderness_shader_warmup.gd) draws small groups of material samples in the real viewport with and without fog, inside and outside the camera fill light. It also draws the weapon viewport. Keep sample creation before the preview, restore weapon visibility and sky mode, and free temporary geometry. Register materials created only during play explicitly. [Check coverage](../engineering/validation.md#checking-shader-coverage) on a fresh and a populated cache. If changing startup weather, local lighting, camera placement or forest materials, verify the first drive with a fresh shader as well as a repeat.

The [forest profile](../handovers/2026-12-10-forest-performance.md) separates regular, rare and other scatter batches. When a rare tree changes detail, refresh the old and new groups only. Retire empty groups, preserve order and use a full rebuild on forced updates, mask changes and redistribution. Compare active mesh and buffer contents against forced regeneration. The single-frame CPU update and the displayed frame interval are separate measurements.

The driving backdrop enables `DRIVE_JOIN` in [ring_vibes](../../game/mocks/ring_vibes.gdshader). It uses the detailed satellite lighting near the last Millstreet tiles and the original distant colour beyond the blend. Keep the subpixel ownership overlap under MSAA. Check both directions after shader changes and compare day, night and frame cost.

[bolt_lights](../../game/world/bolt_lights.gd) gives plasma bolts real light on the ground, from both sides. Six shadowless lamps follow the bolts nearest the camera, whatever the number in flight. [check_bolt_lights](../../game/benchmarks/check_bolt_lights.gd) covers the sharing headless, and with `--full` takes day, dusk and night pictures and measures the cost.

**Read first** — [performance_showcases](../../game/world/performance_showcases.gd) · [wilderness_rare_tree_pools](../../game/world/wilderness_rare_tree_pools.gd) · [wilderness_tree_impostor](../../game/world/wilderness_tree_impostor.gd) · [wilderness_tree_impostor_settings](../../game/world/wilderness_tree_impostor_settings.gd) · [weapon_world_lighting](../../game/world/weapon_world_lighting.gd)

[Background and prior work](../../WILDERNESS-TREE-IMPOSTORS.md)

All haze comes from [performance_ring_light](../../game/world/performance_ring_light.gdshaderinc) and `apply_atmosphere` in [sky_comparison](../../game/world/sky_comparison.gd). Anything seen at a distance must use it, or it will stand out in fog. See the [rule](../../.decisions/rendering.md).

## Interfaces

Environment defines populations, Art defines appearance and UI exposes quality settings. Report memory alongside timing. Preserve sky, haze and lighting of held weapons.

## Maintenance

The staged rebuild restored features incrementally to recover performance. Preserve those comparison paths until matched tests justify a replacement. A small initial download is an accessibility goal. Compare recipe size, generated cache size, first-use cost, frame times and visible quality before moving generation offline. Count regular, rare and scatter pools separately.

[Resume and record work](../engineering/departments.md) · `python -B tools/departments.py start rendering`

## Next acceptance check

Verify the population of each comparison group, restore original visibility, repeat the control and measure while crossing transition distances. Compare matched frames at native scale and inspect shutdown logs.

**Candidate scripts** — [profile_wilderness_compare](../../game/benchmarks/profile_wilderness_compare.gd) · [check_wilderness_tree_impostors](../../game/benchmarks/check_wilderness_tree_impostors.gd) · [check_wilderness_aa](../../game/benchmarks/check_wilderness_aa.gd)

Inspect the target scene and side effects before running. [Test isolation](../engineering/validation.md) · [Ownership index](README.md)
