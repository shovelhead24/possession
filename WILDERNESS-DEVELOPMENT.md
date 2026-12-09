# Wilderness development: generation and editing

## Rare-tree layer — December 9

Twelve deterministic forked, wind-bent, broken-topped and old/sparse tree
recipes extend the ten regular forms. The default 4.5% quota counts natural
and painted trees while preserving saved painted species. A global seeded
ring-space plan excludes nearby repeats; pooled site/model/LOD visuals retain
source roots and the original SDF-cleared trunk collision. All nineteen pine
and rare forms use the reproducible multi-angle atlas pipeline. See
WILDERNESS-RARE-TREES.md for the recipe files, spacing, controls and focused
validation scripts.

This checkout starts from the pushed Performance Demo. The four showcase scenes
and the terrain and material generators remain in the repository. The new
`wilderness_demo.tscn` uses them without rebaking or overwriting them.
The project name is Wilderness Demo so its `user://` settings and caches are
separate; the shortcut also selects separate copies of all four player saves.

## Existing construction pipeline

- `game/benchmarks/bake_showcases.gd` constructs 4.8 km heightfield scenes in
  25 m samples and blends the edges against the existing backdrop. It writes
  triangle meshes, collision, water and scatter to `game/assets/showcases/`.
  Its broad noise uses seed 441, frequency 0.0017, four octaves; fine noise
  uses seed 746, frequency 0.014, three octaves; placement seeds are 1600 plus
  the showcase kind. The four terrain profiles and their peaks/basins are in
  `raw_height`, with base height derived from the source backdrop.
- `game/benchmarks/refine_showcase_assets.gd` produces the additional material,
  character and scatter refinements. The macro field uses seed 8173; character
  fields use 1937 plus 317 times the showcase kind. Its masks use geometry,
  water proximity, slope and layered noise. It also embeds original scatter
  source metadata so thinning and height refinement can be repeated.
- `game/world/showcase_terrain.gdshader` combines the saved fields with the
  material textures. `tools/bake_local_biome.py` generates the separate local
  play area's biome mask. Wind uses a saved spatial breakup field.
- Wilderness adds a second rotated sample of the same breakup field, blended
  by the existing macro mask. A fixed per-site phase is assigned in
  `wilderness_demo.gd`; the underlying saved noise and character masks remain
  intact. This is a shader-time variation, not a new baked landscape recipe.

These scripts write to the showcase asset directory. Do not run them against
the only copy of an accepted landscape: bake into a separate checkout or copy,
compare its assets, and retain the originals. The refinement requires a real
rendering device: the headless renderer does not preserve MultiMesh transforms.
The seed list is an inventory, not a claim that bit-identical reproduction has
been established; the Godot version, backdrop data, source images and exact
script versions also matter. A fresh independent rebake and comparison remain
to be performed.

## Terrain editing, October 28

The home terrain retains `terrain_drive_destruction.gd` and its original SDF
recipe, edit cache and save. The four baked showcases now use a separate SDF
backend, `showcase_sdf_edits.gd`, selected by the F1 editor and explosive
impacts. `showcase_height_source.gd` reads each accepted scene's 193-by-193
samples and reproduces its triangle interpolation. `showcase_sdf_patch.gd`
replaces affected complete 25 m base cells with 1.25 m volumetric samples;
replacement visual and collision resources are staged before they are swapped.
Base scene hashes identify the terrain to which an edit recipe belongs.

Showcase recipes are saved beside the selected home terrain save as
`terrain-drive-edits.json.showcases.json`, with an independent undo/redo
history. The original terrain and scene assets are not overwritten. A mismatched
or invalid recipe is rejected without replacing the existing terrain or save.
Showcase edits stay inside the landscape boundary; brush radius is limited to
32 m, mountain height to 32 m and tunnels to 100 m. The home terrain's existing
limits remain unchanged. Large edits can take several seconds to build.

Scatter within an edit footprint is suppressed and restored on undo. Painted
grass records retain the local terrain recipe supporting them: newly painted
grass can sit on edited ground, while stale floating records are hidden and no
longer block repainting. Legacy placements matching published collision are
recovered in bounded physics batches; files change only on explicit save.
Water stays at its baked level. Tree painting still targets the loaded
home terrain. The preserved bake and refine scripts above remain the source of
the original procedural generation; this edit bridge does not rebake them.

