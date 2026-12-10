# Forest performance

Lead qa
Base dddd35c4d0c863d2cf1dafa44839f2d78300afc7

## Scope

On main, measure res://world/wilderness_demo.tscn and improve repeat loading and tree detail changes without reducing population, altering saves or lowering graphics quality. Keep the 361 pre-existing Godot metadata paths separate.

## Findings

The old static benchmark put rare trees in other scatter and showed previously hidden batches on reset. It now groups the autumn site's 9,863 regular trees, 625 rare trees and 6,428 other instances independently and restores the original states. The exploratory view took 28.36 ms per frame and 22.23 ms with all showcase trees hidden. Removing only rare trees or passive drive diagnostics showed no clear advantage. The controls informed profiling. Turning off MSAA and shadows was diagnostic only.

The initial square rebuilt edited columns even with a warm base terrain cache. The Wilderness startup worker now retains up to one file per edited column-based tile in user://possession-edit-columns-v1. The source identity, generator files, tile, exact ordered local edits and payload determine whether a file can be used. The base terrain, cell-only craters, shared input data and save format are unchanged. Reconstituting the per-column recipes keeps later incremental edits working. Twelve files used 10,111,556 bytes here. First loads still pay generation cost.

A detail change in a single rare tree rebuilt every rare pool. Now only the source and destination groups are regenerated, retaining original root order. Masks, forced updates and distribution changes still rebuild all groups. Regular groves usually need no far-corner checks. If the nearest point is within 220 m, stop at the first corner outside it.

## Evidence

