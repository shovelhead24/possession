# Distant ground matches the ground you drive on

Lead world
Base 836ef8a08eaa4036d20db335ff07c1dc69180b1e

## Scope

Branch terrain-generation. The player said "Fix it". Step 1 of [one ground](../terrain/one-ground.md): one height source, one zero height and small maps at their true size for distant ground, the ring in sections, and slopes round the pass and lake landscapes.

## Findings

- Distant ground over the home map now asks the drivable ground's own source, on 256 m cells instead of 1 by 3 km. Round the ring, height counts from the home start.
- Small maps are read at the size they cover. The strip they leave out comes from the full map. Map files are untouched.
- Home ground keeps its own picture and heights to its edge. Lofoten no longer starts inside it.
- Under the valley, the corridor and the landscapes, distant ground takes the lowest height nearby, so it stays beneath their finer views. Landscapes now show as hills before their own model appears at 6.8 km. Until then they wear the farmland picture.
- The pass and lake were stored flush with the old, wrong distant ground. [New slopes](../../game/world/landscape_slopes.gd) join them to the alpine landscape and to home ground. The corridor's file is unchanged because its hash names cached tiles.
- Distant ground within 4 km of the camera is drawn 10 m low, so no sky shows under it at the edge of the loaded tiles. Not near the home map's edge, where it is driven on.
- Travelling to any spot on home ground now waits for its real tiles. Before, only the valley did.

## Evidence

Godot 4.5.1, Intel UHD, 1366x768, one full scene at a time, copied profile, player files unchanged.

- Distant minus real ground at the nearest tower: typically 84 m before, 0.1 m now, 90% within 3 m.
- Tower base 30 m into the ground, as designed. It was 78 m above it.
- Every small map lies on its full map, worst typical error 6.4 m (Dolomites).
- Middle frame of five, old against new: looking up 16.8 to 13.9 ms, along the ring 23.2 to 21.3, from the air at the tower 22.3 to 23.1. Loading time the same.
- New slopes: 29 degrees at the steepest, 14 of 19,190 points over 25. The seam with the corridor is 2 cm at most.
- Golden test, regional join, corridor, valley, scenery, tower sites and game menu checks pass.

## Status

- Implemented — All of the above.
- Tested — As above.
- Visual — Still pictures from fifteen places, eight of them old against new.
- Player approval — Pending.

## Next

A distant view any region can use, then real terrain at the nearest tower. The older scenes keep the stretched maps. Rollback: revert this commit. Tile caches of the new slopes are separate and harmless.

## Departments

- world | updated | Distant ground follows the drivable source.
- environment | checked | Landscapes unchanged, slopes added round two.
- rendering | checked | Ring drawn in sections with the same material.
- physics | checked | Landing on home ground waits for its tiles.
- qa | checked | Golden test covers distant ground and the new slopes.
- architecture | checked | Plan marks step 1 as built.
- ui | checked | Briefing only.
