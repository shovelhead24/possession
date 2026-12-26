# Possession | Development status

**Start here for Possession.** Integrate on `main`. Wilderness is the preserved baseline. The scene keeps its internal filename to protect resource paths. Source baseline reviewed on 9 December 2026 at `fc056a4`. GitHub advertised that same branch tip. Recheck the branch, working tree and launcher at the start of each session.

| Question | Answer |
| --- | --- |
| What do I launch? | Godot 4.5.1 Compatibility on Windows, project `game`, explicit scene `res://world/wilderness_demo.tscn`. The editor and Possession shortcut use the same scene. Both use the Possession save profile. |
| What works together? | Wilderness assembles the earlier demos, four detailed landscapes, 22 tree forms, editable local terrain, construction, actors, vehicles and combat. Availability varies by site. This is a source inventory. |
| What is still separate? | The tactical sandbox in `prototypes/first-operation` has relay logic. A complete relay operation in Wilderness remains a goal. |
| What is approved? | Preserve every comparison build. No project-wide stable release was designated in this audit. Promotion requires a named player-approved build and a recovery check. |
| What changed here? | The independent main checkout uses the Possession profile, a new briefing and the Wilderness scene by default. No player approval or performance result is implied. |

## Launch and saves

Use the Possession desktop shortcut or run the Godot 4.5.1 project in `game`. This project uses its own Godot user-data directory. For an existing installation, copy the approved layout directory (including its sidecars) and corresponding tuning files into a fresh Possession profile before first play. Never overwrite an existing profile. Previous shortcuts retain their own paths. See [recovery](docs/engineering/recovery.md) for additional terrain inputs.

## Recovery check, 10 December 2026

A separate checkout restored the history, 35 LFS files and 296 terrain inputs. Godot 4.5.1 imported the project and rendered the briefing and saved starting point at 1366×768 with isolated copies. The scene loaded 1,087 home terrain edits, 44 showcase edits, 3,889 painted trees, 4,038 grass records, 32 actors and no authored construction. Four landscapes and 22 tree forms were registered. This run used the tracked import metadata. It did not test a packaged export or measure driving performance.

## Next playable result

**Next focus, set by the player on 23 December 2026: enemies.** New weapons, new tactics and enemies in vehicles. The first step is playable: a [rocket squad](docs/handovers/2026-12-23-enemy-rocket-squad.md) with a warning and a rush, awaiting the player's verdict. [Plasma bolts from both sides](docs/handovers/2026-12-24-plasma-light.md) now light the ground they pass, at the player's request. All options now sit in [one menu](docs/handovers/2026-12-24-one-menu.md) on Esc. The [Warthog gunner seat](docs/handovers/2026-12-24-warthog-gun.md) is back, with [friendly soldiers](docs/handovers/2026-12-24-friendly-soldiers.md) to drive it, fill its seats and answer the horn. [Enemy Ghosts](docs/handovers/2026-12-24-enemy-ghosts.md) are the first enemy vehicle, and every vehicle can now be destroyed. [Lost controls are back](docs/handovers/2026-12-25-nothing-dropped.md), and the build tools are next. Start from the [enemy work handoff](docs/handovers/2026-12-23-enemy-work-handoff.md) on branch `terrain-generation`.

The first two [regional crossings](docs/handovers/2026-12-10-regional-terrain-crossings.md) passed isolated Warthog runs at lateral 220 m. The player considers these seams solved for now. Keep the tests for regressions. The [autumn baseline](docs/handovers/2026-12-10-forest-performance.md) covers a stationary view, two driving routes and live combat on foot and in a vehicle. Repeat loading and CPU time for tree detail changes improved. The [shader coverage investigation](docs/handovers/2026-12-10-ridge-hitch.md#shader-coverage) extends the ridge fix to landscape, weapons, lighting and weather. Compatibility prepares material samples before the briefing. Check the first launch separately from a repeat. Keep the 1366×768 drive and combat tests for regressions. [Roadmap](ROADMAP.md) · [Test safety and scenarios](docs/engineering/validation.md)

## On a branch, not merged

`terrain-generation` (23 December 2026) fills the autumn–alpine gap with a drivable [corridor](docs/handovers/2026-12-23-corridor.md): a bare ridge, a sheltered gully, [trees and boulders](docs/handovers/2026-12-23-corridor-scenery.md), and squads that [fight from the boulders](docs/handovers/2026-12-23-corridor-cover.md) and from [landscape rocks](docs/handovers/2026-12-23-landscape-cover.md). [Boulder groups](docs/handovers/2026-12-23-landscape-boulders.md) stand around the authored squads in autumn and alpine. The player [approved the gully fight](docs/handovers/2026-12-23-corridor-cover-approval.md). Player saves and the four landscapes are unchanged.

A [weathered Tatra valley](docs/handovers/2026-12-23-tatra-valley.md) at arc 38,000 combines real mountain elevation with procedural gullies. It has a 9 km track, forest and boulders. A [river, two lakes and grass](docs/handovers/2026-12-23-valley-water-heavy-warthog.md) follow, with a heavier Warthog ride in the F5 menu, which the player accepts for now. The Warthog has headlights, and the [freeze beside enemy groups](docs/handovers/2026-12-23-hitches-headlights.md) is mostly gone, in the player's words "but not completely".

The [Dolomites](docs/handovers/2026-12-25-dolomites.md) stand round the nearest tower at arc 25,000, from real elevation, with a 10 km road past its foot.

[Fifty kilometres to fly over](docs/handovers/2026-12-26-flyover-and-plane.md) run from that tower to the next, arcs 25,000 to 75,000 at full width, loading as you fly. Past Cork's end at arc 48,600 it is also solid ground, with no trees or buildings yet. A plane can be flown, landed and left: Esc, Play, Fly over the new land. The player ended a 54-minute session on foot at arc 73,700. Their verdict on the ground and the plane is pending.

To play this branch use the **Possession Terrain** desktop shortcut, which starts `C:\Games\possession-terrain\game`. An uncommitted `game/override.cfg` there selects the player's saves for this build, so keep it. The Possession and Wilderness Demo shortcuts open other copies without this work.

**Cost to weigh before merging:** on the i5-10210U with Intel UHD, adding trees and boulders took the scripted drives from 47 to 38 fps in the gully and from 49 to 44 on the ridge. These are single runs against the bare corridor. The corridor has not been compared with `main`. The saved layout has no enemies in the corridor.

## Continuing a session

Run `python -B tools/departments.py start` in the project root for the newest handover, unfinished work and reviews due. Use the [maintenance guide](docs/engineering/departments.md) for recording a change. The repository holds the record across sessions.

## Start a task

1. Read the [current design](docs/design/current.md) and [decision guide](docs/design/decisions.md). Earlier documents describe several generations of the project.
2. Select the [lead department](docs/departments/README.md) and read its brief. Confirm actual dependencies from the scene before changing code.
3. Follow the [development workflow](docs/engineering/workflow.md) and [recovery notes](docs/engineering/recovery.md). Run `python tools/project_audit.py --terrain` for a static check.

**Preserve** the DEM junction, the four player layouts and their sidecars, Godot settings, comparison launchers and historical worktrees. Leave unattended asset generation paused. Never use a player shortcut as an automated test fixture.
