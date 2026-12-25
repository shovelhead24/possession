# Test safety and performance evidence

## Classify the script before running it

`python tools/project_audit.py --catalogue` prints a JSON inventory of direct benchmark scripts, game tests and original operation tests. It lists literal scene paths, command arguments, timeout and write hints. Inspect dependencies and output paths yourself. Flags are incomplete static hints. Some scripts are offline asset generators. Never run the whole directory indiscriminately.

| Candidate | What it can tell us | Limitation |
| --- | --- | --- |
| [Wilderness comparison](../../game/benchmarks/profile_wilderness_compare.gd) | Controlled static view, shadows, diagnostics and MSAA | Counts regular, rare and other scatter independently and restores visibility. For motion and combat run [Wilderness play](../../game/benchmarks/profile_wilderness_play.gd). |
| [Rare forest](../../game/benchmarks/check_wilderness_rare_scene.gd) | Full scene, changes of detail, edits, rebasing | Requires specific output and layout path fragments. Check `--rare-output` and `rare-tree-review/player-copies`. |
| [Vehicle workflow](../../game/benchmarks/check_wilderness_vehicles.gd) | Entry, cameras, actor placement and streaming | Requires an isolated `vehicles-review` path and tuning. Verify every output flag. |
| [AI profile](../../game/benchmarks/profile_aliens_world.gd) and [bite probe](../../game/benchmarks/diagnose_rex_world_bite.gd) | Older encounter references | These instantiate Rebuild. Recreate the action in Wilderness before drawing current conclusions. |
| [Scene check](../../game/benchmarks/check_wilderness_demo.gd) | Briefing and rendering exercise | Supply an existing `--review-output=` directory and all layout, device, tuning and aim paths below a sky-test directory. Use an isolated profile. |
| [Regional heights and collision](../../game/benchmarks/check_regional_join.gd) | Godot headless with the real DEM. Checks edge samples, rebase, local edits and exterior collision to 4.5 km. | Writes a separate terrain cache. The edit test rebuilds in memory. |
| [Warthog crossings](../../game/benchmarks/drive_regional_join.gd) | Rendered scene, in-memory saved start and four short drives at lateral 220 m. | Use all eight overrides below plus `--review-output=` pointing to an existing absolute directory under `sky-test`. All overrides must be within that directory. Allow a 600 s external timeout. |
| [Corridor geometry](../../game/benchmarks/check_corridor.gd) | Headless with the real DEM. Borders, slopes, routes, tile seams, cache separation and a crater. About 30 s. | Writes corridor tile caches. Refuses the player's profile. |
| [Corridor scenery](../../game/benchmarks/check_corridor_scenery.gd) | Headless. Repeatable placement, clear driving lines, cover spacing and boulder meshes. | Loads the DEM and landscapes. Writes nothing. The corridor drive covers collision, craters and undo. |
| [Enemy weapons](../../game/benchmarks/check_enemy_weapons.gd) | Headless, seconds. Rifle values, two predators in both spawn orders, rocket flight and blast, the rocket and rush, and old actor layouts. | Stand-in squad and ground. Writes nothing. |
| [Game menu](../../game/benchmarks/check_game_menu.gd) | Full scene in a window, about a minute, on copied saves with `--devices-file`: pages, sizes, pausing, remembered settings, test keys, controller. | A real controller, full screen, and whether the layout makes sense to the player. |
| [Warthog gun](../../game/benchmarks/check_warthog_gun.gd) | Full scene in a window, about a minute, on copied saves: seats, aiming, firing at a live squad, menu, simulated controller. | How the gun feels and sounds, and a real controller. |
| [Friendly soldiers](../../game/benchmarks/check_friendly_soldiers.gd) | Full scene in a window, about a minute, on copied saves: horn, seats, soldier gunner and driver, eject, pointer, gun and cab views. | Judgement of the driving, sound, and a real controller. |
| [Enemy Ghosts](../../game/benchmarks/check_enemy_ghosts.gd) | Full scene in a window, about two minutes, on copied saves: two Ghosts against the Warthog, leaving the gun, shooting a rider off and taking the Ghost, explosions, smoke, fire, soldiers and player getting out, replacement. | Whether the fight is fun, its difficulty, and sound. |
| [Seats and creatures](../../game/benchmarks/check_creatures.gd) | Full scene in a window, about two minutes, on copied saves: hands on the gun and wheel, taking a soldier's seat, sprint, steering a reptile and the T. rex, patrol routes. | How any of it feels, and a physical controller. |
| [Random play](../../game/benchmarks/random_play.gd) | Full scene in a window, ten minutes, on copied saves: fights, seats, weapons, creatures, menu and restarts in random order. | Anything that needs judgement. |
| [Menu scroll](../../game/benchmarks/check_menu_scroll.gd) | Headless, seconds: the wheel scrolls the page and changes no slider or number. | The rest of the menu. |
| [Bolt lights](../../game/benchmarks/check_bolt_lights.gd) | Headless, seconds: lamps shared between both sides, limit, strike flash, world shift. With `--full`, the gully by day, dusk and night, lit and unlit, then a live fight. | Whether the light looks right. Compare the pictures. Lights on the held weapon are not covered. |
| [Landscape boulders](../../game/benchmarks/check_landscape_boulders.gd) | Headless. Repeatable placement, clearance, dry gentle ground and rocks near each squad position. | Loads two landscapes. Writes nothing. |
| [Corridor drive](../../game/benchmarks/drive_corridor.gd) | Rendered scene. Gully out, ridge back, then six pictures. `--views-only` skips the drives. | Same overrides as the Warthog crossings, and a separate user-data directory (`config/custom_user_dir_name` in an uncommitted `game/override.cfg`). |
| [Corridor fight](../../game/benchmarks/fight_corridor.gd) | Rendered scene. One squad attacks a standing player in the gully, without and then with rock cover. `--site=autumn`, `alpine`, `pass` or `lake` moves it to the best rocks there. `--at=arc,lateral` puts the squad at an exact place. `--views` pictures it and compares frame rate with landscape boulders shown and hidden. `--rocket` fights the rocket squad from its button, standing, strafing and behind a rock, about 5 minutes with loading. `--crater-only` tests a crater, undo and lists usable rocks near each authored squad. About 2 minutes, or 95 s with `--cover-only`. | Same overrides as the corridor drive. Squads are created in memory. The authored actor file is not touched. |
| [Valley geometry](../../game/benchmarks/check_valley.gd) | Headless with the real DEM. Borders, track, scenery clearance, tile seams, cache separation and a crater. | Writes valley tile caches. Refuses the player's profile. |
| [Valley drive](../../game/benchmarks/drive_valley.gd) | Rendered scene. `--drive=up` or `--drive=down` follows the 9 km track, about 7 minutes each. `--views-only` takes pictures and measures the frame time of each part. `--quick` checks for false ground, grass and water cost and a short drive in about four minutes. `--water-views` takes water and grass pictures. The first run after a bake is slower because tiles are built. | Same overrides as the corridor drive. |
| [Warthog setups](../../game/benchmarks/check_warthog_setups.gd) | Headless. Old files load unchanged, the heavy ride and saved slots survive a restart. | Own folder, removed afterwards. Refuses the player's profile. |
| [Warthog ride](../../game/benchmarks/measure_ride.gd) | Headless with the real DEM and `--fixed-fps 60`. Drives setups given by `--set="name\|key=value"` along seven lines each and reports shaking, airtime and finishes. A comparison, not a pass or fail. | Writes valley tile caches. Refuses the player's profile. |
| [Origin teleport](../../game/benchmarks/check_origin_teleport.gd) | Headless, seconds. Moves a soldier-sized body 2 km with and without the teleport among 8,000 shapes. | Writes nothing. |
| [Hitches](../../game/benchmarks/measure_hitches.gd) | Rendered scene. Drives valley track points `--from=` to `--to=` and explains every frame over 60 ms. `--recentre` moves the world origin on purpose, `--ram` drives into the nearest squad, `--profile` times each script. Start about 2 km before a squad to cross a real re-centring beside it. | Same as the corridor drive. |
| [Headlights](../../game/benchmarks/check_headlights.gd) | Rendered scene, about a minute. Day, night, H, cost and four pictures. | Same as the corridor drive. |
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

