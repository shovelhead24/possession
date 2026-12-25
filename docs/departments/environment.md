# Environment

Regional character, ecology, vegetation placement, weather, water, sky and daylight behaviour.

## Current evidence

Four 4.8 km sites are instantiated at setup. Visibility changes with distance. Ten regular and twelve rare tree forms share stable source roots. The default rare target is 4.5% and spacing can limit it. Older seven-pine measurements have narrower coverage.

The [autumn test](../handovers/2026-12-10-forest-performance.md) checks both directions through the grove at arc 10308. For regular trees the nearest point of the root bounds rules out fully near batches beyond 220 m. Inside that distance a single far corner over 220 m is sufficient. Keep the 220–260 m transition and 1800 m static threshold. Recheck all detail selections after changes to group bounds.

**Read first** — [performance_showcases](../../game/world/performance_showcases.gd) · [wilderness_forest_mix](../../game/world/wilderness_forest_mix.gd) · [wilderness_rare_tree_plan](../../game/world/wilderness_rare_tree_plan.gd) · [wilderness_tree_distribution](../../game/world/wilderness_tree_distribution.gd) · [performance_weather](../../game/world/performance_weather.gd) · [performance_day_cycle](../../game/world/performance_day_cycle.gd)

[Background and prior work](../../WILDERNESS-RARE-TREES.md)

Each weather in [performance_weather](../../game/world/performance_weather.gd) sets one visibility. It gives the haze its thickness everywhere, from the near ground to the far side of the ring. The menu sliders scale it.

## Interfaces

World supplies geometry and edit footprints. Rendering owns representation costs and transitions. Art owns silhouettes. Tools must preserve explicit painted choices.

## Maintenance

Keep painted choices and procedural placements distinguishable. Record seed, site, population by pool, spacing constraint and edit footprint. Compare the same region before and after reload. Capture transition failures at the viewing distance where they occur.

[Resume and record work](../engineering/departments.md) · `python -B tools/departments.py start environment`

## Next acceptance check

Repeat a seed after a rebase, compare roots, inspect distribution across site edges and verify crater masking, collision and undo. Compare daylight and the dark interval from the same outdoor viewpoint.

**Candidate scripts** — [check_wilderness_rare_plan](../../game/benchmarks/check_wilderness_rare_plan.gd) · [check_wilderness_rare_scene](../../game/benchmarks/check_wilderness_rare_scene.gd) · [check_day_cycle_haze](../../game/benchmarks/check_day_cycle_haze.gd)

Inspect the target scene and side effects before running. [Test isolation](../engineering/validation.md) · [Ownership index](README.md)

The corridor's [plan](../../game/world/corridor_scenery_plan.gd) decides where trees and rocks stand, and [corridor_scenery](../../game/world/corridor_scenery.gd) builds them. Trees join the landscape forest but are left out of rare tree planning, so existing rare trees keep their places. Keep the driving lines clear and the crest bare. Run [the placement check](../../game/benchmarks/check_corridor_scenery.gd) after changes. [Results](../handovers/2026-12-23-corridor-scenery.md).

The [landscape boulder plan](../../game/world/landscape_boulder_plan.gd) lists fixed areas and keep-clear circles, and [landscape_boulders](../../game/world/landscape_boulders.gd) builds them inside the baked landscapes at load. The landscape editor then clears and restores them like baked rocks. Add an area there instead of rebaking: a rebake rejects saved landscape edits. Run `check_landscape_boulders.gd` after a change.

The Tatra valley takes tree and boulder places from its [bake](../../tools/terrain-lab/bake_valley.py). [corridor_scenery](../../game/world/corridor_scenery.gd) stands up both plans. [valley_water](../../game/world/valley_water.gd) draws the baked river and lakes: visual only, nothing floats. [valley_grass](../../game/world/valley_grass.gd) grows tufts near the camera from position alone and stores nothing. The bake's track channel also covers water, so grass stays off both. All grass reaches twice as far [ahead of a moving vehicle](../../game/world/grass_ahead.gd), and [new patches dissolve in](../../game/world/grass_arrivals.gd) together: this renderer runs out of per-patch shader values at a few hundred.
