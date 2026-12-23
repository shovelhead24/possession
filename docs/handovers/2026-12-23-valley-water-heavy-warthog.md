# Valley water and grass, heavy Warthog, false ground

Lead world
Base 320962c545b4eedce8d564237b46e9f8ff5d904b

## Scope

Branch terrain-generation, not merged. After driving the Tatra valley the player liked the look, asked for grass and water, and reported a Warthog that bounced all over the place and slope polygons that could be fallen through. Unnatural tree sway was noted and set aside by the player.

## Findings

- False ground: the distant 40 m mesh was still drawn in a 12 m strip inside every loaded tile's edge. It bridged gullies, up to 17.5 m above the real slope. It now overlaps only beside tiles that are not loaded.
- Bouncing: the player's setup was stiff and strongly damped on an 800 kg body. Undamped bump stops also threw it back up after a landing. Earlier setups found on disk (October to December) did not ride the steepest test line better.
- The heavy ride weighs 2,400 kg, damps bumps less than rebound, cushions the bump stop and levels itself in the air. Engine, brakes and tyres scale with weight.
- Two earlier good setups were lost because the menu keeps only one. It now has three slots that nothing else writes.
- Water: the bake carves a tarn, 9.8 km of river and a lake. The track did not move. 452 trees and 28 boulders were removed for them.
- Grass: the painted cards read as weeds here, so tufts are solid blades with no transparency.

## Evidence

Godot 4.5.1, i5-10210U, Intel UHD, one Godot process for rendered runs, 1366x768, copied profile. Player files unchanged in every run.

| Check | Result |
| --- | --- |
| Ride, 42 degree gullies, 22 m/s, seven lines | Finished: player's setup 3, heavy 7. Vertical shaking 2.66 g to 1.86 g, median worst knock 48 g to 33 g |
| Ride, 25 degree slopes, 22 m/s | Finished: 6 and 7. Shaking 1.71 g to 0.97 g |
| Ride, valley floor, 32 m/s | Finished: 7 and 7. Shaking 0.29 g to 0.25 g |
| False ground | Old rule covered 3.05% of the near picture at the worst spot found, new rule 0.00% |
| check_valley.gd | Pass. River never rises, at least 0.52 m deep, 47 m or more from the track, level with both lakes |
| check_warthog_setups.gd | Pass |
| Drive, middle 2 km | 82 s, 0 frozen ticks, 30.8 fps, slowest 5 s 24.8 |
| Cost in the valley | Grass 2.1 ms, water none measurable |

The ride test is a simulated Warthog on real valley ground, not the player's driving. Its worst knocks are still large. These also pass: check_performance_physics, check_corridor, check_corridor_scenery, check_landscape_boulders, check_regional_join, check_wilderness_edit_columns, check_stream_cache_revisit, check_dynamic_tactics, check_rocket_blasts. [Pictures](../terrain/tatra-valley/water.jpg).

## Status

- Implemented — Rides, setup slots, shared Warthog tuning, river, lakes, grass and the overlap rule.
- Tested — The table above.
- Visual — Daylight water and grass views, the false ground spot and the Ride page.
- Player approval — Valley look approved before water and grass. The rest is pending.

Not tested: water and grass at night or in weather, sculpting beside water, fights in the valley, a full-length drive with the heavy ride, frame rate against main.

## Next

Ask how the heavy ride feels. The player's own profile keeps its old setup until they press Heavy ride. Tree sway is still to do. Rollback: press Original ride, or remove the water and grass lines in wilderness_valley.gd and restore the previous bake.

## Departments

- art | checked | Valley height grid and picture rebaked. No new models.
- architecture | checked | Decision added for water in the bake. Status updated.
- environment | updated | River, lakes and grass described.
- physics | updated | Rides, weight scaling and the comparison test described.
- qa | checked | Two checks and two drive options added to validation.
- rendering | checked | Two small shaders. The far valley shader has a new overlap rule.
- tools | checked | The bake carves water after placing scenery.
- ui | checked | Ride page, slots and briefing.
- world | checked | Valley tiles rebuilt from the new bake. Other regions untouched.
