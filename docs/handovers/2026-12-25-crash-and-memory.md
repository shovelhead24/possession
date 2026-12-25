# A crash in play, a crash on closing, and a slow session

Lead qa
Base 68572494cd30837ab9a96ba6ce208b9a86bc2175

## Scope

Branch terrain-generation, not merged. The player reported a terrible frame rate. Their next session ran well but ended in a hard crash. This follows [the lost controls](2026-12-25-nothing-dropped.md).

## Findings

- Slow session: 3 to 9 FPS, against 40 the day before. The same version ran at 27 to 45 FPS in tests, including after a wait on the briefing. The laptop has 7.6 GB. The game reserves about 4.3 GB, and other programs took about 4.2 GB. In the next, recorded session the game had 165 to 700 MB in physical memory, started at 19 to 30 FPS and settled near 40. Memory pressure is the likely cause, not a proven one.
- Crash on closing: squads arrived through a function that waited between soldiers. Closing the game during that wait crashed Godot every time. The previous handover called this open and harmless. It now has a cause and a fix: arrivals are a plain list.
- Crash in play, after 28 minutes: the log names only a harmless line in vehicle_menu.gd, which suggests memory damaged earlier. The cause is not proven. It may or may not be the arrival code.
- Holding a movement key while a gully fight loaded flew the view away from the ground it was waiting for. After a minute the player was left without a body. Found by random play and fixed.

## Evidence

Godot 4.5.1, i5-10210U, Intel UHD, 1366x768, one full scene at a time, copied profile, player files unchanged.

- Closing during an arrival: crashed before, closes cleanly now, in two scripts. check_creatures.gd now ends that way.
- random_play.gd (new): two sessions of ten minutes, about 2,100 actions, no crash and no script error.
- 40 gully fights in a row with deaths did not crash even before the fix.
- check_creatures, check_enemy_ghosts and the small reptile check pass.

## Status

- Implemented — New arrival code, the view held still while a place loads.
- Tested — As above. The crash in play has not been reproduced.
- Visual — Nothing to see.
- Player approval — Pending.

## Next

Start the player's game with `--disable-crash-handler`, so Windows keeps a crash file in %LOCALAPPDATA%\CrashDumps. Then cut memory use: about 2.4 GB of it is graphics memory. Rollback: revert this commit.

## Departments

- architecture | checked | No boundary changed.
- intelligence | updated | Squad arrival.
- qa | updated | Random play, closing during an arrival.
