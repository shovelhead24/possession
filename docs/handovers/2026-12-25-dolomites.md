# The Dolomites round the nearest tower, and small fixes

Lead world
Base 3b2e06500ff575eaf1b3b68b99270727396d7aba

## Scope

Branch terrain-generation. The player asked for real Dolomites terrain round the nearest tower and, before it, a movable first-person camera and Warthog centre of mass, four times faster flying with Shift, and grass loading twice as far ahead while driving, dissolving in. During the work they asked for sliders that are picked first and adjusted with the menu out of the way, and for rock that does not visibly repeat.

## Findings

- [The bake](../../tools/terrain-lab/bake_valley.py) now takes a place. The Tatra output is byte-identical. The Dolomites use the Ansiei valley under the Marmarole, 11 km from the Tre Cime, with a level pad for the tower, a 10 km road through, a river, two lakes, 6,871 trees and rock that steps into ledges.
- [wilderness_valley](../../game/world/wilderness_valley.gd) serves any baked region. Its far view has a second, coarser level from 16 to 45 km.
- The tower in the Dolomites is solid. The other three cannot be reached and are not.
- Distant ground well inside a mountain region lies 18 m low. Its gullies are narrower than the grid that finds the lowest ground.
- The visible repeat on walls was not the rock picture but a 512 m stain pattern laid on from above, which ran down walls in stripes. It now lies on each face. Both are turned and shifted from place to place. This is the landscapes' own shader, so it applies there too. Rock is no longer read where none shows.
- Per-patch shader values run out at a few hundred patches in this renderer. New grass shares fading materials by time of arrival instead. It dissolves blade by blade; painted grass dithers by pixel.
- The centre of mass sits in F5, Balance, so saved setups and every Warthog share it.

## Evidence

Godot 4.5.1, Intel UHD, 1366x768, one full scene at a time, copied profile, player files unchanged.

- Scripted 25 m/s drives in both valleys: grass shown to about 130 m ahead, was 70, no patches waiting. Frames 32 to 36 ms in the Tatra valley and 36 to 39 in the Dolomites. Turning grass off changed frames by -5 to 3 ms, so its cost is within the noise.
- New rock against old: 1.3 ms more facing a wall, 2 to 3 ms in the Tatra views, no clear change over the valley floor.
- Region, golden, regional join, corridor scenery, tower site, slider, Warthog setup, corridor, painted grass and game menu checks pass. The painted grass check saved to a folder that does not exist and lacked two stand-ins; both are repaired. The golden numbers changed only at the tower and gained the Dolomites.

## Status

- Implemented — All of the above.
- Tested — As above. Camera sliders were tried in the game on foot, driving and on the gun.
- Visual — Still pictures from twelve places and two drives.
- Player approval — Pending.

## Next

Play it. Loading time and memory with two mountain regions deserve a look on the player's machine. Rollback: revert this commit. New tile caches are separate and harmless.

## Departments

- world | updated | Dolomites region, distant ground lower inside mountains.
- environment | updated | Grass reaches further ahead and dissolves in.
- rendering | checked | Scattered rock and stains, coarser far view.
- physics | checked | Centre of mass sliders, solid tower.
- ui | checked | Sliders are picked first. Camera sliders. Decision recorded.
- tools | checked | Bake takes a place, faster editor flight.
- qa | checked | New slider check, golden and region checks extended.
- art | checked | No models changed.
- combat | checked | Gunner camera only.
- architecture | checked | One ground steps 2 and 3 built.
- intelligence | checked | Enemies use Dolomites boulders as cover.
