# Guides for the fly-over ground and plane

Lead world
Base 4055f15c09caa1adba7fe8f3fed38cd025236fda

## Scope

Branch terrain-generation. Completes the record of commit 4055f15, which was pushed although the staged department check reported INCOMPLETE.

## Findings

- [The earlier handover](2026-12-26-flyover-and-plane.md) marks nine departments updated, but no department guide had changed. Read those rows as checked. The check's failing result was hidden by a shell pipe; only the wording of those rows failed.
- The world and physics guides now describe the new ground and the plane.

## Evidence

Both gates pass on this commit. No game file changed, so the results in the earlier handover stand.

## Status

- Implemented — Two guide paragraphs and this correction.
- Tested — Gates only.
- Visual — Not applicable.
- Player approval — Pending for the ground and plane themselves.

## Next

Fly it, then decide on the rest of the ring. Rollback: revert this commit, and 4055f15 for the ground and plane.

## Departments

- world | updated | Fly-over ground described.
- physics | updated | Plane described.
- rendering | checked | Ground shader and warm-up.
- art | checked | Plane model and baked pages.
- ui | checked | Fly buttons, readout and briefing.
- tools | checked | Bake script and F1 list.
- qa | checked | New check.
- architecture | checked | Scene creates the ground; file map extended.
- combat | checked | Plane strength; no getting out in the air.
