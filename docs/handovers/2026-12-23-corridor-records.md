# Corridor added to status, roadmap and decisions

Lead architecture
Base f6f68bf4094a11f7312dffbee20d173bfbe507a2

## Scope

Records only. One pointer comment in cover.gd, no behaviour change.

## Findings

- STATUS.md now lists the unmerged corridor and its frame rate cost.
- ROADMAP.md milestones 2 and 3 list what the corridor covers and what stays open.
- The squad cover rule is in the combat decisions, without tuning values.

## Evidence

Statements come from the 23 December corridor handovers. No new game tests or measurements, apart from a tactics test after the comment.

## Status

- Implemented — Status, roadmap, decision and index.
- Tested — check_dynamic_tactics.gd passes.
- Visual — Not applicable.
- Player approval — The player asked for these gaps to be filled. The wording has not been reviewed.

## Next

Update STATUS.md again when the branch merges.

## Departments

- architecture | checked | Status, roadmap and decision index agree with the handovers.
- intelligence | checked | Decision matches the cover code.