## Repeating the autumn performance run

Use the full-scene isolation above. In the disposable copy give the project a fresh name, verify the resolved profile with a headless probe and copy the required caches into that private profile only. Keep the parent assets and prototype rig files beside the copied game. For a cold edited-column comparison start without the derived possession-edit-columns-v1 directory in this new profile. Keep the ordinary base terrain, tree and satellite caches constant. Never clear a player's cache.

Use Godot 4.5.1 with `--path game --windowed --resolution 1366x768 --disable-vsync --script res://benchmarks/profile_wilderness_play.gd --` and the eight explicit overrides above plus `--review-output=<absolute path>`. Use a fresh existing directory under `sky-test` for each process. Place all override files and directories there. Allow a 600 second external timeout. The script activates the mouse briefly for weapon fire. Leave the game in focus without manual inputs. Require exit zero, no script or renderer errors and `PROFILE_FINISHED failures=0`. Keep the CSV files, screenshots and stdout together.

The December fixture starts at arc 10000, lateral 9150 with 32 authored actors. Preserve the player start, terrain edits, vegetation and tuning sidecars. Static viewpoints suspend gameplay. Live cases retain streaming, default diagnostics and the real Warthog. Test controls drive at full throttle for six seconds after settling. Starts are independent. High test health prevents respawn. Squads receive contact and the player holds fire during the on-foot exchange. Compare the same cases across fresh launches, check travel, projectiles and damage, and separate startup, frame time and the final synchronous tree update sweep. The sweep measures 64 CPU calls without drawing. Its hash records detail selections. Twelve more positions compare incremental pool buffers with full regeneration.

