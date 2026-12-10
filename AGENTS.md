# Possession | Development

Run `python -B tools/departments.py start` from this checkout at the start of development. Read the latest handover, then use `start <department>` for the relevant history. Follow [department maintenance](docs/engineering/departments.md). Check for outstanding work before editing.

At the end of meaningful work, including a paused investigation, record evidence, failures and the next step. Use `python -B tools/departments.py draft short-name --lead AREA` and complete the new file in `docs/handovers`. Review each affected brief, explain unchanged guidance and record any full reviews. Run `python -B tools/project_audit.py` and `python -B tools/departments.py check`. Before committing a handover also run `check --staged` with that tool. Preserve unrelated work. A handover does not authorise publishing.

Start with [STATUS.md](STATUS.md), [ownership](docs/departments/README.md) and [workflow](docs/engineering/workflow.md). This checkout targets `main` and `game/world/wilderness_demo.tscn`. Verify the branch, scene, Git changes and actual launcher before editing. The editor uses this scene by default. Player data is stored in the separate Possession profile.

- Keep the staged comparison builds, launchers, uncommitted work and player settings intact. Do not write to the shared DEM junction. Never reset or clean a player's checkout.
- Read [test isolation](docs/engineering/validation.md) before launching tests. Full scenes require private copies of terrain, foliage, construction and actors, sidecars and isolated settings. Look for absolute output paths. Ensure failed runs terminate.
- Use the relevant department brief and update the [file register](docs/departments/world-files.json) for new world sources. Check `python tools/project_audit.py`. Distinguish implemented, tested, visually verified and player-approved. Inspect rendered results for visual work and full sequences for movement.
- For player-facing Possession changes update `game/world/wilderness_demo_brief.json` before loading and verify it on screen. Keep the catalogue worker paused.
- This is a local development workflow. Old watcher, push, branch and shortcut notes below or elsewhere apply to their named generations. They do not direct a branch switch, publish, or shortcut change for Wilderness.

## Historical instructions for comparison builds

Preserve the following build-specific instructions and safeguards when working on those builds.

---

# Tree demo workspace

## Sky comparison phase — 2026-10-16
The user requested a new branch, scene and shortcut from the completed current
checkout. Work is now on `sky-demo`; read SKY-DEMO.md. Use `Sky Demo.lnk` and
`game/world/sky_demo.tscn`. Preserve Rebuild, Tree and Terrain shortcuts. All four
Sky Demo layouts are independent copies selected through launcher flags.
The user wants screenshots of each method and combinations to judge personally.

The user approved the terrain scene on 2026-10-08 and requested this isolated
copy as the basis of new work with a new agent. Work here, on branch `tree-demo`.
The starting scene is `game/world/terrain_drive.tscn`. Scene/gameplay code is
unchanged from tag `terrain-demo-locked-2026-10-08`.

Only update `Tree demo.lnk` on the desktop for this work. Never retarget
`Terrain Demo.lnk` or edit the original world-foundation checkout for tree work.
The user has authorized keeping Tree demo pointed at the latest tree test.
Read back shortcut target, arguments and working directory after updates.

Project name `Tree Demo` isolates Godot saves from the original `HaloTest`.
Starting terrain and tuning snapshots are in `baseline-state/`; preserve them.
The project main scene is set to the copied terrain scene.

Read `TREE-DEMO-HANDOVER.md` before starting. `game/mocks/dem` is a junction
to the SAME shared source DEM assets used by the original project. Treat these
as read-only: make a separate local copy before changing any source DEM assets.
All gameplay scripts, other assets and save files are separate physical copies.
Generated Godot cache, import and UID differences may appear in git status.
Avoid including them in gameplay commits. Existing benchmarks can contain
absolute output paths from the earlier chat; isolate test saves before running.
Never run destructive tests against the player's live save.

## Rebuild content phase — 2026-10-09
The user explicitly requested a NEW shortcut for rebuild builds. Use
`C:\Users\Bran the builder\Desktop\Rebuild Demo.lnk` for this phase;
do not retarget Tree demo or Terrain Demo. This user instruction supersedes
the earlier Tree-demo-only launcher rule for the rebuild phase.
The new scene is `game/world/rebuild_demo.tscn`, extending the approved Tree Demo.
Read `REBUILD-DEMO.md`. Terrain/tree save copies are selected by launcher flags;
never benchmark against those player copies. Existing dirty files predate this phase.

Construction tools are integrated into Rebuild Demo. Read CONSTRUCTION-EDITOR.md.
When testing this scene, also pass --forge-file=<isolated test JSON>, in addition
to the terrain/tree overrides. Player construction saves live in the separate
Rebuild Demo user-data folder. Preserve all three live save files.

## Loading-screen SOP
For every user-facing Rebuild Demo feature change, update
`game/world/rebuild_demo_brief.json` with the current date, test goal, changes and
actual controls. Set the briefing path BEFORE adding the Loading node: its _ready
reads the JSON immediately. Verify the visible briefing, not just the JSON file.

## Actor authoring — 2026-10-12
Read ACTOR-EDITOR.md for actor placement, routes and behavior controls.
Full-scene tests must also pass --actors-file=<isolated test JSON>; preserve
the live Rebuild Demo/actors.json alongside terrain, tree and construction saves.
