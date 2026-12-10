# Development workflow

## Choose the build

| Class | Purpose | Rule |
| --- | --- | --- |
| Stable | Reproduce an experience the player has approved. | Record exact commit, scene, settings, dependencies and approval. Preserve its launcher. The audit did not assign a new stable label. |
| Development | Integrate features in Possession. | Work from `main` and its explicit scene. Verify the actual checkout and uncommitted changes first. |
| Experiment | Investigate a change in isolation. | For risky or concurrent work use a separate branch and worktree or independent copy with an isolated user-data directory, test layouts and output. Bring back only reviewed changes. |

The old comparison builds are evidence of a staged performance reconstruction. Do not remove duplicated implementations based on their names. Identify who calls them and measure any benefit of replacing them.

## Before editing

1. Check `git status --short --branch`, `git rev-parse HEAD`, `git worktree list` and the intended scene. Inspect outstanding work in the affected files. Record a recoverable checkpoint before restructuring.
2. Choose a [lead](../departments/README.md). Write down the observed problem, expected result and one way to detect a regression. If a change crosses a boundary, agree on the data or event shared between systems.
3. For parallel work give each contributor distinct paths and private fixtures. Name one integrator for shared files and the final full-scene run. Worktrees share Git history and can still share Godot saves.
4. Start with a small reproduction. Return to the actual launcher scene using the [isolation protocol](validation.md). Check the behaviour that motivated the task.

## Integration and handover

- Review only the intended changes. Avoid sweeping generated imports, cache churn, local logs or personal settings into a change. Retain required metadata and generated resources deliberately. Do not untrack files automatically.
- If the player sees a change in Possession, update [its briefing](../../game/world/wilderness_demo_brief.json) with date, test goal, changes and controls. Set the path before adding the loading node. Check the displayed result. Other builds use their own briefings.
- Verify failures time out, only owned processes stop, and saved data is unchanged. Check startup, frame time, shutdown and the corresponding comparison when relevant.
- Update the affected department brief for new constraints or failed approaches. Link a cross-system decision in the [decision guide](../design/decisions.md). Update [status](../../STATUS.md) when the integration target or result changes. Keep one current backlog in [the roadmap](../../ROADMAP.md).
- A local test never requires a push. Treat publishing, changing launchers, moving the demo or promoting Stable as separate actions. Confirm the player’s intention before replacing a preserved build.

## Handover template

Use the [maintenance guide](departments.md) to create the dated session record and check all affected departments. A checkpoint can span several commits. Finish with one handover covering the whole change, including any unresolved questions.

| Record | Capture |
| --- | --- |
| Scope | Lead, collaborators, branch, revision, scene and relevant working changes |
| Symptom | Reproduction, expected behaviour and previous measurement |
| Change | Files, decisions, alternatives attempted and reason for selection |
| Evidence | Commands, isolation paths, settings, outputs, timing spread, warnings and failures |
| Status | Mark implemented, tested, visually verified and player-approved independently. Give the scope of each. |
| Remaining | Known risks, how to revert the specific change and the next experiment |
