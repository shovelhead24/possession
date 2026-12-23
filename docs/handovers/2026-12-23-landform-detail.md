# Landform detail

Lead world
Base d1c055f8a3120d767046be0731f8b1797a2eacc2

## Scope

Branch terrain-generation. Lab study only: `tools/terrain-lab` with `game/world/landform_detail.gd`. The playable scene does not load it. Question: can procedural erosion supply the missing landforms between elevation samples (14 to 28 m apart) without a simulation, stored payload or tile seams?

## Findings

Ground currently comes from three unrelated sources. Home tiles are straight-line interpolation of 23 m samples on an 8 m grid. The four landscapes are cone peaks plus noise on a 25 m grid. Everything else is a coarse regional band. None supplies drainage.

The new function adds branching gullies that follow the slope of the base surface. Each sample needs only its ring coordinate and base gradient, so tiles agree without stitching.

- Failed first version: gully depth was fixed per region. Gentle ground grew trenches and fine octaves spun, giving steps up to 2.4 m across 1 cm. Side slope is now a ratio of the slope being drained, and each octave turns the next by half strength.
- The autumn to alpine corridor (arc 13,000, lateral 10,000) has 50 m of relief over a 1.6 km window and is entirely under 10 degrees. The filter correctly does almost nothing there. That gap needs authored ridges and valleys first, then this filter over them.
- The base must be sampled with a continuous slope. The lab uses Catmull-Rom. The game's bilinear sampling would crease gullies at every source sample.

## Evidence

Godot 4.5.1, i5-10210U, Intel UHD. For each case (corridor, cairngorms, dolomites, badlands):
`--headless --path tools/terrain-lab --script res://check.gd -- --dem=<elevation folder> --case=<case>`. All four exit 0. Elevation is opened read-only by path. The lab has its own Godot profile.

| Case | Over 35 degrees before / after | Worst 200 m average change | 8 m tile, one thread |
| --- | --- | --- | --- |
| corridor | 0.0 / 0.0 % | 0.13 m | 11 ms |
| cairngorms | 0.0 / 1.5 % | 1.30 m | 18 ms |
| badlands | 0.0 / 0.8 % | 0.73 m | 18 ms |
| dolomites | 18.4 / 36.2 % | 9.27 m | 19 ms |

Ring wrap values were identical. Tile times include lab base sampling and exclude meshing, collision and caching. Slopes use a 4 m grid.

Renders on a 5 m grid with plain vertex colours: [aerial](../terrain/landform-detail/aerial.jpg), [low camera](../terrain/landform-detail/low.jpg). Repeat with render.gd, `--windowed` and `--out=<existing folder>`.

## Status

- Implemented — Detail function, four regional presets, lab checks and renderer.
- Tested — Four landscapes numerically. No vehicle, collision, streaming or full-scene test.
- Visual — Reviewed eight before/after pairs. Upland is the most convincing. Alpine is dramatic but much steeper. Game materials, trees and lighting untested.
- Player approval — Pending.

## Next

Author a ridge and a sheltered gully across the corridor as compact features, run the filter over them, and drive it in an isolated copy. Before any integration: the current 8 m grid is too coarse for the finest gullies, so compare 4 m tiles or drop an octave. Limit alpine steepness on intended routes. Do not apply this to home tiles: changing the base height would move ground under 1,087 saved edits and invalidate their cache. Authored site edges blend to the coarse backdrop, not to the streamed tiles, and need their own check. Rollback: delete the lab, the function and its register line.

## Departments

- architecture | checked | One World source added to the register. No scene dependency.
- tools | checked | New standalone lab with its own profile. Existing tools unchanged.
- world | updated | Added the detail study, its limits and the home-tile warning.
