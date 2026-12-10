# Who owns a change?

Pick one lead for the change. Consult another department when its inputs, output or saved data would change. Responsibility stays with the department as people and agents rotate.

| Lead | Scope |
| --- | --- |
| [Architecture and integration](architecture.md) | Scene startup, lifecycle, system boundaries, build identity and recovery. |
| [World](world.md) | Ring coordinates, data sources, surface queries, streamed ground, collision publication and persisted deformation. |
| [Environment](environment.md) | Regional character, ecology, vegetation placement, weather, water, sky and daylight behaviour. |
| [Rendering](rendering.md) | Frame cost, shaders, shadows, batching, lighting, texture residency and transitions between levels of detail. |
| [Physics and vehicles](physics.md) | Rigid bodies, suspension, steering, traction, impact response and reliable vehicle occupancy. |
| [Characters and animation](characters.md) | Rigs, retargeting, held-object contact, locomotion, attack poses, ragdolls and creature audio. |
| [Combat](combat.md) | On-foot control, weapons, aim behaviour, damage, obstruction, explosions and the tactical exchange. |
| [Intelligence](intelligence.md) | Perception, squad tactics, navigation, morale, patrol execution and predator decisions. |
| [Operations and campaign](operations.md) | Objectives, communications, forward positions, authored consequences and persistence of encounter outcomes. |
| [Art production](art.md) | Visual direction, proportions, materials, model and rig sources, procedural geometry and asset acceptance. |
| [Authoring tools](tools.md) | Construction, terrain and vegetation brushes, actor placement, authoring controls, layout formats and undo. |
| [UI and player interaction](ui.md) | Player controls, remapping design, controller focus, device recovery, HUD, reticles, menus, briefings, map interaction and accessible feedback. |
| [Quality assurance](qa.md) | Reproduction, benchmark validity, save isolation, diagnostics, regression evidence and visual evaluation. |

## Continuing the work

Each brief doubles as instructions for the next specialist. Read its evidence, interfaces, maintenance guidance and next acceptance check. Its filename without the extension is the department key. Run `python -B tools/departments.py start rendering` for an example. [Maintenance and handover](../engineering/departments.md) explains what to update, how to record a check and when to review a whole department.

## File coverage

[World file register](world-files.json) assigns a primary maintainer to each script, scene, shader, shader include and JSON file under `game/world`. The paths are relative to that directory. The lead for a specific behaviour can differ from the file maintainer. For example, Intelligence coordinates changes to `aliens/trex.gd` while Characters leads a foot-contact correction. Record new paths in the same change and check with `python tools/project_audit.py`.

| Other paths | First contact |
| --- | --- |
| `game/project.godot`, root scenes, inherited scaffolding, shared APIs and uncategorised files | Architecture. Route to the relevant specialist once the active scene is known. |
| `game/benchmarks`, `game/tests`, historical probes and test logs | QA. Bake tools also need the owner of the destination assets. |
| `game/mocks/dem`, `tools/dem`, `game/assets/showcases` | World. Keep the shared source read-only. Environment reviews scatter and biome changes. |
| `game/assets` outside showcases, `assets`, `model-workshop`, `scripts/model-worker`, `game/pipeline` | Art production. Rendering reviews runtime shaders. The installed worker lives outside Git. |
| `game/addons` and development helpers | Tools. Architecture reviews build or automation changes. |
| `prototypes/first-operation` | Operations for the reference build. Combat and Physics review ports of their respective systems. |
| Design, narrative and approval | Creative direction rests with the player. Operations maintains narrative constraints. Architecture maintains [the decision guide](../design/decisions.md). |

## Examples of shared work

- **An enemy sees through a tree.** Intelligence reproduces the sight query. Environment supplies crown data. Rendering confirms that the visible tree agrees with the query.
- **The relay seems broken.** Operations checks the actual link and remaining support. UI checks whether the player can tell the difference. QA exercises both states.
- **A vehicle falls through a seam.** World checks terrain publication first. Physics records wheel contacts. Tools checks whether an edit introduced the gap.

[Workflow](../engineering/workflow.md) · [Status](../../STATUS.md) · [Current design](../design/current.md)

[Earlier documents by department](background.md)
