# Boulder groups around the landscape squads

Lead environment
Base 90f9b54cd1d2d0f286557af37a328328e0b27135

## Scope

Branch terrain-generation, not merged. The player asked for boulder groups after [landscape cover](2026-12-23-landscape-cover.md) found too few rocks. 233 boulders now stand around the 13 authored squads in autumn and alpine. Pass and lake have no squads and are unchanged.

## Findings

- Placement is seeded, in six fixed areas. It does not read the actor file: moving a squad does not move boulders, and a squad placed elsewhere gets none.
- Boulders are children of the landscape, added at load. The landscape editor treats them like baked rocks, so craters and undo work. Landscape scenes, their hashes and saved edits are untouched. Saved landscape edits clear boulders they overlap.
- Kept clear: trees and baked rocks by 0.6 m, crates, parked vehicles, the landing, the tyre track, water and slopes above 24 degrees.
- Water lies 47 m above each landscape base. A first cutoff of 53 m left one alpine squad with a single rock.
- Loading takes about 0.3 s longer.

## Evidence

Godot 4.5.1, i5-10210U, Intel UHD, one Godot process for rendered runs, copied profile. Player files unchanged.

Usable rocks within 37 m of each squad: 3 to 6. Before, 12 of 13 had none.

Frame rate from a fixed raised view, boulders shown and hidden in alternating 3 s periods, 1366x768:

| Squad | Boulders in view | Shown | Hidden |
| --- | --- | --- | --- |
| 10106, 9301 | 22 | 29.7 | 29.1 |
| 11336, 9427 | 42 | 25.2 | 25.6 |
| 16519, 10309 | 15 | 41.3 | 40.8 |

No measurable cost. Two earlier measurements were discarded: the camera had not moved and few boulders were visible.

Fights with fight_corridor.gd, one run each, squad at its authored place, standing player 45 m away. Values are with squads ignoring rocks, then using them.

| Squad | Beside a boulder | Hidden from player | Shots | Checks |
| --- | --- | --- | --- | --- |
| 10106, 9301 | 1 / 29% | 1 / 20% | 65 / 69 | Fails the 35% beside a boulder check |
| 11336, 9427 | 0 / 53% | 0 / 32% | 70 / 52 | Pass |
| 16519, 10309 | 4 / 45% | 1 / 28% | 67 / 70 | Pass |

The failed check is left as it is. Crates, the landing and slopes limit boulders there. First-use order spike up to 5.7 ms.

A crater removes an added boulder from cover and undo restores it, in memory. These pass: check_landscape_boulders, check_corridor_scenery, check_corridor, check_dynamic_tactics, check_rocket_blasts, and check_showcase_flatten with a valid save path. The rare tree plan has the same counts as before.

[Pictures](../terrain/landscape-boulders/areas.jpg): one area per row, raised and near views.

## Status

- Implemented — Plan, builder, cover link, placement check.
- Tested — Placement, three fights, crater and undo, frame rate at three places.
- Visual — Three areas reviewed.
- Player approval — Pending.

Not tested: driving among the boulders, the other ten squads in a fight, a moving or shooting player, the tyrants near boulders.

## Next

Ask the player about density and driving. Rollback: remove the landscape_boulders line in wilderness_demo.gd.

## Departments

- environment | updated | Boulder areas and how to add one.
- architecture | checked | Status and roadmap updated.
- intelligence | updated | Cover reads added boulders. Supply note updated.
- qa | checked | Placement check added. Fight test takes a position and measures views.
- ui | checked | Loading briefing describes the boulder groups.
- world | checked | Landscape files, hashes and saved edits unchanged.