Isolated tests include `check_showcase_sdf_tools.gd` (tools, seams, attributes,
undo/redo and rejected oversized edits), `check_showcase_explosives.gd`
(actual grenades and rockets, collision, saves, origin shift and chunk boundary)
and `check_all_showcase_explosives.gd` (all four accepted bases). The old
streamed-terrain grenade, rocket and editor tests also pass. A rendered
`check_showcase_sdf_visual.gd` comparison checks the edit and undo, including
restoring baked scatter and a solid scatter collider. A full-scene F1 test
checks raise, save and undo/redo with copied saves. A default 32 m mountain took
7.61 s in an isolated headless test; this is not a gameplay FPS benchmark.

## Performance observations

`profile_wilderness_compare.gd` provides a repeatable visibility comparison
using isolated saves. At 1366×768 on Intel UHD with 2× MSAA, the autumn vista
baseline varied from 32.1 to 27.7 ms per frame across repeats; disabling MSAA
measured 21.6 ms, but changes edge quality. A conditional detail-texture shader
was visually identical in the sampled Intel test, but its timing gain was not
repeatable and implicit derivatives in a varying branch raise portability
concerns, so the original shader remains. F8's full-rate vehicle probes also
have measurable recording overhead; the detailed capture remains unchanged.

The deeper October 28 pass supersedes that initial result. The terrain shader
now uses explicit, unconditional gradients with `textureGrad` inside the detail
branch. Eight paired static-scene windows measured 34.03 -> 30.59 ms at the same
1366x768 / 2x MSAA / 100% scale, with the same geometry. Near/fade captures retain
the appearance. Tree wind has a tested exact early-out where its original fade
or wind strength is zero. These rendering comparisons are not driving FPS.

`sdf_prepared_recipe.gd` accelerates the original evaluator without changing
`sdf_recipe.gd` or its save/cache identity. Cached horizontal samples, mountain
grids and bounded per-cell meshes reduced a paired 32 m radius / 32 m high
mountain from 15.254 to 2.414 seconds with byte-identical arrays. The manager
retains at most eight worker-owned builders. Collision faces and replacement
bodies are prepared off the main thread, then swapped with visuals together;
unused worker bodies are freed on failure/shutdown. Collision face snapping
matches Godot 4.5.1's original Mesh/TriangleMesh path exactly.

Recorder query/allocation reuse retains fields, rays and rate, reducing an
isolated sample from 0.698 to 0.480 ms CPU. Change-only constant ring uniforms
retain animated inputs at full rate. Tests include `check_sdf_prepared_recipe`,
`profile_showcase_sdf_patch`, `check_vehicle_trace_cpu`, `check_ring_uniform_cpu`,
`profile_showcase_publication`, the existing showcase tools/projectile fixtures,
and the final full-scene F1 fixture with copied saves. See the chat's output
`WILDERNESS-PERFORMANCE-2026-10-28.md` for conditions and practical limits.

## Edited-ground follow-up — October 29

The user's saved 44-operation recipe (41 overlapping raise dabs and 3 craters)
exposed repeated whole-history density/normal evaluation. Builders now cache
exact float64 fields and pre-stroke checkpoints, applying new operations in
their original order. The cache is bounded to 32 cells / 8 MiB of field and
mesh payload per builder. Final vertices, topology, UVs and colors retain the
pre-change geometry; normals now derive from the 1.25 m sampled field, with
ghost samples for matching gradients between edited cells.

Raise/Lower/Flatten use a 5 m live field preview while the mouse is held, then
rebuild displayed preview chunks at 1.25 m on release. Both stages publish
matching visuals and collision. Ready chunks stage immediately within a 2 ms
budget instead of inserting an unconditional frame between join and each chunk.
Input doses are retained; save/undo wait for final refinement. This is a lighter
live preview, not a claim of per-render-frame final-quality editing.

Flatten uses the first clicked ring-relative height as its locked plane. A drag
places one full-strength soft-edged stamp per spatial sample; holding still
does not stack redundant edits. Its recipe uses the existing authoritative
flatten operator, preserving save identity and history behavior.

Tests: `check_showcase_grass_support`, `check_showcase_flatten`,
`check_showcase_brush_cadence`, `profile_showcase_crater_latency`, the real
explosive fixture, and `check_wilderness_sdf_integration --edited-tools-review`.
F8 includes the showcase queue, worker, preview, and applied revision state.

## Deployable doors — October 29

Construction adds `door_sliding` and `door_hinged`, with closed procedural
previews, 4 × 3 m frames and a roughly 2 × 2.4 m passage. `forge_door.gd`
owns the fixed frame and moving AnimatableBody3D leaves. F or controller X
operates an aimed doorway within 3.5 m on foot, including the empty aperture
when open; solid geometry occludes interaction. Closing obstruction reverses
the door, while blocked opening stops safely. Idle doors stop physics updates.
Runtime visuals merge by body/material, with the same 140 m shadow band as
static construction.

