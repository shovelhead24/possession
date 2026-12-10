# Test safety and performance evidence

## Classify the script before running it

`python tools/project_audit.py --catalogue` prints a JSON inventory of direct benchmark scripts, game tests and original operation tests. It lists literal scene paths, command arguments, timeout and write hints. Inspect dependencies and output paths yourself. Flags are incomplete static hints. Some scripts are offline asset generators. Never run the whole directory indiscriminately.

| Candidate | What it can tell us | Limitation |
| --- | --- | --- |
| [Wilderness comparison](../../game/benchmarks/profile_wilderness_compare.gd) | Controlled static view, shadows, diagnostics and MSAA | Recheck rare-tree classification and preserve original visibility. No driving result. |
| [Rare forest](../../game/benchmarks/check_wilderness_rare_scene.gd) | Full scene, changes of detail, edits, rebasing | Requires specific output and layout path fragments. Check `--rare-output` and `rare-tree-review/player-copies`. |
| [Vehicle workflow](../../game/benchmarks/check_wilderness_vehicles.gd) | Entry, cameras, actor placement and streaming | Requires an isolated `vehicles-review` path and tuning. Verify every output flag. |
| [AI profile](../../game/benchmarks/profile_aliens_world.gd) and [bite probe](../../game/benchmarks/diagnose_rex_world_bite.gd) | Older encounter references | These instantiate Rebuild. Recreate the action in Wilderness before drawing current conclusions. |
| [Scene check](../../game/benchmarks/check_wilderness_demo.gd) | Briefing and rendering exercise | Supply an existing `--review-output=` directory and all layout, device, tuning and aim paths below a sky-test directory. Use an isolated profile. |
| [Regional heights and collision](../../game/benchmarks/check_regional_join.gd) | Godot headless with the real DEM. Checks edge samples, rebase, local edits and exterior collision to 4.5 km. | Writes a separate terrain cache. The edit test rebuilds in memory. |
| [Warthog crossings](../../game/benchmarks/drive_regional_join.gd) | Rendered scene, in-memory saved start and four short drives at lateral 220 m. | Use all eight overrides below plus `--review-output=` pointing to an existing absolute directory under `sky-test`. All overrides must be within that directory. Allow a 600 s external timeout. |
| [Terrain baker](../../game/benchmarks/bake_showcases.gd) and [tree baker](../../game/benchmarks/bake_wilderness_tree_impostors.gd) | Generate derived assets | They write project files. Use separate copies. Check rendered output and source identities. |

## Full-scene isolation

1. Use a disposable project copy or experiment worktree and a separate test user-data root. A separate Windows test profile is the conservative default. Verify where Godot resolves `user://` and every file before any launch. Do not assume a worktree or a folder name isolates the profile.
2. Copy the full layout directory, including secondary files and backups, to a unique test location. Hash the original inputs and settings before and after the run. For synthetic fixtures create all expected files. Never target a desktop player shortcut.
3. Pass explicit paths after Godot's `--` separator. All four world overrides are required for full-scene tests. Isolate other writable settings and traces as appropriate. Confirm paths before script startup because some assertions run after loading.

| Argument | Points to |
| --- | --- |
| `--drive-edits-file=` | Copy of terrain-drive-edits.json with adjacent showcase edits and player start |
| `--tree-paint-file=` | Copy of painted-trees.json with grass, density, forest-review and tree-variants sidecars when present |
| `--forge-file=` | Copy of construction.json |
| `--actors-file=` | Copy of actors.json |
| `--vehicle-tuning-dir=` | Independent tuning directory for vehicle and camera tests |
| `--devices-file=` and `--aim-settings-file=` | Independent device and aim settings |
| `--drive-trace-dir=` | Dedicated diagnostics output where supported |

The archived Wilderness build defaults to **Rebuild Demo** for actors and construction. The main build defaults to the live Possession profile. Always override both. Also isolate screenshots, caches and any fixed absolute outputs. Review script-specific path guards. Use a timeout outside the test, collect standard output and errors, and stop only processes created for this run.

## First benchmark

Use the real Wilderness scene, Compatibility, 1366×768, 2× MSAA and native scale as an initial comparison. Record CPU, GPU, driver, build changes, seed, weather, time, viewpoint, input route, VSync and diagnostic state. Keep a separate control for recording overhead.

Start with a fixed forest view. Repeat a forest drive in both directions, a squad engagement and a vehicle encounter. Add a crater, then predators, one variable at a time. Record ring position and wheel contacts on any seam. Compare cold and warm runs separately. Use the same warm-up and duration for repeated trials. Collect frame samples, median, p95, p99, worst stalls, draw calls, physics cost and memory. Report CPU and GPU attribution only where measured. Preserve a trace of a representative slow frame.

Count regular trees, rare pools and other scatter independently. Restore original states between cases. Retest improvements in motion. Historical 34.03 to 30.59 ms measurements were a static shader comparison. The resource warnings reported by a full forest fixture deserve a fresh shutdown check.

Save the run log and a short summary with the [handover](workflow.md). A failed assertion, timeout, unexamined leak or unverified scene belongs in that summary.