Godot 4.5.1 Compatibility, Windows, i5-10210U, Intel UHD 31.0.101.2137, 1366×768 native, 2× MSAA, uncapped, VSync off. Scattered weather at noon, fixed cloud time, default wind and diagnostics. Seed 9102026. A separate game copy and Possession-QA-dddd35c-perf profile used private copies under work/sky-test with 1,087 home edits, 44 showcase edits, 3,889 painted trees and 32 actors. Follow [the protocol](../engineering/validation.md#repeating-the-autumn-performance-run) for commands, safety, controls and sampling details. A first pilot at 1366×749 failed the viewport check and was excluded. Each launch had a 600 s timeout.

The open ridge uses arc 9970 at lateral 9130 heading positive and 9200 heading negative. The denser route at arc 10308 uses 9180 and 9295 with 17 source roots in the 70 m wide study area. Warthog trials run independently. The combat fixture parks at 10062 / 9183 and moves the player on foot near 10061 / 9189. It tests incoming fire at a braked vehicle and an exchange on foot. Health is raised in memory to keep the camera in play.

Startup times in seconds are measured from terrain build start to BASELINE_READY, before dismissal. The original runs took 73.35 and 71.42. Creating the edited-column files took a full cold pass of 82.50, then reuse took 43.07. The three optimised runs took 48.66, 41.94 and 46.91. The original runtime repeated between the second and third runs took 76.90 s, including 45.6 s for the 256 tiles. The first final startup overlapped a separate headless mesh comparison. The initial 256 tiles took 44.5 and 43.5 before, 10.4, 9.3 and 9.3 after. Every full run still reported 1,703,962 full-detail terrain triangles.

Tree refresh CPU cost over the 64-position path, median / p95 in ms, was 12.59 / 17.41 with original tree code, 9.48 / 10.47 on the original repeat and 2.14 / 3.13, 2.05 / 2.80 and 2.50 / 3.36 after. All sweeps gave detail hash 2048069264. The incremental pool mesh and instance buffers matched forced rebuilds at 12 further positions in each final run. This measures the periodic update that runs about four times a second.

Frame intervals below are median / p95 in ms. Columns cold and warm are intermediate runs with original tree code and the new startup cache. The denser route was chosen during columns cold. Dashes mark cases not collected in the original runs. Workload varies with live AI, physics and streaming. See the accompanying Possession-performance-evidence.zip for raw samples, p99, maxima, contact, memory, physics monitors and draw counts.

| Scenario | Before 1 | Before 2 | Columns cold | Columns warm | Original repeat | Final 1 | Final 2 | Final 3 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| View | 28.7 / 30.5 | 28.4 / 31.9 | 29.1 / 33.5 | 32.3 / 45.8 | 28.9 / 40.7 | 28.6 / 31.2 | 28.4 / 33.8 | 31.3 / 37.4 |
| Ridge out | 24.5 / 39.0 | 23.2 / 37.1 | 29.2 / 57.0 | 31.4 / 57.0 | 29.0 / 47.9 | 25.5 / 37.5 | 28.6 / 45.2 | 26.6 / 42.8 |
| Ridge back | 28.1 / 50.2 | 26.7 / 31.1 | 30.8 / 50.2 | 35.8 / 58.9 | 30.0 / 51.2 | 31.1 / 46.0 | 29.3 / 37.8 | 32.8 / 54.4 |
| Vehicle contact | 30.1 / 39.5 | 27.5 / 33.8 | 31.9 / 49.1 | 31.9 / 42.1 | 32.5 / 45.9 | 31.8 / 42.6 | 30.7 / 38.3 | 33.0 / 50.1 |
| On foot | 30.7 / 42.7 | 26.9 / 34.2 | 36.8 / 61.2 | 35.3 / 54.8 | 29.9 / 41.4 | 35.7 / 55.8 | 34.0 / 48.7 | 29.7 / 40.0 |
| View repeat | 28.2 / 32.9 | 28.6 / 30.2 | 29.9 / 44.5 | 29.0 / 34.9 | 31.3 / 40.1 | 29.2 / 33.1 | 30.1 / 32.6 | 29.3 / 33.8 |
| Forest out | – | – | 28.8 / 47.3 | 24.3 / 42.6 | 25.8 / 47.5 | 25.0 / 35.0 | 27.9 / 39.7 | 26.6 / 46.3 |
| Forest back | – | – | 28.8 / 55.1 | 27.6 / 47.1 | 29.5 / 51.4 | 30.4 / 44.8 | 29.1 / 40.9 | 29.1 / 47.7 |

Do not infer a general FPS gain. The tree CPU cost and warm startup improved, but end-to-end frame intervals varied across runs. A shader experiment collapsed out-of-range transition geometry before wind sampling. In old/new/new/old comparisons its two new forest means were 28.45 and 28.36 ms against 30.70 and 28.36. At ground level they were 22.23 and 22.44 against 21.82 and 22.64. No repeatable win. The original shader remains in the checkout. The intermediate after1 and after2 trials include that experiment.

The first outbound pass with the experimental shader had a 388.87 ms frame near arc 9968.7, lateral 9149.4 at 18.4 m/s, four wheels grounded, ten enemies, no bolts and no suspension. The tree refresh flag was true. The most recent recorded collision phase cost 2.0 ms and ended before that interval. The pilot also stalled here. Correlation does not establish a shader, streaming or AI cause. Preserve this reproduction.

Headless Godot with `--path game --script res://benchmarks/check_wilderness_edit_columns.gd` passed cold, warm, changed-order, changed-source, changed-amount, damaged-cache, subsequent-crater and revert checks. The same invocation with `check_stream_cache_revisit.gd` passed 32 retire/revisit cycles. An independent private probe compared fresh and cached vertices, normals, indices and render LODs for the 12 cached tiles from the copied layout. All matched, covering 417,927 triangles. It used the real DEM, the compacted copied recipe and two separate edit builders per tile.

The original 19 JSON, backup and configuration inputs were hashed before and after the runs. All matched. Direct image loading and vehicle material conversion warnings persist. No packaged export was tested.

The final graphics comparison finished with zero failures. The fixed forest mean was 28.10 ms over 178 frames and the repeat was 29.20 ms over 172. Hiding all showcase trees measured 22.54 ms, hiding rare trees alone 29.84, disabling sun shadows 26.73, disabling drive diagnostics 28.95 and disabling MSAA 23.75. These single changes are sensitivity checks. The final game keeps its original graphics settings. In all three final six-second on-foot samples the player fired 46 shots and took 216 damage. The braked vehicle encounters recorded 128, 132 and 144 damage. Each of the four drives in the three optimised runs travelled 108 to 141 m without suspension.

The first rendered batching check failed. Reading the camera before iterating an empty rare list broke the synthetic no-rare scene. The empty path now skips camera access and preserves forced refresh. A stale test also counted only visuals and missed the independent trunk collision record. It now requires each visual exactly once, the adjacent grass body, the shared tree bounds and one separate trunk entry.

The corrected batching and rendered impostor checks passed, covering 100 authored roots, trunk collision, masks, rebucketing, rebase, seven views, wind and transitions. The full rare scene retained 11,978 natural trees including 714 rare trees plus 3,889 painted trees. Crater masking, collision, detail change, redistribution, undo and rebase all passed. The first rare test leaked resources on shutdown. With verbose logging the second reached the same functional result, then crashed during cleanup with signal 11 and stalled dumping the backtrace. Its process was stopped during the third optimised startup, before timed gameplay. The log identified the autumn stone MultiMesh_k6vol, SphereMesh_xtmrj and StandardMaterial3D_i8e1k. The play and static profiling runs exited cleanly.

On a second verbose run, letting SceneTree handle normal shutdown also produced the same leak and crash after the functional assertions. The stalled reporter was stopped. A fourth run with normal frame capture and no verbose logging exited zero but reported the same three resources in use. Neither experiment changed the checkout. Isolate the stone batch across the crater, rebatch and undo sequence before attributing this to the tree changes. Keep an external timeout and review shutdown output even with exit zero.

The 256-tile stage took about 79% less time with all twelve cache hits across the three optimised trials. The median of three original total load times was 73.35 s and the median of three warm optimised loads was 46.91 s, a 36% reduction. Median detail refresh time fell from 9.48 ms on the original repeat to 2.14 ms across the three optimised trial medians, down 77%. The initial cache fill was slower than each original load. Only the edited columns were cold in that trial.

The mean frame intervals flagged with a forest update during the dense drive were 44.8 ms out and 49.3 back on the original repeat, then 31.6–38.5 and 38.8–39.9 across the three optimised runs. Other return frames averaged 28.7 ms on the control and 27.7–29.6 afterwards. On-foot combat medians were worse in the first two optimised trials than all three original runs. The third measured 29.7 ms against the original repeat's 29.9. The 389 ms ridge stall did not recur in the three final samples. Longer runs are needed to judge both issues.

## Status

- Implemented — QA scripts, startup column reuse, forest refresh changes, briefing and documentation.
- Tested — Private development copy, synthetic fixtures and project checks as above. No export or long-duration memory trial.
- Visual — Reviewed the rendered briefing, forest, vehicle and on-foot frames. Diagnostic labels still overlap the HUD. No continuous visual playback review.
- Player approval — Pending. No promotion or publishing.

## Next

Separate first-use graphics work from main-thread and physics timings on the outbound route. Instrument the 9149 m point and repeat from the same cache state before making another frame pacing change. For rollback restore the changed runtime files together with their briefing and register entry from the base, and remove only the newly added helper. The derived cache becomes unused. Saves need no conversion.

## Departments

- architecture | checked | Wilderness alone enables the new startup path. The default scene and launch identity stand.
- environment | updated | Documented the nearest and farthest root tests and route.
- qa | updated | Recorded the new play protocol and repeatable hitch location.
- rendering | updated | Kept independent pool counting, incremental refresh and buffer verification together.
- ui | checked | The briefing reflects the test. Existing input and diagnostic overlay guidance applies.
- world | updated | Recorded cache dependencies, scope and regression check.
- physics | checked | The fixture uses original Warthog tuning and observes support without changing suspension.
- intelligence | checked | Authored squads receive test contact. Targeting and navigation remain unchanged.
- combat | checked | The player fires in the fixture and receives damage. Live weapon behaviour is unchanged.