`forge_world.gd` streams these separately from static MultiMeshes/colliders,
retains transient open state while moving, recolouring or streaming, and
excludes every frame/leaf RID when editing selected originals. Layout schema 1
already preserves both kinds, pose, finish and grouping; fresh sessions start
closed. Development geometry reload recreates resident doors with their open
state. Construction preview and collision now use streamer readiness, which
includes all four landscapes, instead of requiring original DEM tile entries.
Weapon obstruction caches only stationary frames, testing moving leaves at
their live pose or remembered streamed pose. Open apertures admit shots;
frames and swung-out leaves still stop them. Rebasing invalidates cached local
weapon geometry, and door roots explicitly rebase as a unit even at identity.

Tests: `check_forge_door_parts` covers closed previews, centre seam solidity,
generic editing and schema-1 save/reload. `check_forge_door_runtime` covers both
types at flat and rotated ring poses, capsule passage, blockers, movable props,
collision/shadow culling and origin shifts. `check_forge_door_world` checks
landscape readiness, no duplicate static geometry, open apertures, selection
exclusions, state preservation and hidden/distance/delete cleanup. Existing
construction core and controller checks also pass, including X priority and
one-shot door use.

`check_forge_door_weapon` verifies live and remembered leaf poses, open/closed
projectile traces, frame hits, hidden originals and rebasing for both types at
two ring orientations. Existing weapon obstruction checks pass. The rendered
`check_wilderness_doors` passed actual palette placement on showcase ground,
group editing, save/reload/undo, F input and player-capsule passage. The current
briefing and door screenshots were visually checked; a focused palette render
verified help/notice separation. All 14 live wilderness-player files retained
their SHA256 hashes; full-scene tests used independent sky-test copies.

## Complete Structure counterparts — October 30, verified November 1

The construction catalogue now covers all 112 names on the Reach Structure
reference, including both Tempest rock variants. Eight categories and global
search expose these alongside the original 12 parts. Stable reach_* IDs retain
schema-1 persistence. Dimensions adapt a 4 m plan module and 3 m storey; these
are original procedural counterparts, not extracted or dimension-exact models.

forge_structure_catalog.gd owns inventory and parameters. Shared convex
primitives feed the civil and architecture builders. Final parts use exact
transformed vertex bounds, separate opaque/glass surfaces, deterministic rock
seeds, and the same convex planes for physics and weapon obstruction. Prisms
are indexed before combining with BoxMesh to preserve every rendered triangle.
Natural pieces reuse the landscape rock texture through triplanar materials.
Visual-only stair treads sit above continuous supporting ramps. Existing
construction IDs, moving doors and player layouts remain supported.

Catalogue completeness, civil, architecture and final geometry tests pass:
112 models, 996 convex components, 5 glass entries, 180 visual-only components,
schema-1 roundtrip and 9,225 matching rotated physics/weapon rays. Actual player
capsules climb both tower flights. The rendered Wilderness integration passes
all eight category counts, native text search, representative placement from
every category, mixed grouping/copy/save/reload and legacy retention. All eight
category preview sheets were rendered and visually inspected; the final rock
material preview also passed. Tests used independent sky-test copies.

## Warthog-style vehicle counterparts — November 1

F1 Actors adds Mongoose, Ghost and Scorpion, using original procedural models
and the Warthog's paint/rubber/steel finish values. Mongoose retains four working
Wishbone wheel assemblies. Ghost uses four spring lift probes with ring gravity
and slope-relative damping, plus forward twin plasma traces. Scorpion uses four
track pods, eight suspension contacts, sixteen animated rollers and a traversing
cannon. Frame budgets retain merged rigid material meshes and bounded animation.

Actor schema 1 includes the three stable kind IDs, parked/patrol modes and
existing move/copy/undo/save behaviour. Streaming preserves occupied bodies;
Ghost respawns restore an exact saved pose, with extra spawn clearance applied
only on fresh placement. Type-specific tuning files keep the Warthog and old
tank profiles separate. Vehicle UI tests use --vehicle-tuning-dir in addition
to all four world save overrides.

