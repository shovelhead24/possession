# Plasma bolt light

Lead rendering
Base ea1c19c606dcdccf17e27e66b40973f80648718d

## Scope

Branch terrain-generation, not merged. The player asked for lighting on plasma bolts from both sides before trying the [rocket squad](2026-12-23-enemy-rocket-squad.md).

## Findings

- bolt_lights.gd shares six shadowless lamps among the bolts nearest the camera, up to 90 m away. The last lamp dims before it changes hands.
- The player's light is blue, riflemen's green and the captain's red. Bolts also flash where they strike.
- The player's light is bluer than the bolt. Matching the bolt lit the brown grass green, like the enemy's, and a paler blue lit it grey.
- Damage, speed and hit rules are unchanged. bolts.gd gained one signal for strikes.

## Evidence

Godot 4.5.1, i5-10210U, Intel UHD, 1366x768, one process, copied profile, player files unchanged.

- check_bolt_lights.gd: 0 failures headless and 0 in three full runs. The colour was changed between runs.
- Frame cost with five lamps on, against none, in three runs: day -0.4, 0.6 and 2.1 ms; dusk 2.7, 0.8 and 1.1; night 1.5, 0.4 and 2.1. Frames were about 24 to 30 ms.
- Worst frame around the first light: 61, 30 and 58 ms.
- check_enemy_weapons, check_rocket_blasts, check_rebuild_aliens, check_rebuild_rex_impacts and check_plasma_origin pass. The last three need a window.

## Status

- Implemented — Lamps, strike flash, briefing text.
- Tested — The checks above. Not tested: a fight by day with a player who shoots back, or a view full of forest.
- Visual — Day, dusk, night and live night fight pictures reviewed.
- Player approval — Pending.

Limits:

- The held weapon is drawn in its own world, so bolts do not light it.
- Lamps have no shadows, so light can show through a thin rock or wall.
- Rockets do not cast this light. Only the plasma weapons do.
- Enemy bolts are still drawn as small squares, which shows close up.
- The rocket squad still awaits the player's verdict.

## Next

Play a gully fight. Brightness, reach and the player's colour are constants at the top of bolt_lights.gd. Rollback: revert this commit.

## Departments

- architecture | checked | Scene adds the light node. Status updated.
- combat | checked | One new signal when an enemy bolt strikes. Damage unchanged.
- qa | checked | New check listed in the validation guide.
- rendering | updated | Bolt light rules and check.
- ui | checked | Briefing mentions the light.
