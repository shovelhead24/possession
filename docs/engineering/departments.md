# Keeping a department current

The repository carries the project between sessions. The person or agent doing the work maintains the record. The department stays responsible when the contributor changes. Consult another brief when the change affects that department. One integrator reconciles shared changes and closes the session.

## Start in Possession

From the checkout containing [AGENTS.md](../../AGENTS.md), run the following with Git and Python 3.10 or later.

~~~powershell
python -B tools/departments.py start
git status --short --branch
~~~

Read the reported handover and the [current status](../../STATUS.md), [ownership index](../departments/README.md) and [workflow](workflow.md). For a specific department, run the same command with its key, for example `python -B tools/departments.py start world`. The filtered view finds the latest record involving that department. Read its brief, the linked source and relevant [decisions](../design/decisions.md). Match the branch, scene, launcher and saved state to the task. Use [test isolation](validation.md) for all game tests.

The report compares the current tree with the last committed handover along the first-parent history. It includes checkpoints, uncommitted changes and new files Git can see. It sets aside unstaged Godot cache, UID and import churn. Check Git separately for those files. In a checkout without a previous record the initial comparison starts at HEAD. Use a full clone for history. A report of open work is a prompt to inspect it. Preserve other contributors' changes.

## During work

- **Lead** the behaviour being changed. Confirm the file maintainers and add collaborators for effects the path list cannot infer. For example, a World change can affect Physics without touching a vehicle script.
- **Update the brief** when advice for the next contributor changes. Keep the current implementation, known issues and interfaces accurate. Record the reason for a decision, useful failed attempts, performance evidence and the next regression check. Remove obsolete instructions from the current brief and preserve their history in Git. Link substantial findings to a dated handover.
- **Keep shared decisions in one place.** Use the [decision guide](../design/decisions.md) for changes spanning systems. Change [status](../../STATUS.md) for the playable build and [roadmap](../../ROADMAP.md) for priorities. Record evidence separately from player approval.
- **Check the ownership register.** Assign new world sources, remove obsolete paths and record transfers. The audit consults both old and new owners. It routes other paths using the ownership index and sends unknowns to Architecture for triage.

## Close or pause a session

Use a short unique name and the lead's key. These commands illustrate an investigation. Running draft creates one Markdown file and refuses to replace an existing one.

~~~powershell
python -B tools/departments.py draft crossing-observations --lead world
~~~

Fill in the new file in `docs/handovers`. Keep the generated base revision. State the branch, scene or tool, reproduction, changes, reasoning, failures, test commands, fixture locations, measurements, limits, risks, rollback and the next concrete step. Say when a check was skipped. Leave an honest partial result if interrupted. Avoid credentials, personal paths and raw logs. A research session can have a handover even if no code changed.

Each department gets one line. The key is its brief filename without the extension. Use the generated format and one of these dispositions.

| Disposition | What the reviewer did |
| --- | --- |
| checked | Compared the change to the brief. Explain why the advice still holds. |
| updated | Edited the brief in this change. Summarise the new guidance. |
| reviewed | Completed the full maintenance review below. Give the evidence and any corrections. This resets the review clock even when the brief needed no edits. |

Include the lead and all affected departments. Add any collaborators the tool missed. Give a reason on every line. For example, `- physics | checked | The capture reads wheel contacts without changing support or tuning.`

~~~powershell
python -B tools/project_audit.py
python -B tools/departments.py check
~~~

Inspect the diff. Stage only the intended changes and the handover when committing. For a shared working tree use `draft ... --staged` after staging the intended files to scope the draft. Check the actual index separately.

~~~powershell
git diff --cached --stat
python -B tools/departments.py check --staged
~~~

Both modes include committed checkpoints since the previous handover. The staged mode reads the index for new notes, ownership and briefs. After integration run `start` again. If the base changed, reconcile intervening work and regenerate or edit the uncommitted handover. Correct a committed record in a new note. Keep the working record local until publishing is authorised.

## Local Git support

Run `python -B tools/departments.py install-hook` once per trusted clone to enable the [pre-commit hook](../../tools/hooks/pre-commit). It leaves custom hook paths, existing hooks and Git LFS alone. A checkpoint without a handover prints a reminder and can proceed. A commit containing a handover runs the staged check and blocks incomplete records. The hook reads the local Python tool. Use the manual commands in clones with custom hooks. Installation is local and Git does not distribute active hooks on clone.

The command checks structure and coverage. A contributor still has to verify the evidence, review shared effects and record failed experiments. To test the workflow itself, run `python -B tools/tests/test_departments.py`. The tests use disposable repositories.

## Full maintenance review

Session start lists departments due for review every 30 calendar days, beginning 10 December 2026 or the latest committed full review for that department. Architecture coordinates the queue. Take the relevant due department first. A due date never blocks a game change. There is no background job.

1. Compare the brief and file assignments to the live code, active scene and latest handovers. Inspect changed boundaries with other owners.
2. Check outstanding problems and prior failed approaches. Keep the scope of old measurements explicit. Reproduce the acceptance check when practical and state what remains untested.
3. Correct stale advice, references and ownership. Preserve decisions still protecting a working comparison, saves or the small initial download.
4. Record the sources, result and next check in a dated handover. Use `reviewed` only for departments that received this full pass.