Validation passes model/pivot/material checks, actual Warthog style comparison,
Mongoose/Scorpion flat and rotated-ring acceleration/brake/reverse/steer/freeze
tests, Scorpion firing/reload, Ghost lift/drive/streaming tests, and twin plasma
damage/obstruction checks. The rendered Wilderness test passes F1 previews,
placement, schema persistence, E entry/exit, C cameras, F5 setup, driving all
three kinds, patrol routes and stream restoration. Four focused Ghost restore
cycles retain exact position and route state. All 14 live player save hashes
remain unchanged. See WILDERNESS-VEHICLES.md for controls and tuning paths.

## Ten weighted evergreen shapes — November 2

Wilderness retains its three dense firs and adds seven structurally different
pine models from the existing authored assets. Defaults assign 75% combined
weight to firs and 25% to pine accents. Ctrl+F4 → Trees exposes all ten relative
weights, Apply / Save / Reset and optional within-grove secondary mixing.
Zero excludes a model. The separate tree-variants sidecar retains the layout's
save identity; existing painted species IDs remain unchanged. F1 tree painting
offers the same weighted policy or any explicit model.

Default distribution retains one visual batch per original 300 m patch.
Optional mixing assigns about 12% of trees to a second weighted shape and uses
at most two batches per patch. Cached original roots and absolute ring
coordinates keep assignments stable through rebasing and reweighting. Original
tree transforms, instance channels and trunk bodies are preserved. Nearby LOD
selection now measures the patch's actual bounds rather than the site's centre.
Terrain vegetation masking uses the original CPU transforms when rebuilding
fresh visual batches, avoiding immediate GPU-buffer readback. Split batches
share the original body; mask restoration and reapplication preserve craters,
collision and undo.

Distribution, exact-loader previews and rendered batching regressions pass.
The full-scene regression passes all ten distinct geometries, exact legacy
firs, 11,978 trees in 363 patches, every existing root/yaw/scale, zero-weight
exclusion, mixed painting, isolated weight persistence and crater collision /
undo through reweighting. Default mode retains 363 batches; optional secondary
mixing uses 581 in this population. The visible briefing, settings and all ten
LOD0 / LOD2 / billboard previews were checked. Tests use isolated save copies.

The fixed-view 80-frame render samples are diagnostics, not evidence of a
frame-rate improvement: scene timing varied substantially. Default weighted
trees submitted about 310 draw calls versus 299 for the single-fir comparison;
optional secondary mixing submitted about 385. Both comparisons use the
corrected patch-bounds LOD rule. Existing pine billboards look fuller/darker
than mesh foliage and remain a visual polish candidate. The full-scene fixture
also reports renderer resource leaks on shutdown after its functional PASS;
the focused rendered tree fixture exits cleanly.

WILDERNESS-TREE-VARIATION.md documents controls, sources and default weights.
Twelve rare oddballs across four forms, at 1–2% combined frequency with local
repeat spacing, are a proposed later pass; they are not included in these ten.

## Matching pine impostors — December 9

The seven pine accents now replace their authored far cards with repeatable
mesh-derived colour/coverage and object-normal atlases: eight azimuths, three
elevations, 256 px views, four-times captures and native-resolution LOD2 alpha
masks per usable mip. Source hashes, exact mesh/material signatures and capture
settings are retained beside each generated resource. Missing/stale assets
rebuild during Wilderness loading into a separate cache. Existing firs and
close pine meshes retain their authored geometry.

The runtime uses a cropped camera-facing card with the original instance root,
view-dependent atlas selection, matching bark and wrapped foliage lighting,
wind and a conservative render bound. The near/far transition combines source
surfaces and the impostor in the same MultiMesh, using complementary dither
masks. Painted trees follow their existing height/density detail budget and
upload camera-only fade changes without moving placements. Zero-scale terrain
masks keep edited trees invisible and preserve shared trunk collision links.

All 168 controlled cases pass. Per-model median brightness error is 2.3–4.6%,
coverage error 4.0–6.5%, and silhouette error improves 47.7–67.7% from the old
cards. Transparent MSAA readback is calibrated before photometry. A matched
400-tree offscreen sample measures 3.967 ms median versus 3.909 ms for old
billboards, with one draw call and 800 versus 6,400 primitives. The colour and
normal atlases occupy about 112 MiB including mips; this is a texture-memory
tradeoff, with comparable rendering cost in the measured view.

Runtime, painted fade and bake repeatability/cache checks pass. The full scene
passes seven generated pines, 11,978 original trees in 363 batches, and actual
crater visual/collision clearing plus undo. The December 9 briefing and distance
captures were reviewed. See WILDERNESS-TREE-IMPOSTORS.md for the recipe, controls,
method limits and measured-cost details.
