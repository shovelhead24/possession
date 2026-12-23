# Enemy group freeze, driving hitches, headlights

Lead world
Base faaa8584abf28d4793cb3d53f6475aba91f232c2

## Scope

Branch terrain-generation, not merged. The player accepted the heavy Warthog ride as good for now ("not all the way there"), and reported odd hitches while driving, a two second freeze on meeting enemies, and missing headlights.

## Findings

- The freeze was not the enemies loading. In the player's log both long gaps, about 1.3 and 1.8 s, fall on a re-centring of the world, which happens every 2 km of travel, and both were beside a squad.
- Re-centring moved each soldier 2 km. Godot treated that as a walk and tested the soldier's next step against everything along the way, 60 to 135 ms each. Walking bodies are now teleported in the physics server.
- Hidden distant landscapes now follow a tick each, and plain collision shapes are no longer searched for scripts.
- Smaller spikes: soldiers arrive one by one, grass is composed on a worker, tree detail is updated in shares, and the tile plan is skipped while nothing changed.
- The Warthog's lamps were purple and lit nothing. They are now white ahead and red behind, with two shadowless beams. The loading warm-up draws every material under a beam as well.

## Evidence

Godot 4.5.1, i5-10210U, Intel UHD, one Godot process for rendered runs, 1366x768, copied profile. Player files unchanged in every run.

| Check | Result |
| --- | --- |
| Forced 2 km re-centring beside a squad | Longest frame 440 to 750 ms before, 102 to 128 ms after. Soldiers' share about 600 ms to 1 ms |
| Drive past a fighting squad across a real re-centring | Two frames of 178 and 134 ms. Otherwise nothing above 90 ms. 29.9 fps, slowest 5 s 24.7 |
| Squad arriving | Longest frame 72 ms |
| check_origin_teleport.gd | Pass. Slowest step 9.3 ms swept, 0.05 ms teleported |
| check_headlights.gd | Pass. Cost 0.4 to 2.1 ms, longest frame around switching on 36 ms |

Single runs. These also pass: test_floating_origin, check_valley, check_warthog_setups, check_dynamic_tactics, check_patrol_replan, check_rebuild_aliens, check_ai_crates, check_rebuild_rex_impacts, check_performance_physics, check_stream_cache_revisit, check_rocket_blasts, check_corridor_scenery, check_landscape_boulders. The three rebuild and crate checks need a window. check_wilderness_forest_mix did not run: it needs its four copied layouts. [Pictures](../terrain/tatra-valley/headlights.jpg).

## Status

- Implemented — Teleport, spread loading work, headlights and warm-up.
- Tested — The table above.
- Visual — Headlights at night from the driver's camera, front and rear.
- Player approval — Heavy ride accepted for now. The rest is pending.

Not tested: headlights in rain or fog, or in the other landscapes. Frames of 60 to 80 ms still occur while driving. The beams pass through rocks because they cast no shadows.

## Next

Ask whether the freeze is gone in play. The first start after this change prepares more shaders and took about a minute longer once. Rollback: revert this commit.

## Departments

- architecture | checked | Status and file ownership updated.
- environment | checked | Grass composed on a worker, tree detail in shares. Same result on screen.
- intelligence | updated | Gradual squad arrival described.
- operations | checked | Turns gradual arrival on for the playable scene.
- physics | updated | Headlights described.
- qa | checked | Three checks added to validation.
- rendering | checked | Lamp shader and extra warm-up samples.
- ui | checked | H key and briefing.
- world | updated | Teleport rule for re-centring described.
