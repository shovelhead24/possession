# Player shoved under the ground at the start

Lead operations
Base ec4e7ec66985ea43375b06b8d24e3c2100a4c6ad

## Scope

Branch terrain-generation, not merged. The player started the game after the [friendly soldiers](2026-12-24-friendly-soldiers.md) change and was stuck in the ground at their saved start.

## Findings

- Parked vehicles were created at the scene's origin and then moved. The physics engine only learned of the move later in the tick.
- Just after a start the world shifts so that the player stands at that origin. A new Warthog's box overlapped them for one tick and pushed them 1.245 m down. The ground then held them from both sides.
- The fault is older. Earlier logs show a 9 cm sideways nudge at the same moment. The longer, taller Warthog from the previous change turned it into a shove through the ground.
- New vehicles now report their real place before anything can touch them.
- As a safety net, a player with ground inside their body is lifted back on top.

## Evidence

Godot 4.5.1, i5-10210U, Intel UHD, 1366x768, one full scene at a time, copied profile, player files unchanged.

- The player's saved start on copied files: 1.245 m down on tick 20 before the fix, no movement at all after it.
- check_friendly_soldiers.gd passes. It now creates a Warthog, tank, Ghost and Mongoose with the player at the origin, and pushes the player underground to test the lift.
- check_tree_on_foot, check_impact_sliders and check_rebuild_weapons pass.

## Status

- Implemented — The fix, the lift and their checks.
- Tested — As above. The lift was not tried in tunnels or caves.
- Visual — Not applicable.
- Player approval — Pending.

## Next

The player's verdict on the driver and the Warthog's size. Rollback: revert this commit.

## Departments

- combat | checked | A buried player is lifted back on top.
- operations | checked | Vehicle creation reports its place at once.
- physics | checked | Handling unchanged.
- qa | checked | The soldiers check covers new vehicles and the lift.
