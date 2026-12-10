# Environment

Regional character, ecology, vegetation placement, weather, water, sky and daylight behaviour.

## Current evidence

Four 4.8 km sites are instantiated at setup. Visibility changes with distance. Ten regular and twelve rare tree forms share stable source roots. The default rare target is 4.5% and spacing can limit it. Older seven-pine measurements have narrower coverage.

**Read first** — [performance_showcases](../../game/world/performance_showcases.gd) · [wilderness_forest_mix](../../game/world/wilderness_forest_mix.gd) · [wilderness_rare_tree_plan](../../game/world/wilderness_rare_tree_plan.gd) · [wilderness_tree_distribution](../../game/world/wilderness_tree_distribution.gd) · [performance_weather](../../game/world/performance_weather.gd) · [performance_day_cycle](../../game/world/performance_day_cycle.gd)

[Background and prior work](../../WILDERNESS-RARE-TREES.md)

## Interfaces

World supplies geometry and edit footprints. Rendering owns representation costs and transitions. Art owns silhouettes. Tools must preserve explicit painted choices.

## Maintenance

Keep painted choices and procedural placements distinguishable. Record seed, site, population by pool, spacing constraint and edit footprint. Compare the same region before and after reload. Capture transition failures at the viewing distance where they occur.

[Resume and record work](../engineering/departments.md) · `python -B tools/departments.py start environment`

## Next acceptance check

Repeat a seed after a rebase, compare roots, inspect distribution across site edges and verify crater masking, collision and undo. Compare daylight and the dark interval from the same outdoor viewpoint.

**Candidate scripts** — [check_wilderness_rare_plan](../../game/benchmarks/check_wilderness_rare_plan.gd) · [check_wilderness_rare_scene](../../game/benchmarks/check_wilderness_rare_scene.gd) · [check_day_cycle_haze](../../game/benchmarks/check_day_cycle_haze.gd)

Inspect the target scene and side effects before running. [Test isolation](../engineering/validation.md) · [Ownership index](README.md)
