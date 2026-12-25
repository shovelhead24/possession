# Uneven rock beds, no green stripes, no splodges

Lead world
Base 18c7abca3fcdf3361ec0d3693a774f74c28d4893

## Scope

Branch terrain-generation. The player sent a picture of the Dolomites: green bands across the mountains, brown splodges repeating in the yellow grass, and ledges too uniform in height.

## Findings

- The ledges used two fixed bed heights, 165 and 62 m. [The bake](../../tools/terrain-lab/bake_valley.py) now draws every bed from 55 to 330 m and 18 to 120 m, each with its own strength, on beds that dip and fold. The Tatra output is byte-identical.
- Each level ledge was judged as meadow by its own slope, which painted the bands. [The region material](../../game/world/wilderness_valley.gd) now judges a ledge by the wall it is on, and grass holds in scattered patches. Only stepped regions use this.
- The splodges were bare earth and straw patches 12 to 40 m wide. [The ground shader](../../game/world/showcase_terrain.gdshader) keeps them near the player and lets broad patches take over from 120 to 700 m.
- The seam check compared edge points by exact centimetre and tripped on a corner cut twice, 1 cm apart. It now looks within 3 cm. The seam is closed.

## Evidence

Godot 4.5.1, Intel UHD, 1366x768, one full scene at a time, copied profile, player files unchanged. A view close to the player's picture shows neither stripes nor splodges. Region checks for both valleys, golden, regional join, corridor, scenery and tower site pass. The golden numbers changed only for the Dolomites and the ground under them. No saved digging, trees or buildings stood in the Dolomites. Frame cost was not compared with the version before.

## Status

- Implemented — All of the above.
- Tested — As above.
- Visual — Nine still pictures. Distant slopes are a little smoother than before.
- Player approval — Pending.

## Next

Play it. Rollback: revert this commit. The Dolomites tiles are rebuilt on first visit after either change.

## Departments

- world | checked | New Dolomites bake.
- rendering | checked | Ledges and far patches.
- environment | checked | Trees and boulders placed again by the bake.
- tools | checked | Irregular beds in the bake.
- qa | checked | Seam tolerance, new golden numbers.
- ui | checked | Briefing text only.
- art | checked | New Dolomites height and ground pictures.
