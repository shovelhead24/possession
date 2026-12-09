# Possession | Development status

**Start here for Wilderness.** The integration branch is `wilderness-demo` in the independent Wilderness checkout. Source baseline reviewed on 9 December 2026 at `fc056a4`. GitHub advertised that same branch tip. Recheck the branch, working tree and launcher at the start of each session.

| Question | Answer |
| --- | --- |
| What do I launch? | Godot 4.5.1 Compatibility on Windows, project `game`, explicit scene `res://world/wilderness_demo.tscn`. The editor default is `tree_demo.tscn`. The desktop shortcut uses live saves. |
| What works together? | Wilderness assembles the earlier demos, four detailed landscapes, 22 tree forms, editable local terrain, construction, actors, vehicles and combat. Availability varies by site. This is a source inventory. |
| What is still separate? | The tactical sandbox in `prototypes/first-operation` has relay logic. A complete relay operation in Wilderness remains a goal. |
| What is approved? | Preserve every comparison build. No project-wide stable release was designated in this audit. Promotion requires a named player-approved build and a recovery check. |
| What changed here? | Documentation, responsibility assignments and an offline checker. No gameplay or performance change. No new Godot run or visual approval. |

## Next playable result

Reproduce the reported terrain seam while driving and establish frame times for a forest traversal and a live firefight. Keep the scene, run settings, route and symptoms with the results. [Roadmap](ROADMAP.md) · [Test safety and scenarios](docs/engineering/validation.md)

## Start a task

1. Read the [current design](docs/design/current.md) and [decision guide](docs/design/decisions.md). Earlier documents describe several generations of the project.
2. Select the [lead department](docs/departments/README.md) and read its brief. Confirm actual dependencies from the scene before changing code.
3. Follow the [development workflow](docs/engineering/workflow.md) and [recovery notes](docs/engineering/recovery.md). Run `python tools/project_audit.py --terrain` for a static check.

**Preserve** the DEM junction, the four player layouts and their sidecars, Godot settings, comparison launchers and historical worktrees. Leave unattended asset generation paused. Never use a player shortcut as an automated test fixture.
