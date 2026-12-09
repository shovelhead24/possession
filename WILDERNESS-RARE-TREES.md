# Twelve rare tree forms — 2026-12-09

Wilderness adds three forked, three wind-bent, three broken-topped and three
old/sparse pine forms. The twelve recipes alter trunks, crowns and retained
branch cards; they are not scale/yaw copies. They share the existing pine
textures and finishes. All original ten IDs and relative weights stay intact.

The default quota is 4.5% of natural and saved painted trees together, rounded
to the nearest tree. Saved painted species are preserved; their rare trees
count towards the quota and reserve spacing. Natural assignments use immutable
source roots and a seeded global plan, including all four landscapes. The
same rare model stays at least 350 m away, the same family 150 m away, and any
two rare forms 50 m away. Distances wrap around the ring seam. Spacing is never
relaxed to force a quota; an underfilled plan is reported. Each rare model has
an equal share of the natural rare quota, within one tree. Each site receives
a proportional quota, rounded by largest remainder; a sparse scene is never
filled with extra oddballs to compensate for a shortfall elsewhere.

Open **Ctrl+F4 → Trees**. **Rare trees overall** controls the combined quota
(default 4.5%, maximum 5%). **Apply weights** previews the settings;
**Save weights** explicitly persists them beside the selected painted-tree
layout. **Reset defaults** restores the original ten weights and the 4.5%
rare target. Existing sidecars without this field use the new default.

**F1 → Paint trees** includes all 22 shapes and the weighted mix. Mixed painting
attempts a rare choice at the configured rate; spacing rejection falls back to
a regular tree. Explicit rare painting rejects locations too close to an
existing rare model/family. Only successful placements reserve spacing. Erase,
undo, redo and reload update this index while keeping saved species fixed.
Natural trees are planned at startup and when the rare rate changes, rather
than being reshuffled during every brush stroke. Overall percentages therefore
settle again at the next startup/rate change after a large painting session.

Rare landscape visuals pool by site, model and LOD rather than splitting every
300 m grove twelve more ways. Original roots, yaw, scale and trunk colliders
are retained. The lower trunks remain upright within the original collision
region. Crown bends and dead branches are visual geometry; they do not add
branch collision. Craters mask pooled visuals per source point and the original
collider bodies; LOD changes, rebatching and undo retain this state.

The editable source is `game/world/wilderness_rare_tree_variants.gd`: stable IDs,
family, source pine, seed and all shaping parameters. The generator is
`wilderness_rare_tree_assets.gd`; it clips/rebuilds crown geometry, preserves
whole connected foliage cards when thinning, transforms normals and regenerates
tangents. The source cache includes both scripts in its identity. Source LOD0,
LOD1 and LOD2 follow the same recipe; the three dense legacy firs are unchanged.

The existing multi-angle impostor baker now covers all nineteen pine/rare
models: eight azimuths, three elevations, colour/coverage and object-normal
atlases, native MSAA coverage references, wind and a dithered near handoff.
Sparse rare forms retain fractional sample coverage with Godot's
[alpha-to-coverage mode](https://docs.godotengine.org/en/4.5/tutorials/shaders/shader_reference/spatial_shader.html#render-modes).
A small bark-only coverage floor stabilizes the visible root. MSAA changes
update this mode automatically; with MSAA disabled it uses the usual cutout.
The seven previously accepted pine materials keep their original shader.
The bake signature includes the catalog, rare definitions and generator.
Rebuild with the rendered Compatibility backend:

```
Godot --path game --script res://benchmarks/bake_wilderness_tree_impostors.gd
```

This writes derived resources under `game/assets/wilderness_impostors`.
Missing/stale assets can also rebuild during loading. The nineteen uncompressed
256 px atlas pairs occupy roughly 304 MiB including mipmaps. Original source
showcase scenes, terrain recipe identities and player layouts are not rebaked.

Focused validation tools are `check_wilderness_rare_plan.gd` (real source-point
quota, pairwise distances, order independence and seam),
`check_wilderness_rare_paint.gd` (selection and spacing index),
`preview_wilderness_rare_trees.gd` (all model geometry and two view angles per
LOD), and `check_wilderness_rare_scene.gd` (actual scene, collider/crater/undo,
LOD changes, rebatching and origin shift with four isolated layout copies).
