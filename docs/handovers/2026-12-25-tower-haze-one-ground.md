# Tower haze, ground inventory and golden test

Lead world
Base 9be504924f1914abcded0cb2a7d2240a9f977725

## Scope

Branch terrain-generation, not merged. The player saw an odd change in the towers' haze between day and night, asked for terrain around the nearest tower made like the Tatra valley, asked how to check that the detail levels work, and wants the competing coordinate and mesh systems settled first.

## Findings

- Towers were never told the day cycle is on. The ring behind a far tower takes the light of its own place, the tower took the player's, so they parted at dusk and dawn. They also copied the air colour four times a second. The nearest tower showed no jump in a frame-by-frame test, so this may not be all the player saw.
- Tatra ground uses the same tiles and simpler levels as home and the corridor. Its mountains beyond the tiles are a separate 40 m mesh.
- Distant ground past 8 km has another zero height: about 80 m too high at the nearest tower, whose foot is 78 m above the ground there.
- The far ring is one mesh of 219,000 triangles and costs more than expected: 3.5 to 4.8 ms a frame.
- The inventory and proposal are in [one ground](../terrain/one-ground.md).

## Evidence

Godot 4.5.1, Intel UHD, 1366x768, one full scene at a time, copied profile, player files unchanged.

- Two towers pictured at six hours, old against new. The farther one now fades with the ring.
- check_terrain_meshes passes in 6 s with tiles cached. Five kinds of ground: mesh on its height source within 2 mm, no steps between tiles, every simpler level keeps the tile's edge.
- Frame cost by hiding parts in turn, middle of three rounds, two views from the start.

## Status

- Implemented — Tower haze. Golden test. No ground was changed.
- Tested — As above.
- Visual — Still pictures.
- Player approval — Pending, for the towers and for the proposal.

## Next

Agree the proposal, then its first step. Terrain at the tower follows. Also asked for: the cloud pattern across the far ring repeats and stands still. Rollback: revert this commit.

## Departments

- world | updated | Points to the inventory and the golden test.
- environment | checked | Towers keep their places.
- rendering | checked | Towers follow the existing haze rule.
- qa | checked | Golden test added to validation.
- architecture | checked | Proposal only, no decision changed.
- ui | checked | Briefing only.
