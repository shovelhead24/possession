# Weathered Tatra valley

Lead world
Base 6f4b62f12178b49092875b271e0ec371cc42638b

## Scope

Branch terrain-generation, not merged. The player asked how to combine the procedural weathering with the map data, or whether to abandon the maps, and chose a playable valley from the Tatra elevation. It stands on an empty part of the ring: arc 33,600 to 42,400, lateral 3,800 to 15,200.

## Findings

- The home map is among the flatter of 39 on disk: 128 m median relief in 4.8 km squares, against 1,224 m in the Dolomites and 383 m around the Tatras. The gully filter follows slope, so it changes almost nothing there. [Comparison of eight options](../terrain/tatra-valley/options.jpg).
- The valley is Javorová dolina: a flat glacial floor, 1,000 m walls and an open northern mouth. [Plan](../terrain/tatra-valley/plan.jpg).
- A Python bake makes the 8 m height grid, a slope, gully and track picture, and tree and boulder places (6.7 MB together). It fits a 9.1 km track that climbs 530 m, then keeps weathering away from it.
- Weathering is stronger than in the lab. Grass follows gully floors and rock shows on spurs.
- Mountains beyond the streamed tiles use a 40 m mesh lit from the 8 m slope picture, and give way to loaded tiles. They are drawn within 16 km. Drawn from autumn they cost about 3 fps and could not be seen through haze.
- The landing tool would have put a player on the backdrop below the valley. It now loads the valley tile.

## Evidence

Godot 4.5.1, i5-10210U, Intel UHD, one Godot process for rendered runs, 1366x768, copied profile. Player files unchanged in every run.

| Check | Result |
| --- | --- |
| check_valley.gd | Pass. Border with home ground 0.0000 m, tile seams 0.001 m. Track climbs at most 10.8 degrees. Nearest solid 8.4 m from its centre. Crater 3.9 m deep |
| Tile build | 0.08 to 0.13 s, then 3 ms from disk |
| Warthog up | 338 s, 0 frozen ticks, 31.7 fps, slowest 5 s 25.1 |
| Warthog down | 338 s, 0 frozen ticks, 33.3 fps, slowest 5 s 25.5 |
| Menu button | Warthog on the track in 1 to 3 s |
| Cost in the valley | Trees 3.3 ms, near ground 3.6 ms, mountains 1.0 ms, boulders none measurable |
| Cost at the autumn landing | 0.2 ms |

The driver aims ahead and cut corners by up to 32 m from the track line. A first visit builds about a minute of tiles, nearest first. Loading takes about 0.9 s longer.

These pass: check_corridor, check_corridor_scenery, check_landscape_boulders, check_regional_join, check_stream_cache_revisit, check_wilderness_edit_columns, check_dynamic_tactics, check_rocket_blasts. [Pictures](../terrain/tatra-valley/views.jpg).

## Status

- Implemented — Bake, height source, far view, ground material, scenery, two viewpoints and a drive button.
- Tested — Geometry, one crater in memory, both drives, frame cost.
- Visual — Seven daylight views reviewed.
- Player approval — Pending.

Not tested: walking or driving off the track, fights, sculpting and saving there, clicking a landing place in the valley, night and weather, memory over a long session, frame rate against main.

## Next

Ask the player about the look and the drive. There is no river yet, though the real valley has one. The elevation comes from Terrarium tiles: add its attribution to the credits before release. Rollback: remove the valley lines in wilderness_demo.gd. Saves need no change unless edits were made in the valley.

## Departments

- art | checked | Boulder shapes, trees and ground textures are reused. No new models.
- architecture | checked | The height source accepts several regions. Status, roadmap and decisions updated.
- environment | updated | Valley scenery comes from the bake. The corridor builder accepts another plan.
- intelligence | checked | Cover reads valley boulders. No fight tested there.
- qa | checked | Geometry check and drive added to validation.
- rendering | checked | Valley ground derives from the landscape shader, with a far variant.
- tools | checked | New bake beside the terrain lab. It only reads the elevation folder.
- ui | checked | Briefing, two viewpoints and a drive button.
- world | updated | Valley ownership, bake and checks described.
