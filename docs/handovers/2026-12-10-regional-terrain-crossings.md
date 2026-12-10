# Regional terrain crossings

Lead world
Base 7e9f4ddcb25a0672ef5a807e5a6ea9ba2879a0a8

## Scope

On main, drive the original Warthog along the ring in res://world/wilderness_demo.tscn at lateral 220 m. Cross arc −41,200 m toward Lofoten and +48,600 m toward Schwarzwald, then approach each boundary from outside. The player identified the next large map in either direction. The exact original route remains unconfirmed.

## Findings

Both systems use the same ring arc. The last complete 200 m tiles use Millstreet heights relative to its centre. The far band sampled other landscapes on kilometre intervals with independent elevation references. At lateral 220 m the pre-change visual mesh and detailed heights differed by 112.46 m west and 233.70 m east. Continuous driving also requested nonexistent detailed tiles before remote landing support was available.

Keep the final 8 m row fixed. Add progressively coarser rows with a smooth 4 km blend into the existing neighbour. Use those exterior triangles for collision in a rolling window and test each side of the wheel footprint independently. Inside, keep the backdrop close to the DEM for the first 2 km. The first drive passed physically but showed a lighting step and sky beneath the returning hills. Matching scene lighting near the crossing and retaining a pixel of backing for multisample coverage address these separately. The transition width and reflected satellite fade are provisional. No new map payload or change to the saved terrain recipe.

## Evidence

Godot 4.5.1 on Windows. From the checkout, run Godot with `--headless --path game --script res://benchmarks/check_regional_join.gd`. All 12,502 edge vertices matched the DEM within 1 cm. Collision height differences over 10 cm at lateral 220 m measured 0.37 and 1.09 mm before rebasing, 0.34 and 0.23 mm after. A crater 24 m inside each edge and an in-memory base rebuild passed. At 180 m intervals out to 4.5 km on both sides, exterior rays agreed with rendered geometry within 3 cm and the test retained at most four bodies. The same headless command with test_floating_origin.gd and check_stream_cache_revisit.gd passed, including 32 retire/revisit cycles.

For the rendered test use `--path game --windowed --resolution 1366x768 --script res://benchmarks/drive_regional_join.gd --` followed by the [private layout and output flags](../engineering/validation.md). The session used recovered player copies under work/sky-test/regional-three, with 1,087 home edits, 44 showcase edits, 3,889 painted trees and 32 actors. Compared 36 original layout and settings files before and after. Vehicle material conversion warnings persist. This was a functional run with screenshots, not a frame-time benchmark.

## Status

- Implemented — Two Millstreet exits, automatic exterior support, edge landing readiness, briefing and two regression scripts.
- Tested — Four short, separately positioned runs starting 32 m before the line, all four wheels grounded within 5 m of each line and no stream suspension. Tested an in-memory saved start at arc +48,540 m.
- Visual — Reviewed briefing and crossing frames in both directions. Distant landscape remains coarse. No night or sustained traversal review. The game still warns about direct image loading for export. No packaged export tested.
- Player approval — Pending a drive on the player's route.

## Next

Try diagonal crossings at other laterals and return after a long drive. Profile the extra mesh and lighting cost. Check edit, undo and disk reload on copies. Deformation across providers, the separate autumn site edge at arc +12,400 m and lateral 9,150 m, other regional joins and the ring wrap remain open. Revert this crossing commit as a unit if needed. No player data conversion is required.

## Departments

- world | updated | Recorded the new two-provider boundary and remaining terrain checks.
- rendering | updated | Documented drive lighting, ownership overlap and comparison limits.
- architecture | checked | Registered the new World helper. The shared mock shader retains its original default mode.
- physics | checked | Exercised wheel contacts with existing vehicle tuning. World supplies static collision.
- qa | checked | Added the two fixtures to validation under the existing isolation rules.
- ui | checked | Verified the updated briefing. No control changes.
