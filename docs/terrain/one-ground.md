# One ground

Inventory of the coordinate and mesh systems in the running game, and a proposal to settle on one. Proposed 2026-12-25. Step 1 was built the same day at the player's request, see [the record](../handovers/2026-12-25-distant-ground.md). The table describes the state before it. The other steps are not agreed yet.

## What runs today

| Job | Systems | Problem |
| --- | --- | --- |
| Position | Ring metres (arc, height, lateral) in [ring_frame](../../game/world/ring_frame.gd) and again in [terrain_drive_ring](../../game/world/terrain_drive_ring.gd). Saves use them. A moving origin keeps drawing precise | The formula exists twice. Tile meshes store distances from home: 0.3 mm of error at the home map's edge, 16 mm by 750 km |
| Distant heights | Streamed ground reads the detailed home map and counts from the home start (119 m). Distant ground beyond 8 km reads a small copy and uses real altitude | The small copy is stretched, so hills are up to 6 km out of place, and it sits 119 m higher. West of 17 km it shows another real place. The nearest tower's foot is 78 m above the ground. Curvature plays no part. [Measurements](../handovers/2026-12-25-far-ground-cause.md) |
| Height | Home map, corridor and valley share one source and own whole 200 m tiles. Four landscapes keep their own 25 m grid. Distant ground reads a coarser copy of the maps | Distant ground does not know the corridor or the valley |
| Near mesh | 200 m tiles, 8 m cells, with simpler levels made by Godot. Loaded to 1.6 km | None found. Home, corridor and valley all use it |
| Dug or raised ground | 2 m cells in tiles, 1.25 m cells in landscapes. Two journals, one recipe and one mesher | Loses its simpler levels. Beyond 220 m the change is not drawn unless levels are built by hand |
| Distant mesh | 128 m cells within 8 km of home, about 1 by 3 km cells elsewhere, and a separate 40 m mesh for the valley | The ring is one mesh of 219,000 triangles, drawn whole. Hiding it saved 3.5 ms of 22.4 looking along the ring and 4.8 ms of 15.8 looking up |

Only older scenes use the 256 m workshop levels, the 32 m chunks, the SDF arenas and the morphing quadtree. The [terrain decisions](../../.decisions/terrain.md) still call the quadtree active, and the [substrate note](substrate.md) still describes 128 m tiles on a 2,000 km ring.

## Proposal

1. **Position.** Ring metres everywhere, one formula. Each tile stores its mesh from its own corner.
2. **Zero height.** The streamed ground's: ring metres above the floor, less the home start. Saved edits depend on it, so distant ground moves to match. Curvature is applied afterwards, in one place. Small maps are read at their true size.
3. **Height.** One source answers for every place. A region owns whole 200 m tiles, as the corridor and valley do. Distant ground asks the same source.
4. **Cells.** 2 m where ground is changed, 8 m where you can walk, 40 m for the distant view of a region, coarser beyond. Each divides the next or the tile.
5. **Distant ring.** Cut into sections, so only those in view are drawn.
6. **Changed ground.** Keeps simpler levels automatically, so craters and hills stay visible.
7. **Proof.** [check_terrain_meshes](../../game/benchmarks/check_terrain_meshes.gd) holds the accepted numbers in one file. A change to any of them must be deliberate.

## Order

1. Built. Items 2, 3 and 5 for the distant ground. This puts the towers on the ground.
2. Built. The valley's distant mesh is a tool any region can use, drawn out to 45 km.
3. Built. The Dolomites stand around the nearest tower, from real elevation, made like the Tatra valley.
4. Item 6, then item 1 for tiles beyond the home map.
5. Landscapes become regions. Last, because their saved edits are tied to the present meshes and need a tested conversion.

Steps 1 to 4 leave saved edits alone.
