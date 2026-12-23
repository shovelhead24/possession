# Squads use landscape rocks

Lead intelligence
Base dea9be6dd8020ef0838dd16ac256c41b86d2b9a0

## Scope

Branch terrain-generation, not merged. Extends [corridor cover](2026-12-23-corridor-cover.md) to the rocks in the autumn, alpine, pass and lake landscapes. No rocks were added or moved.

## Findings

- Landscape rocks are solid scaled spheres, half buried. The visible half decides whether one counts. The corridor and landscapes supply 1,000 usable rocks together.
- Supply is the limit. Only 1 of the player's 13 squads has a usable rock within 37 m, so the current layout changes little. Sampled ground with two or more rocks within 35 m: autumn 1.5%, alpine, pass and lake 0.2 to 0.3%, before the size filter.
- Leaning out was broken by the 1.4 m arrival distance: short leans never happened. The gully version had the same fault. Leans and returns now stop within 0.35 m and skip the route grid.
- A runner with nowhere better to go stood behind its rock without firing. It now fights from there.
- Some rocks give no shot from either side. In the lake test two soldiers hid behind such rocks for the whole fight. They now leave. Removing this rule fails that test.
- These fixes also change the gully fight after the player approved it: more leaning, 30 shots where the approved version fired 25 to 26.

## Evidence

Godot 4.5.1, i5-10210U, Intel UHD, one Godot process for rendered runs, copied profile. Player files unchanged. fight_corridor.gd: five enemies, one standing player who does not shoot, 35 s, one run each of the final code, at the best rocks each landscape has. All checks pass. Values are without and with rock cover.

| Place | Hidden from player | Beside a rock | Moves in and out | Shots |
| --- | --- | --- | --- | --- |
| Gully | 0 / 30% | 0 / 41% | 0 / 25 | 42 / 30 |
| Autumn | 62 / 84% | 12 / 51% | 5 / 25 | 27 / 17 |
| Alpine | 39 / 67% | 17 / 51% | 11 / 6 | 43 / 24 |
| Pass | 3 / 32% | 13 / 54% | 2 / 24 | 42 / 31 |
| Lake | 55 / 85% | 22 / 53% | 4 / 28 | 32 / 17 |

Worst manager tick 3.0 to 3.5 ms. Worst repeating order round 2.0 to 3.5 ms, first-use spike up to 4.2 ms.

A crater removes an autumn rock from cover and undo restores it, in memory. These also pass: check_dynamic_tactics, check_patrol_replan, check_rebuild_aliens, check_rebuild_rex_impacts, check_rocket_blasts, check_corridor, check_corridor_scenery.

## Status

- Implemented — Landscape rocks as cover, precise leaning, leaving rocks with no shot.
- Tested — Scripted fights in all five places, crater and undo.
- Visual — One autumn picture, taken before the leaning fix.
- Player approval — Pending, including the changed gully fight.

Not tested: a moving or shooting player, two squads at once, captain death behind cover, vehicles. Frame rate was not measured. Nothing drawn was added.

## Next

Decide whether to add boulder groups to the landscapes, or move squads to existing rocks. Added groups should stand up at load like the corridor boulders, because rebaking a landscape would reject saved landscape edits. Rollback: revert this commit.

## Departments

- intelligence | updated | Cover sources and supply limit recorded.
- architecture | checked | Status, roadmap and decision updated.
- environment | checked | Landscape rocks unchanged. Unused corridor helper removed.
- qa | checked | Fight test covers landscapes, craters and squad supply.
- ui | checked | Loading briefing describes the autumn fight.
- world | checked | Wilderness gathers cover rocks after the corridor loads.
