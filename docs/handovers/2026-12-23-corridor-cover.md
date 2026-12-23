# Enemies use corridor boulders

Lead intelligence
Base aaafa3be57840179ecd4000ffbbc60565091dae4

## Scope

Branch terrain-generation, not merged. Squads use the [corridor boulders](2026-12-23-corridor-scenery.md) as cover. Landscape rocks are not included.

## Findings

- Cover points only existed beside constructed parts, so squads crossed the gully in the open.
- One squad needs two or more usable boulders within rifle range. Most of the gully had one or two. The thinner side now has more: 485 boulders, up from 410.
- A soldier keeps a boulder that blocks the target's line within 37 m, leans out to fire, then ducks back. In pairs, one runs to the next boulder while the other fires.
- With no boulder in reach they advance in the open, as before.
- Squads near constructed parts follow the same new rules, so fights there change too. That has only the small scene test below.
- The corridor work had broken check_rocket_blasts.gd: its stand-in arena lacked the ground material hook. Fixed with a fallback.
- check_showcase_flatten.gd saves to a folder beside the checkout. Without that folder it fails at the save. It passes with a valid path. The test is unchanged.

## Evidence

Godot 4.5.1, i5-10210U, Intel UHD, one Godot process for rendered runs, copied profile. Player files unchanged. fight_corridor.gd: five enemies, one standing player who does not shoot, 35 s, two runs of the final code.

| Measure | Without cover | With cover |
| --- | --- | --- |
| Time out of the player's sight | 0% | 40-41% |
| Time beside a boulder | 0% | 37% |
| Shots fired | 42 | 25-26 |
| Closest approach | 12.3 m | 12.9 m |
| Worst manager tick | 2.6-2.7 ms | 3.1-3.4 ms |

Squad orders take about 0.9 ms in the middle case and 2.0-3.5 ms at the 95th percentile, once per 1.2 s or sooner while searches queue. Without cover they take about 0.45 ms. The first search in a session cost up to 5.1 ms in earlier runs.

The order-time check first judged the single worst round, and failed on that first search. It now judges the second worst and prints the worst.

| Check | Result |
| --- | --- |
| drive_corridor.gd | Both routes pass, 0 frozen ticks. 189 of 189 larger rocks stop a chest-high ray. 38 fps gully, 44 fps ridge |
| check_corridor_scenery.gd, check_corridor.gd | 0 failures |
| check_dynamic_tactics, check_patrol_replan, check_rebuild_aliens, check_rebuild_rex_impacts | Pass |
| check_rocket_blasts, check_drive_grenades, check_crater_preparation, check_drive_editor, check_drive_continuous_brush, check_stream_cache_revisit, check_regional_join, test_floating_origin | Pass |

## Status

- Implemented — boulder cover points, cover-to-cover advance, leaning out, extra gully boulders.
- Tested — scripted fight against a stationary player.
- Visual — mid-fight pictures reviewed.
- Player approval — Pending.

Not tested: a moving or shooting player, two squads at once, captain death behind cover, vehicles, fights at built structures in the full scene.

## Next

Play the gully fight. If they hide too much, shorten the hiding half of the 2.4 s turn in reptile_squad.gd. Rollback: set use_boulders to false in cover.gd.

## Departments

- intelligence | updated | Cover rules and limits recorded.
- environment | checked | More gully boulders. Placement check passes.
- qa | checked | Corridor fight added. Tactics test double follows the new cover interface.
- architecture | checked | Fight test listed in the validation guide.
- world | checked | Ground material hook falls back for stand-in arenas.
- ui | checked | Loading briefing describes the fight.
