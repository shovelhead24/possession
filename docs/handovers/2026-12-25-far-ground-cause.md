# Why distant ground disagrees with the ground you reach

Lead world
Base 43bbc92342326593a2d52cdfa1a34cee267247ca

## Scope

Branch terrain-generation. The player asked whether the ring's curvature causes the height conflict, and whether distant ground is the more accurate one. Corrects the explanation in [the ground inventory](2026-12-25-tower-haze-one-ground.md).

## Findings

- Not curvature. Both heights are measured from the ring's floor, so it cancels. At 25 km the ring drops 654 m from a flat line and the median gap was 151 m. The gap does not grow with distance.
- Main cause: the small copy of the home map is the wrong size. [The export](../../tools/dem/export_to_game.py) averages 7 by 7 pixels, which covers 3,584 of 3,840, and the game stretches the result over all of it. At the nearest tower the hills are 4.4 km out of place one way and 3.9 km the other. 28 maps have a side that is not a multiple of 512. Pictures of the ground are not affected, so distant hills do not match their own picture.
- Second: a fixed 119 m, the height of the home start.
- Third: west of about 17 km distant ground shows Lofoten, though home ground can be driven there out to 41 km.

## Evidence

- Gap measured at twelve places from 40 km west to 47 km east.
- The small home map equals the top left 3,584 pixels averaged by 7 within 0.12 m. Read at its true size it matches the detailed map within 1.1 m for 90% of points.

## Status

- Implemented — Written plan corrected. No code or ground changed.
- Tested — Measurements only.
- Visual — Not run.
- Player approval — Pending.

## Next

Step 1 of [one ground](../terrain/one-ground.md), if the player agrees. Read the small maps at their true size. Do not rewrite the files: they are shared with another checkout. Rollback: revert this commit.

## Departments

- world | checked | The brief already names the disagreement and links the plan.
- architecture | checked | Still a proposal.
