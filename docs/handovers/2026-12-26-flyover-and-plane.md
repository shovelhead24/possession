# Fifty kilometres to fly over, and a plane

Lead world
Base 9ef2354c8a55b8a64e9f5f5ba2c41469e05a6268

## Scope

Branch terrain-generation. The player asked for a test stretch of ring good enough to fly over, before doing the whole ring, and then for a plane.

## Findings

- [The bake](../../tools/terrain-lab/bake_flyover.py) writes 16 pages of 12.5 km from the elevation and photo data already on disk, arcs 25,000 to 75,000 at full width: heights every 31 m, photo every 16 m, 3.7 MB in all. The whole ring at this quality would be about 220 MB. The Tatra and Dolomites bakes are untouched.
- [The loader](../../game/world/flyover_ground.gd) reads pages within 42 km, drops them past 48 km and draws finer blocks nearer the camera, shifting between shapes without a step. It replaces the old distant ground where a page is up, and is the ground you stand on past Cork's last driving tile at arc 48,600.
- Heights at that join differ by 0.34 m on average and 2.2 m at worst, because the grids differ. A curtain hides the gap and the solid ground slopes across it.
- Compatibility shaders receive stored, not linear, picture values. Fixed brightness constants measured offline are wrong there; [the shader](../../game/world/flyover_ground.gdshader) divides by each picture's own average.
- [The plane](../../game/world/plane_vehicle.gd) is a new vehicle kind on the Ghost's base. It uses the height map where no solid ground has loaded, so it never waits for tiles. High or fast flight pauses driving tile generation.

## Evidence

Godot 4.5.1, Intel UHD, 1366x768, one full scene at a time, copied profile, player files unchanged. Boosted flight for 30 s at about 250 m/s: 19.9 ms mean, 26.5 ms 99th percentile, 58.6 ms worst. Landing at arc 54,480, getting out, getting in and taking off worked. The Warthog crossed the join at 100 km/h with its wheels on the ground. [The new check](../../game/benchmarks/check_flyover.gd) passes, as do menu, hover, hover input, controller, vehicle model and physics, on foot, handbrake, slider, actor data, regional join, corridor, valley, Dolomites and landmark checks.

## Status

- Implemented — All of the above.
- Tested — As above. Placing a plane from the F1 editor and enemies shooting at one were not tried in the game.
- Visual — Still pictures only. No trees, grass blades or buildings on the new ground, and a visible colour change at the join.
- Player approval — Pending.

## Next

Fly it, then decide on the rest of the ring. Rollback: revert this commit.

## Departments

- world | updated | New ground, loader and join.
- rendering | updated | New ground shader, added to the warm-up.
- physics | updated | Plane flight; other vehicles unchanged.
- art | updated | Plane model from shapes; 16 baked pages.
- ui | updated | Fly buttons, plane readout, tuning page and briefing.
- tools | updated | Bake script, plane in the F1 list.
- qa | updated | check_flyover.gd added.
- architecture | updated | The demo scene creates the new ground; file map extended.
- combat | updated | Plane strength in vehicle damage; no getting out in the air.
