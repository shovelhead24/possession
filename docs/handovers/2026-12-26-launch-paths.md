# Which shortcut opens which build

Lead architecture
Base 168bd42c2b41a10e88e746361c94fa3ec6976e21

## Scope

Branch terrain-generation. Completes the record of commit 168bd42, which was pushed without the architecture review its status, decision and vehicle guide changes needed.

## Findings

- The department check reported INCOMPLETE for 168bd42 and returned a failing code, but the shell went on to commit. The missing line was the only fault. This is the second time today, so the architecture guide now says how to chain the check.
- The same guide now records the launch path of this build.

## Evidence

Both gates pass on this commit, checked before committing. Documents only.

## Status

- Implemented — One guide paragraph and this record.
- Tested — Gates only.
- Visual — Not applicable.
- Player approval — Pending for the ground and plane.

## Next

Get the player's verdict on flying and on the ground close up, then choose between tuning the plane, trees on the new ground, and the rest of the ring.

## Departments

- architecture | updated | Launch paths and how to chain the check. Status, decisions and vehicle guide of 168bd42 reviewed.
