# Corridor trees and rocks

Lead environment
Base 87f055a5347eae22e36c2df3ab8c21b66607814d

## Scope

Branch terrain-generation, not merged. Cover for the [corridor](2026-12-23-corridor.md): 2,234 trees and 410 boulders in the gap between autumn and alpine. The outer slopes stay bare.

## Findings

- Placement is seeded and computed at load in about 0.2 s. Nothing is saved.
- Groves are dense near autumn and thin out towards alpine. The crest is kept nearly bare. Boulders alternate along the gully.
- The project had no rock model. Landscape rocks are plain 7-sided spheres. Corridor boulders are generated, with the existing dry boulder textures.
- Trees use the landscape forest: wind, detail changes and tree weights apply. They are excluded from rare tree planning, and the rare tree plan is identical to before.
- Enemy cover rays already test the layer the rocks use. Enemies do not yet choose rocks as cover positions: that search only knows constructed parts.

## Evidence

Godot 4.5.1, i5-10210U, Intel UHD, one Godot process for the drive, copied profile. Player files unchanged.

| Check | Result |
| --- | --- |
| check_corridor_scenery.gd | 0 failures. Lines clear by 8.0 m. Hard cover averages 13 m from the gully line, 18 m at worst. Ridge averages 145 m |
| check_corridor.gd | 0 failures |
| drive_corridor.gd | Both routes pass, 0 frozen ticks |
| Rocks | 150 of 150 larger rocks stop a chest-high ray |
| Crater | Clears the tree on it. Undo restores it. Rebuilding the forest keeps all 2,234 |

Average frame rate on the same scripted drive, one run each:

| Route | Bare | 300 m blocks | 150 m blocks (kept) |
| --- | --- | --- | --- |
| Gully | 47 | 38 | 39 |
| Ridge | 49 | 43 | 44 |

[Pictures](../terrain/corridor/cover.jpg).

## Status

- Implemented — Placement plan, tree and boulder builder, crater clearing.
- Tested — Placement, collision rays, crater and undo in memory, scripted Warthog.
- Visual — Gully, cover, crest, groves and exit views reviewed.
- Player approval — Pending.

## Next

Teach enemies to use boulders as cover positions, then test a fight in the gully. If the frame rate matters more than density, thin the groves in corridor_scenery_plan.gd. Rollback: remove the scenery line in wilderness_corridor.gd.

## Departments

- environment | updated | Corridor placement rules and check added.
- qa | checked | New placement check. Corridor drive now tests rocks, craters and forest rebuild.
- ui | checked | Loading briefing describes the cover test.
- world | checked | Terrain unchanged. Corridor starts the scenery.
- architecture | checked | Two environment sources registered.