For isolated graphics comparisons use the same arguments with `res://benchmarks/profile_wilderness_compare.gd`. The no-diagnostics case disables the passive drive recorder only. Both scripts keep capture and CSV writing outside timed intervals. Frame intervals come from process signals. Physics time is Godot's sampled monitor. Static MiB measures engine allocations, not total system or GPU memory. The stream phase is the most recently recorded event. Compare its timestamp with the sample interval before attributing a stall.

## Repeating the ridge hitch investigation

Follow the same full-scene isolation, eight paths, fresh output, viewport, weather and timeout as the autumn run. Use `--script res://benchmarks/profile_wilderness_ridge.gd` in place of the play script. It runs the autumn view followed by three full-throttle drives from arc 9970 m, lateral 9130 m. The car settles before each six-second sample. Check each drive crosses lateral 9143–9153 m. Compare the first drive, both repeats and the first switch to the parked Warthog.

Each ridge_N.csv records the timed drive. Match its now_us with the nearby process signal in ridge_N_events.csv. The events include parking and screenshots. Exclude screenshot waits from gameplay results. The first interval starts when the throttle timer expires, partway through a frame. Subsequent intervals run from one process signal to the next. The late observers sample near the end of script processing, before drawing and after physics callbacks. Measure draw wall time between pre_draw and post_draw. This includes possible driver waits. Check how many physics ticks follow the draw. Keep the contact count at each signal and verify no streaming suspension or origin shift in the timed interval.

To test first use, use another disposable game and a new QA profile, retaining ordinary terrain caches. For a known fresh shader on an already warmed machine, in that disposable copy alone multiply LIGHT_COLOR in the final DIFFUSE_LIGHT expression of wilderness_tree_transition.gdshader by a previously unused factor very close to one. Record it, then repeat with the unchanged shader. Keep production shaders and player caches intact. Use RIDGE_CLOCK to map the private shader cache's modification times to the drive clock. Compare the transition cache write with SHADER_WARMUP (TREE_TRANSITION_WARMUP in the original ridge trial) and the slowest draw. Require zero failures and inspect shutdown separately. See the [ridge handover](../handovers/2026-12-10-ridge-hitch.md).

## Checking shader coverage

Use the [autumn isolation procedure](#repeating-the-autumn-performance-run) with every override and a **new disposable project profile** for each cold test. Keep ordinary terrain caches. Exclude shader_cache when making the private copy and never clear a player's cache. Use `--script res://benchmarks/profile_wilderness_coverage.gd` with the same window and review-output arguments. Use a fresh layout and output folder on each repeat. Keep the same QA profile for the warm repeat. Allow 600 seconds and terminate failed runs.

The probe visits the saved start, the Warthog ridge, a squad, all six weapons, a grenade, editor and settings, transient actor models, the viewpoint list, groves, ten weather presets, night and three MSAA settings. Add `--review-skies` after the argument separator for the optional sky comparison. This can create additional content during play. Compare equivalent sections separately. Confirm COVER_DONE, PROFILE_FINISHED failures=0, no script errors, and inspect shutdown independently. Check the preview and briefing before judging first use.

For Godot 4.5 Compatibility, compare briefing_programs.csv with finish_programs.csv using the **full relative cache path, mode and flags**. GLSC v3 metadata is driver and engine specific. The probe skips binary payloads. Treat missing cache data as inconclusive. With a new cache, compare the baseline finish set with the candidate briefing set. Count candidate additions after the briefing separately. A populated cache indicates availability on disk. Check draw times for first use in this process too.

Use draws.csv to find slow draws by stage. Draw wall time includes driver waits. The interval column also includes non-rendering work such as screenshots, teleports and level construction. Report those separately from ordinary gameplay. Use COVER_STEP to align OS memory samples. Record peak working set and private commit, minimum available system memory, engine static allocations, texture and buffer estimates and disk footprint separately. Counters overlap on integrated graphics. See the [December coverage experiment](../handovers/2026-12-10-ridge-hitch.md#shader-coverage).
