# Department maintenance and session handover

Lead architecture
Base b220c71ef3b998d1ea64b9b5eb078ed797be0831

## Scope

On main, the ownership audit could identify an unassigned file but a new session had no reliable way to find the last investigation or tell which departments needed review. This change covers documentation and development tools. The active game scene remains game/world/wilderness_demo.tscn.

## Findings

Use a dated record as the checkpoint for the next contributor. Keep enduring advice in the department brief. The Git comparison includes work committed since the last handover and reads both sides of ownership transfers. Check the index independently so that a local note cannot satisfy the commit check. Leave ordinary checkpoint commits available.

The earlier decision guide still pointed to Wilderness as the development build. It now distinguishes Possession on main from the preserved comparison branch. All 13 briefs gained specific maintenance guidance. This was a process update. Full code reviews remain on the 30-day schedule.

## Evidence

- `python -B tools/tests/test_departments.py` passed five disposable Git scenarios. The first run exposed CRLF handling in committed records. Normalising line endings fixed it. The hook test needs a working Git shell on Windows.
- `python -B tools/project_audit.py` passed with 242 assignments. The initial start report found all 13 affected departments and set aside 361 pre-existing Godot metadata paths.
- The record checker verifies structure and scope. A human or agent still evaluates technical claims, cross-system effects and whether tests were sufficient.

## Status

- Implemented — Session commands, brief guidance, review reminders and a local hook installer.
- Tested — Disposable Git repositories and a static audit in the development checkout.
- Visual — No player-facing change. Godot was not launched.
- Player approval — Workflow requested. No game release or visual result submitted for approval.

## Next

When terrain work begins, World leads reproduction of the reported distant seam. Capture the route, ring coordinates and direction before editing. QA should preserve the case. Compare the rendered surface with Physics contacts. No cause has been established.

If the process needs revision, keep the dated records, review the specific tool diff and preserve existing Git LFS hooks. The locally installed pre-commit hook is separate from tracked files.

## Departments

- architecture | updated | Coordinate the review queue and verify launch identity after integration changes.
- art | updated | Preserve source, recipe and real-scale capture evidence.
- characters | updated | Tie movement evidence and contact fixes to specific rigs.
- combat | updated | Preserve targeting and hit evidence across spawn orders.
- environment | updated | Track procedural and painted populations separately.
- intelligence | updated | Report candidate counts and route delays with the actual sensory conditions.
- operations | updated | Distinguish demonstrated mission persistence from proposed campaign behaviour.
- physics | updated | Relate contact loss to vehicle tuning and surface readiness.
- qa | updated | Test the session checker against incomplete and complete records in isolation.
- rendering | updated | Preserve the performance rebuild history and the small initial download goal.
- tools | updated | Document write scope, retries and preservation of existing hooks.
- ui | updated | Record resolution, input device and overlapping prompts.
- world | updated | Preserve edits and identify the first failing crossing before attributing a cause.
