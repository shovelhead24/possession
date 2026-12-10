# Reproducing Possession

For current development, use a fresh checkout of `main` and restore LFS plus the independent terrain inputs described below. Keep the archived Wilderness branch at fc056a4 as a reference. The main build selects the Wilderness scene directly and uses the Possession profile for all four layout files. The audit below describes the pre-migration installation.

**Audit baseline — 9 December 2026.** GitHub advertised `fc056a4e3cd77b6a04e1af48e4c83fd56f0eaa40` on `wilderness-demo`. The independent checkout and four worktrees of the original repository have different Git metadata. A branch name in one clone says nothing about uncommitted work in another.

## What a fresh checkout needs

1. Use a new directory and Git with LFS. Select main for development, or fc056a4 on wilderness-demo to reproduce the historical baseline. Resolve LFS content. Confirm the actual binary files match their LFS object IDs. The audit verified 35 local Wilderness files. Remote LFS availability still needs a clean retrieval test.
2. Supply the separate terrain input set under `game/mocks/dem`. The original Wilderness checkout uses a junction to the older repository's ignored directory. The Possession development checkout uses a separate physical copy restored from the terrain archive. Treat it as read-only. For any operation that might modify inputs, use an independent physical copy. The audit recorded 296 files totalling 5,786,024,367 bytes. Preserve the manifest and verify the source independently. The [terrain loader](../../game/world/unified_terrain_field.gd) reads Millstreet JSON and 16-bit heights. Backdrop and satellite paths need additional regional data.
3. Run `python tools/project_audit.py --terrain` from the checkout root with Python 3.10 or later. This checks ownership, key links, briefing and selected input sizes. It cannot certify all source data or game behaviour.
4. In a separate Windows test profile with empty Godot user data, import the project using Godot 4.5.1 Compatibility. Resolve missing dependencies before launching. The repository still tracks some generated `game/.godot` entries. A future clean-import experiment should compare a disposable copy without those caches to the existing reference. Avoid committing cache cleanup until that passes.
5. Follow [test isolation](validation.md). Start `game` with `res://world/wilderness_demo.tscn` explicitly. Compare the visible briefing, forest, vehicles and combat with the current reference. Measure first-run generation, subsequent startup and disk use. Record all missing inputs. A clean rebuild remains unverified.

## Preserve separately

- Four layout selections, all sibling sidecars, backups and the applicable Godot user-data settings. Match them to their original build. Treat unknown files as valuable until classified.
- Original `tools/dem` downloads and processing inputs. Production scripts are versioned, but the local working data may not be reproducible from them today.
- The model workshop's review history, paused external worker, configurations and queue. Restrict machine-specific records to local storage.
- The historical comparison launchers and original worktrees. The local raw preservation branch carries the same three large payloads as LFS in the preserved sandbox. Its commit identity and five local tag names still need independent preservation. A separate workshop worktree has uncommitted profiling changes.

## Proposed changes awaiting a recovery trial

First inventory and back up the source set, saves, unique refs, LFS objects and outstanding edits to an independent destination. Verify restoration. Then consider excluding tracked engine caches through a dedicated reviewed change, establishing a reproducible terrain input package and designating a stable release. Keep all existing directories and resource paths throughout the trial. A Git bundle alone does not capture LFS payloads, uncommitted work, ignored data or player saves.
