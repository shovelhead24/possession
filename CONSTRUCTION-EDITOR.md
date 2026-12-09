# Construction editor — Rebuild Demo

Open the **Rebuild Demo** desktop shortcut, press **F1**, then choose **Construction…**.
This adds the requested building workflow to the existing terrain/tree editor.

## Build and edit

- Choose Wall, Long wall, Doorway, Sliding door, Hinged door, Window wall, Floor 4 × 4, Floor 8 × 8, Ramp, Block, Pillar, or Building. Aim and click to place the preview. Esc cancels it.
- Click a placed construction part to select it; Shift-click adds/removes parts. Joined groups select together. G moves the selection, Ctrl+D copies it, Delete removes it.
- **Snap**: grid off / 0.25 / 0.5 / 1 / 2 / 4 metres; rotation steps 1 / 5 / 15 / 30 / 45 / 90 degrees. Face snapping aligns the centres of the bounding faces without a gap. Choose an explicit target face for thin floors, or use the face you aim at. Matching the target orientation makes repeated modular pieces align.
- Q/E rotate yaw. **Transform** provides all three rotation axes, exact ring-world coordinates, local-axis nudges, and Join / Separate. Shift-wheel raises/lowers a held preview. Float mode holds the preview 15 metres in front of the camera.
- **Join** makes a logical assembly: its parts retain their geometry and collision, but move, rotate and copy together. It does not merge meshes or remove interior faces. Separate restores individual selection.
- **Snap → Colour** has twelve swatches. Click a swatch to recolour a preview, selected part or selected group. A white border indicates the selected swatch. Colours persist and can be undone.
- Phased placement allows overlaps while editing. Turning it off checks for collisions on placement and precise transforms. Construction frames stay fixed and solid in play; door leaves move when used. There is no loose, gravity-driven prop mode in this release.
- RMB + WASD flies; Space/Ctrl moves vertically; Shift moves faster. F1 returns to driving or walking. Terrain & trees returns to the existing editing tools.

Ctrl+Z/Y operate on construction while Construction is selected. There are 64 construction undo steps. **Ctrl+S** saves terrain, trees and construction. Layout → Reload construction reloads the saved layout and is itself undoable.

The original automatically placed demonstration building is still a separate showcase. To edit a building, place one from the palette. The palette building is a single prefab; Separate breaks user-created groups, not the prefab's internal walls.

## Saves and performance

Construction saves automatically load from:
`%APPDATA%\Godot\app_userdata\Rebuild Demo\construction.json`.
The file records object identity, part, colour, group, ring coordinates and orientation; writes use a pending file and backup. Invalid or mismatched saves retain the current layout. Tests override this path with `--forge-file=...` and use copied terrain/tree saves.

Opaque parts share meshes and spatial MultiMesh batches by part, colour and shadow band. Visual range is 650 m; shadows are bounded to 140 m. Collision is kept near the car/player (120 m) and editor camera (220 m), with up to 12 new bodies per physics tick. Colour-only changes retain collision bodies. The editor exposes no artificial placement-count cap, but dense geometry, many colours and collision shapes still consume frame budget. Layout snapshots and undo history remain in memory; this is not disk-paged world storage.

The rendering and object-collision checks are separate from terrain collision. Distant render culling does not simplify the shape of nearby construction. Placed parts retain their authored pose after terrain edits rather than automatically following the changed ground.

Multiplayer editing, game-mode objectives, user scripts, general moving machinery and full Halo: Reach feature parity are not implemented. The design reference was [Bungie's archived Forge World Q&A](https://halo.bungie.org/misc/ferrex_forgeworld_answers_20100722.html); grouping and undo are additions for this rebuild.

## Validation

The core test covers all ten meshes, rotated face snapping, joined relative transforms, undo/redo, save validation, 5,021 spatial records including a ring-seam query, and actual doorway/ramp collision. The rendered integration test covers placement, joined rotation/nudge, duplicate-group identity, cancellation, delete/undo/redo, fixed versus phased placement, colour changes and persistence, collision retention during recolouring, and editor mode transitions. The screenshots and machine-readable results accompany this guide.

### Measured construction sample

Intel UHD Graphics, Godot 4.5.1 Compatibility, actual viewport 1366 × 749, uncapped. Each stationary case used 90 warm-up frames and 300 measured frames with the same camera. The stress case added 1,000 identical walls to a six-part mixed-colour layout; it is not a worst-case mixed-palette or moving-route test.

| Case | Average FPS | Mean ms | p95 ms | p99 ms | Draw calls |
| --- | ---: | ---: | ---: | ---: | ---: |
| Construction hidden | 108.8 | 9.191 | 11.319 | 13.448 | 388 |
| Six parts | 108.9 | 9.182 | 11.025 | 14.067 | 401 |
| 1,006 parts | 106.0 | 9.432 | 13.977 | 17.505 | 404 |

The stress population used 11 construction batches and 218 nearby colliders. Those parts were temporary test data and were not added to the player's world. The view did not meet the 120 FPS / 8.33 ms target even with construction hidden. Short-run timing varies; these measurements establish the observed cost of this sample, not a guarantee for arbitrary layouts.

## Snapping revision / 2026-10-15
Magnetic placement preserves orientation. Ordinary snapping follows the aimed face position. Hover the cyan face-centre marker (gold when selected), then click to align both bounding-face centres. Angled faces retain their angles, so centre alignment can overlap geometry when Phased is enabled. Transform selects 15/30/45/90-degree steps for Rotate X/Y/Z and Q/E.

## Edge magnets and development reload / 2026-10-16
The held mesh is the placement cursor. Snap > Align camera-nearest overlapping edge aligns the projected boundary of the moving piece to the nearest edge of the contacted bounding face. It retains rotation and highlights the chosen edge. Oriented-box overlap also finds targets just beyond the mouse ray; excluded moving pieces cannot snap to themselves. Face-centre selection takes priority. Angled pieces align their projected boundary, not their edge direction; ramp/building snaps use bounding boxes.

Ctrl+F6 with F1 open, or Layout > Reload development changes, updates construction parts, batches/collision, construction/actor editor UI and actor preview code. Terrain, trees, camera, live actors, in-memory layouts, undo stacks and move/copy drafts remain. One restart is needed to install this mechanism. It is a source-build development control; it does not reload AI, weapon, terrain or base editor code. No save file is loaded or written by the reload. It performs a separate parser check first and reports failures in the editor.

## Working doors / 2026-10-29

In Wilderness Demo, choose **F1 → Construction → Sliding door** or **Hinged door**. Both have a 4 × 3 m frame and a roughly 2 × 2.4 m passage. The original **Doorway** remains an empty frame. Doors support the same placement, snapping, rotation, colour, grouping, copy, undo and save controls as other parts. Construction now recognises the four landscape demos as loaded terrain for placement and collision.

Return to play with F1 and exit the vehicle with E. Aim at the doorway within 3.5 m and press **F**, or **X** on a controller, to open or close it. An on-screen prompt shows the available action. The sliding panels retract into their side frames; the hinged leaf swings through 90 degrees. Leave swing clearance when building. Doors cannot be used through solid walls. Closing onto an obstruction reopens the door; an obstruction while opening stops it, and F can reverse it.

Moving leaves have physical collision. Their open state survives recolouring, moving and distance streaming during play. The layout saves the door type, pose, group and colour; a fresh session starts doors closed. Dynamic doors stream separately from static construction batches and stop running animation updates when idle.

## Complete Structure catalogue / 2026-10-30

Wilderness Demo adds procedural counterparts for all **112 entries** on the
[Reach Structure reference](https://www.halopedia.org/Forge_objects_in_Halo:_Reach/Structure).
The catalogue includes 26 building blocks, 21 bridges/platforms, 11 buildings,
16 decorations, 12 doors/windows/walls, 15 inclines, 10 natural pieces and the
alignment grid. The two Tempest rock variants are included.

Open F1 → Construction. **Category** selects a family; **Search all parts**
searches the entire palette, including the original twelve parts. Clear the
search to return to the chosen category. **Core & working doors** contains the
original construction and the moving sliding/hinged doors. Catalogue Door and
Door, Double are static architectural openings. Every catalogue part supports
the existing placement, snapping, rotation, colour, grouping, copy, undo and
schema-1 save/reload workflow; old layouts keep their original part IDs.

These are original procedural interpretations with adapted dimensions and
detailing, built around a 4 m horizontal module and 3 m storey. They are not
extracted Reach models or exact replicas. Geometry recipes and rock seeds stay
in source so the set can be regenerated. Rendered convex components also drive
collision and weapon obstruction; hollow passages remain open. Glass surfaces
use a separate transparent material while their frames stay opaque. Meshes are
built on demand and cached; browsing the catalogue does not spawn world objects.
